"""Your emergency card on the server (GS7): only its owner reads or changes it.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py). Case IDs come from
docs/product/specs/getting-in.md (GS7).
"""
import json
import unittest

from test_getting_in import GettingIn

MUMMA = {'name': 'Asha Sharma', 'relation': 'mumma', 'phone': '9876543210'}


class EmergencyCard(GettingIn):
    def ready(self, step='health'):
        u = self.adult()
        self.agreed(u)
        self.as_owner()
        self.q('update public.profiles set onboarding_step = %s where id = %s', step, u)
        self.as_user(u)
        return u

    def save(self, blood=None, allergies=(), conditions=(), contacts=(), colour='vermilion'):
        return self.call('select public.save_emergency_card(%s, %s, %s, %s::jsonb, %s)',
                         blood, list(allergies), list(conditions), json.dumps(list(contacts)), colour)

    def card(self):
        c = self.call('select public.my_emergency_card()')
        if c:
            c.pop('updated_at')
        return c

    def test_gi_70_the_card_waits_for_the_care_consent(self):
        u = self.adult()
        self.as_user(u)
        self.assertEqual(self.error("select public.save_emergency_card('B+')"), ('consent_needed', None))

    def test_gi_71_saving_keeps_it_all_and_setup_moves_on(self):
        u = self.ready()
        self.assertEqual(self.save('B+', ['Penicillin'], ['Asthma'], [MUMMA], 'indigo'), {'next_step': 'notifications'})
        self.assertEqual(self.card(), {'blood_group': 'B+', 'allergies': ['Penicillin'], 'conditions': ['Asthma'],
                                       'contacts': [MUMMA], 'colour': 'indigo'})
        self.assertEqual(self.profile(u)['onboarding_step'], 'notifications')

    def test_gi_71_changing_it_later_never_moves_setup(self):
        u = self.ready('done')
        self.assertEqual(self.save('O-'), {'next_step': 'done'})
        self.assertEqual(self.save(None, colour='haldi'), {'next_step': 'done'})
        self.assertEqual((self.card()['blood_group'], self.card()['colour']), (None, 'haldi'))
        self.assertEqual(self.profile(u)['onboarding_step'], 'done')

    def test_gi_72_an_empty_card_is_fine(self):
        self.ready()
        self.assertEqual(self.save(), {'next_step': 'notifications'})
        self.assertEqual(self.card(), {'blood_group': None, 'allergies': [], 'conditions': [], 'contacts': [],
                                       'colour': 'vermilion'})

    def test_gi_73_lists_are_tidied_never_guessed(self):
        self.ready()
        self.save(None, ['  peanuts ', 'Peanuts', '', 'dust   mites'], ['  ', 'Asthma'])
        self.assertEqual((self.card()['allergies'], self.card()['conditions']), (['peanuts', 'dust mites'], ['Asthma']))

    def test_gi_74_what_cant_be_kept_is_refused_in_plain_words(self):
        self.ready()
        self.assertEqual(self.error("select public.save_emergency_card('C+')"), ('blood_group_unknown', None))
        self.assertEqual(self.error("select public.save_emergency_card(null, array[%s])", 'x' * 41),
                         ('allergy_not_kept', None))
        self.assertEqual(self.error("select public.save_emergency_card(null, '{}', %s)", ['a%d' % i for i in range(13)]),
                         ('condition_not_kept', None))
        self.assertEqual(self.error("select public.save_emergency_card(null, '{}', '{}', '[]', 'pink')"),
                         ('colour_unknown', None))

    def test_gi_75_who_to_call_is_two_people_at_most_with_real_numbers(self):
        self.ready()
        for bad in ([MUMMA, MUMMA, MUMMA],
                    [dict(MUMMA, phone='12345')],
                    [dict(MUMMA, phone='5876543210')],
                    [dict(MUMMA, relation='boss')],
                    [dict(MUMMA, name='  ')],
                    [dict(MUMMA, name='x' * 41)]):
            self.assertEqual(self.error("select public.save_emergency_card(null, '{}', '{}', %s::jsonb)", json.dumps(bad)),
                             ('contact_not_kept', None), bad)
        self.save(None, contacts=[dict(MUMMA, name='  Asha  '), {'name': 'Rohan', 'relation': 'bhai', 'phone': '9123456789'}])
        self.assertEqual([c['name'] for c in self.card()['contacts']], ['Asha', 'Rohan'])

    def test_gi_76_nobody_else_can_read_or_write_it(self):
        self.ready()
        self.save('A+', ['latex'], contacts=[MUMMA])
        self.ready()
        self.assertIsNone(self.card())
        self.assertIsNotNone(self.error('select * from public.emergency_cards'))
        self.assertIsNotNone(self.error('update public.emergency_cards set blood_group = null'))
        self.as_anon()
        for sql in ('select public.my_emergency_card()', "select public.save_emergency_card('A+')",
                    'select * from public.emergency_cards'):
            self.assertIsNotNone(self.error(sql))

    def test_g8_03_a_teens_card_is_the_same_and_never_reaches_the_parent_who_said_yes(self):
        t = self.teen('919811111111')
        self.as_user(t)
        self.call('select public.request_parent_consent(%s)', '9876543210')
        parent = self.new_user('919876543210')
        self.as_user(parent)
        [r] = self.call('select public.my_parent_requests()')
        self.call('select public.answer_parent_request(%s, true)', r['request_id'])
        self.agreed(t)
        self.as_owner()
        self.q("update public.profiles set onboarding_step = 'health' where id = %s", t)
        self.as_user(t)
        self.save('O-', ['Penicillin'], contacts=[MUMMA])
        self.assertEqual(self.card()['blood_group'], 'O-')
        # the parent's yes opens nothing of the card: they read only their own (none)
        self.as_user(parent)
        self.assertIsNone(self.card())
        self.assertIsNotNone(self.error('select * from public.emergency_cards'))

    def test_gi_77_deleting_the_account_deletes_the_card(self):
        u = self.ready()
        self.save('B-')
        self.as_owner()
        self.q('delete from auth.users where id = %s', u)
        self.assertEqual(self.one('select count(*) from public.emergency_cards where person_id = %s', u), 0)


if __name__ == '__main__':
    unittest.main()
