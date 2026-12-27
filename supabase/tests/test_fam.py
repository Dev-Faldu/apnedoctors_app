"""Fam (wave G, part 2; docs/product/specs/fam.md: FM): an adult says yes on their own phone and picks what you may
see; they can change it or stop; every look is in their "who looked"; "I'm okay" once a day, and a note by 11 am when
it hasn't come. Teens can't join (a parent looks after it).

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import unittest
import uuid

from test_getting_in import GettingIn, today


class Fam(GettingIn):
    def person(self, first='Priya'):
        u = self.new_user()
        self.basics(u, *self.years_ago(30), first=first)
        self.agreed(u, gender=None)
        return u

    def invite(self, owner, name='Papa', relation='father'):
        self.as_user(owner)
        return self.call('select public.fam_invite(%s, %s)', name, relation)

    def joined(self, shares=('visits', 'medicines', 'records', 'okay')):
        priya = self.person('Priya')
        code = self.invite(priya)['code']
        papa = self.person('Rakesh')
        self.call('select public.fam_join(%s, %s::text[])', code, list(shares))
        link = self.call('select public.my_fam()')['look_out_for_me'][0]['id']
        return priya, papa, link

    # ---- FM-02, FM-03 · invite and say yes --------------------------------------------------------------------------
    def test_fm_02_an_invite_with_a_code_that_lasts_a_week(self):
        priya = self.person()
        r = self.invite(priya)
        self.assertRegex(r['code'], r'^[A-HJ-NP-Z2-9]{8}$')
        fam = self.call('select public.my_fam()')
        self.assertEqual([(x['name'], x['status'], x['code']) for x in fam['i_look_out_for']], [('Papa', 'invited', r['code'])])
        self.assertEqual(self.error("select public.fam_invite('P', 'father')"), ('field_invalid', None))
        self.assertEqual(self.error("select public.fam_invite('Papa', 'boss')"), ('field_invalid', None))

    def test_fm_03_they_see_only_who_asks_then_say_yes_choosing_what_to_share(self):
        priya = self.person('Priya')
        code = self.invite(priya)['code']
        papa = self.person('Rakesh')
        self.assertEqual(self.call('select public.fam_preview(%s)', code.lower()), {'from': 'Priya', 'relation': 'father'})
        r = self.call("select public.fam_join(%s, array['visits', 'okay'])", code)
        self.assertEqual((r['from'], r['shares']), ('Priya', ['visits', 'okay']))
        self.assertEqual(self.call('select public.my_fam()')['look_out_for_me'][0]['name'], 'Priya')
        self.as_user(priya)
        fam = self.call('select public.my_fam()')
        self.assertEqual((fam['i_look_out_for'][0]['status'], fam['i_look_out_for'][0]['code']), ('active', None))
        self.as_owner()
        self.assertEqual(self.q("select title from public.moments where user_id = %s and kind = 'fam_joined'", priya),
                         [('Papa joined your fam.',)])
        self.assertIsNotNone(papa)

    def test_fm_03_the_code_works_once_for_an_adult_never_your_own_never_expired(self):
        priya = self.person()
        code = self.invite(priya)['code']
        self.assertEqual(self.error('select public.fam_preview(%s)', code), ('own_invite', None))
        teen = self.teen('919866666666')
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted', onboarding_step = 'data_consent' where id = %s", teen)
        self.agreed(teen, gender=None)
        self.assertEqual(self.error("select public.fam_join(%s, '{}'::text[])", code), ('not_for_age', None))
        papa = self.person('Rakesh')
        self.call("select public.fam_join(%s, '{}'::text[])", code)
        self.person('Someone')
        self.assertEqual(self.error("select public.fam_join(%s, '{}'::text[])", code), ('not_found', None))
        old = self.invite(priya, 'Mummy', 'mother')['code']
        self.as_owner()
        self.q("update public.fam_links set code_expires_at = now() - interval '1 minute' where code = %s", old)
        self.as_user(papa)
        self.assertEqual(self.error("select public.fam_join(%s, '{}'::text[])", old), ('expired', None))
        fresh = self.invite(priya, 'Bhai', 'sibling')['code']
        self.as_user(papa)
        self.assertEqual(self.error("select public.fam_join(%s, '{}'::text[])", fresh), ('already', None))
        self.person('Bhai')
        self.assertEqual(self.error("select public.fam_join(%s, array['diary'])", fresh), ('field_invalid', None))

    def test_op2_02_a_code_that_ran_out_says_who_sent_it_and_still_opens_nothing(self):
        priya = self.person('Priya')
        code = self.invite(priya)['code']
        self.as_owner()
        self.q("update public.fam_links set code_expires_at = now() - interval '1 minute' where code = %s", code)
        self.person('Rakesh')
        self.assertEqual(self.error('select public.fam_preview(%s)', code), ('expired', 'Priya'))
        self.assertEqual(self.error("select public.fam_join(%s, '{}'::text[])", code), ('expired', None))
        # a code that never existed names nobody
        self.assertEqual(self.error('select public.fam_preview(%s)', 'ZZZZ2222'), ('not_found', None))

    # ---- FM-06, FM-07 · what you see, and who looked ----------------------------------------------------------------
    def test_fm_06_only_what_they_share_and_every_look_is_written_down(self):
        priya, papa, link = self.joined(shares=('records', 'okay'))
        self.as_user(papa)
        self.call("select public.save_record(%s, null, 'report', 'ECG', 'City Heart', null, %s)", uuid.uuid4(), today())
        self.call('select public.okay_today()')
        self.as_user(priya)
        mine = self.call('select public.my_fam()')['i_look_out_for'][0]['id']
        m = self.call('select public.fam_member(%s)', mine)
        self.assertEqual([r['title'] for r in m['records']], ['ECG'])
        self.assertIsNotNone(m['okay_at'])
        self.assertIsNone(m['visits'])
        self.assertIsNone(m['medicines'])
        self.as_user(papa)
        looked = self.call('select public.who_looked()')
        self.assertEqual(sorted((x['who'], x['what']) for x in looked), [('Priya', 'okay'), ('Priya', 'records')])
        self.assertIsNotNone(link)

    def test_fm_04_they_change_what_they_share_or_stop_and_access_stops_at_once(self):
        priya, papa, link = self.joined(shares=('records',))
        self.as_user(papa)
        self.assertEqual(self.call("select public.fam_set_shares(%s, array['okay'])", link)['shares'], ['okay'])
        self.as_user(priya)
        self.assertIsNone(self.call('select public.fam_member(%s)', link)['records'])
        self.as_user(papa)
        self.assertEqual(self.call('select public.fam_leave(%s)', link), {'ended': 1})
        self.as_user(priya)
        self.assertEqual(self.error('select public.fam_member(%s)', link), ('not_found', None))
        self.assertEqual(self.call('select public.my_fam()')['i_look_out_for'], [])
        # the one looking out can't change what is shared
        self.assertEqual(self.error("select public.fam_set_shares(%s, array['records'])", link), ('not_found', None))

    def test_fm_06_nobody_else_opens_a_link(self):
        priya, papa, link = self.joined()
        stranger = self.person('Stranger')
        self.assertEqual(self.error('select public.fam_member(%s)', link), ('not_found', None))
        self.assertEqual(self.error('select public.fam_leave(%s)', link), ('not_found', None))
        self.assertIsNotNone((priya, papa, stranger))

    # ---- FM-05 · I'm okay -------------------------------------------------------------------------------------------
    def test_fm_05_im_okay_once_a_day_and_a_note_by_11_when_it_hasnt_come(self):
        priya, papa, link = self.joined(shares=('okay',))
        self.as_owner()
        self.assertEqual(self.one('select private.fam_okay_check()'), 1)
        self.assertEqual(self.one('select private.fam_okay_check()'), 0, 'once a day')
        self.assertEqual(self.q("select title from public.moments where user_id = %s and kind = 'okay_missing'", priya),
                         [('Papa hasn’t said I’m okay yet today.',)])
        self.as_user(papa)
        first = self.call('select public.okay_today()')['at']
        self.assertEqual(self.call('select public.okay_today()')['at'], first, 'a second tap keeps the first time')
        fam = self.call('select public.my_fam()')
        self.assertTrue(fam['shares_okay'])
        self.assertIsNotNone(fam['okay_today'])
        self.as_owner()
        self.q("delete from public.moments where kind = 'okay_missing'")
        self.assertEqual(self.one('select private.fam_okay_check()'), 0, 'they said it')

    # ---- the walls ------------------------------------------------------------------------------------------------
    def test_fm_08_only_through_the_functions_and_after_the_care_consent(self):
        u = self.adult()
        self.as_user(u)
        self.assertEqual(self.error('select public.my_fam()'), ('consent_needed', None))
        for role in ('anon', 'authenticated'):
            self.as_owner()
            self.cur.execute(f'set local role {role}')
            for table in ('fam_links', 'okay_days', 'access_log'):
                self.assertIsNotNone(self.error(f'select * from public.{table}'), (role, table))
        self.as_role('authenticated')
        self.assertTrue(self.denied('select private.fam_okay_check()'))


if __name__ == '__main__':
    unittest.main()
