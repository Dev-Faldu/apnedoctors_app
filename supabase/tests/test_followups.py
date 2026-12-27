"""WATCH, LETTERS, PPAGE (deep 11) and R14, R8 (deep 06): the doctor's follow-ups, letters and certificates, one
patient's page, the patient's letters and who looked (20261227090000_followups_letters; FL-01 … FL-12).

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import unittest

from test_book import IYER, BookHelpers, at
from test_getting_in import today


class Followups(BookHelpers):
    def visit(self, d, booker, day, token, status, name='Kamla Sharma', age=61, person=None, answer=None,
              asked_days_ago=None, answered=True, reason=None, review_days=None, items=(), tests=()):
        """A visit on any day, as the day would have left it; a signed prescription and a check-in when asked."""
        place = self.place_of(d)
        start = at(day, 10) + datetime.timedelta(minutes=15 * token)
        self.as_owner()
        v = self.one("insert into public.visits (patient_id, person_id, for_self, doctor_id, place_id, day, token, "
                     "starts_at, ends_at, visitor_name, visitor_age, fee_rupees, status, reason) values "
                     "(%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, 500, %s, %s) returning id",
                     booker, person, person is None, d, place, day, token, start,
                     start + datetime.timedelta(minutes=15), name, age, status, reason)
        if items or tests or review_days is not None:
            rx = self.one("insert into public.prescriptions (visit_id, doctor_id, review_days, tests, signed_at) "
                          "values (%s, %s, %s, %s, now()) returning id", v, d, review_days, list(tests))
            for n, item in enumerate(items):
                self.q("insert into public.prescription_items (prescription_id, position, name, amount, unit, "
                       "schedule, night) values (%s, %s, %s, 1, 'tablet', 'fixed', true)", rx, n, item)
        if asked_days_ago is not None:
            asked = today() - datetime.timedelta(days=asked_days_ago)
            self.q("insert into public.visit_checkins (visit_id, due_on, answer, answered_at) values (%s, %s, %s, %s)",
                   v, asked, answer, at(asked, 9) if answer and answered else None)
        return v

    def key_of(self, doc, name):
        self.as_user(doc)
        return next(p['key'] for p in self.call('select public.my_patients()') if p['name'] == name)

    def draft(self, doc, v, kind='referral', to='Dr Suresh Iyer, Shalby Hospital, Ahmedabad'):
        self.as_user(doc)
        return self.call('select public.letter_draft(%s, %s, %s)', v, kind, to)

    # ---- FL-01, FL-02 · WATCH ------------------------------------------------------------------
    def test_fl_01_watch_worse_first_as_answered_fourteen_days(self):
        doc, d = self.doctor()
        meera, arjun, kiran, farida, old = (self.patient() for _ in range(5))
        t = today()
        self.visit(d, meera, t - datetime.timedelta(days=1), 1, 'done', name='Meera Joshi', age=29, answer='worse',
                   asked_days_ago=0)
        self.visit(d, arjun, t - datetime.timedelta(days=4), 1, 'done', name='Arjun Nair', age=38, answer='same',
                   asked_days_ago=3)
        self.visit(d, kiran, t - datetime.timedelta(days=6), 1, 'done', name='Kiran Shah', age=27, answer='better',
                   asked_days_ago=5)
        self.visit(d, farida, t - datetime.timedelta(days=2), 2, 'done', name='Farida Begum', age=52,
                   asked_days_ago=1)
        self.visit(d, old, t - datetime.timedelta(days=30), 1, 'done', name='Old Answer', answer='worse',
                   asked_days_ago=29)
        self.as_user(doc)
        got = self.call('select public.doctor_watch()')
        self.assertEqual([(w['name'], w['answer']) for w in got],
                         [('Meera Joshi', 'worse'), ('Arjun Nair', 'same'), ('Kiran Shah', 'better'),
                          ('Farida Begum', None)])
        self.assertEqual(got[0]['key'], self.key_of(doc, 'Meera Joshi'), 'the same person as on her list')
        self.assertNotIn('phone', str(got))

    def test_fl_02_watch_only_her_own_and_only_once_asked(self):
        doc, d = self.doctor()
        other, o = self.doctor(name='Kavya Iyer', practice=IYER)
        p = self.patient()
        t = today()
        self.visit(o, p, t - datetime.timedelta(days=1), 1, 'done', answer='worse', asked_days_ago=0)
        # a check-in still to come (tomorrow) isn't shown: it hasn't been asked
        self.visit(d, p, t, 3, 'done', asked_days_ago=-1)
        self.as_user(doc)
        self.assertEqual(self.call('select public.doctor_watch()'), [])
        self.as_user(p)
        self.assertEqual(self.error('select public.doctor_watch()')[0], 'not_a_verified_doctor')
        self.assertIsNotNone(other)

    # ---- FL-03 … FL-07 · LETTERS and R14 -------------------------------------------------------
    def test_fl_03_a_draft_states_only_the_visits_own_record(self):
        doc, d = self.doctor()
        p = self.patient()
        v = self.visit(d, p, datetime.date(2026, 12, 8), 2, 'done', name='Priya Sharma', age=22,
                       reason='Tired for two weeks', items=('Ferrous sulphate 200 mg tablet',), tests=('CBC',))
        letter = self.draft(doc, v)
        self.assertEqual(letter['kind'], 'referral')
        self.assertEqual(letter['needs'], ['reason'])
        self.assertEqual(letter['blanks'], {})
        self.assertEqual([(x['text'], x['source']) for x in letter['lines']], [
            ('I saw Priya Sharma, 22 on 8 December 2026 at Rao Clinic, Ahmedabad.', 'visit'),
            ('In their words when they booked: “Tired for two weeks”', 'booking'),
            ('Medicines I prescribed that day: Ferrous sulphate 200 mg tablet.', 'prescription'),
            ('Tests I asked for: CBC.', 'prescription'),
        ])
        self.assertEqual(letter['doctor']['council'], 'Gujarat Medical Council')
        fit = self.draft(doc, v, kind='fitness', to='For her college')
        self.assertEqual(fit['needs'], ['fit_from', 'restrictions'])
        self.assertEqual(len(fit['lines']), 1, 'a certificate states only that she was seen; the rest is the doctor’s')

    def test_fl_04_only_her_own_visit_once_they_are_in_the_room(self):
        doc, d = self.doctor()
        other, o = self.doctor(name='Kavya Iyer', practice=IYER)
        p = self.patient()
        booked = self.visit(d, p, today(), 4, 'booked')
        self.as_user(doc)
        self.assertEqual(self.error('select public.letter_draft(%s, %s, %s)', booked, 'fitness', 'For work')[0],
                         'not_seen')
        mine = self.visit(d, p, today(), 5, 'done')
        self.as_user(other)
        self.assertEqual(self.error('select public.letter_draft(%s, %s, %s)', mine, 'fitness', 'For work')[0],
                         'visit_not_open')
        self.as_user(doc)
        self.assertEqual(self.error('select public.letter_draft(%s, %s, %s)', mine, 'sick_note', 'For work')[0],
                         'field_invalid')
        self.as_user(doc)
        self.assertEqual(self.error('select public.letter_draft(%s, %s, %s)', mine, 'fitness', ' x ')[0],
                         'field_invalid')
        for _ in range(5):
            self.draft(doc, mine, kind='fitness', to='For work')
        self.as_user(doc)
        self.assertEqual(self.error('select public.letter_draft(%s, %s, %s)', mine, 'fitness', 'For work')[0],
                         'too_many')
        self.assertIsNotNone(o)

    def test_fl_05_signing_waits_for_every_blank_then_never_changes(self):
        doc, d = self.doctor()
        p = self.patient()
        v = self.visit(d, p, today(), 2, 'done', name='Arjun Nair', age=38)
        letter = self.draft(doc, v, kind='fitness', to='For his employer')
        self.as_user(doc)
        self.assertEqual(self.error('select public.letter_sign(%s)', letter['id']), ('blanks_open', 'fit_from'))
        self.as_user(doc)
        self.assertEqual(self.error('select public.letter_fill(%s, %s, %s)', letter['id'], 'diagnosis', 'Flu')[0],
                         'field_invalid', 'only the kind’s own blanks')
        self.as_user(doc)
        self.call('select public.letter_fill(%s, %s, %s)', letter['id'], 'fit_from', '  29 December 2026  ')
        self.as_user(doc)
        self.assertEqual(self.error('select public.letter_sign(%s)', letter['id']), ('blanks_open', 'restrictions'))
        self.as_user(doc)
        self.call('select public.letter_fill(%s, %s, %s)', letter['id'], 'restrictions', 'None')
        self.as_user(doc)
        signed = self.call('select public.letter_sign(%s)', letter['id'])
        self.assertIsNotNone(signed['signed_at'])
        self.assertEqual(signed['blanks'], {'fit_from': '29 December 2026', 'restrictions': 'None'})
        for sql, args in (('select public.letter_fill(%s, %s, %s)', (letter['id'], 'restrictions', 'Light work')),
                          ('select public.letter_sign(%s)', (letter['id'],)),
                          ('select public.letter_delete(%s)', (letter['id'],))):
            self.as_user(doc)
            self.assertEqual(self.error(sql, *args)[0], 'letter_signed')

    def test_fl_06_the_patient_reads_it_once_signed_for_whoever_it_is_about(self):
        doc, d = self.doctor()
        p = self.patient()
        ba = self.person(p)['id']
        mine = self.visit(d, p, today(), 2, 'done', name='Kamla Sharma')
        hers = self.visit(d, p, today(), 3, 'done', name='Savitaben Shah', person=ba)
        a = self.draft(doc, mine, kind='referral', to='Dr Iyer')
        b = self.draft(doc, hers, kind='referral', to='Dr Iyer')
        self.as_user(p)
        self.assertEqual(self.call('select public.my_letters(null)'), [], 'a draft never reaches them')
        for letter in (a, b):
            self.as_user(doc)
            self.call('select public.letter_fill(%s, %s, %s)', letter['id'], 'reason', 'A second look at her knee.')
            self.as_user(doc)
            self.call('select public.letter_sign(%s)', letter['id'])
        self.as_user(p)
        own = self.call('select public.my_letters(null)')
        self.assertEqual([x['id'] for x in own], [a['id']])
        self.assertIsNone(own[0]['about']['key'], 'the patient never sees the doctor’s list key')
        self.assertEqual(own[0]['doctor']['registration'][:2], 'G-')
        self.as_user(p)
        self.assertEqual([x['id'] for x in self.call('select public.my_letters(%s)', ba)], [b['id']])
        self.as_user(p)
        self.call('select public.letter_opened(%s)', a['id'])
        self.as_user(doc)
        opened = {x['id']: x['opened_at'] for x in self.call('select public.doctor_letters()')}
        self.assertIsNotNone(opened[a['id']])
        self.assertIsNone(opened[b['id']])
        stranger = self.patient()
        self.as_user(stranger)
        self.assertEqual(self.call('select public.my_letters(null)'), [])
        self.as_user(stranger)
        self.assertEqual(self.error('select public.letter_opened(%s)', a['id'])[0], 'not_found')
        self.as_user(stranger)
        self.assertEqual(self.error('select public.my_letters(%s)', ba)[0], 'not_found')

    def test_fl_07_drafts_first_deleted_only_as_drafts_and_care_consent_first(self):
        doc, d = self.doctor()
        p = self.patient()
        v = self.visit(d, p, today(), 2, 'done')
        first = self.draft(doc, v, kind='fitness', to='For work')
        self.as_user(doc)
        self.call('select public.letter_fill(%s, %s, %s)', first['id'], 'fit_from', 'Monday')
        self.as_user(doc)
        self.call('select public.letter_fill(%s, %s, %s)', first['id'], 'restrictions', 'None')
        self.as_user(doc)
        self.call('select public.letter_sign(%s)', first['id'])
        second = self.draft(doc, v, kind='referral', to='Dr Iyer')
        self.as_user(doc)
        self.assertEqual([x['id'] for x in self.call('select public.doctor_letters()')], [second['id'], first['id']])
        self.as_user(doc)
        self.call('select public.letter_delete(%s)', second['id'])
        self.as_user(doc)
        self.assertEqual([x['id'] for x in self.call('select public.doctor_letters()')], [first['id']])
        no_consent = self.adult()
        self.as_user(no_consent)
        self.assertEqual(self.error('select public.my_letters(null)')[0], 'consent_needed')

    # ---- FL-08 … FL-11 · PPAGE and who looked --------------------------------------------------
    def test_fl_08_her_own_visits_only_and_every_open_kept(self):
        doc, d = self.doctor()
        other, o = self.doctor(name='Kavya Iyer', practice=IYER)
        p = self.patient()
        t = today()
        self.visit(d, p, t - datetime.timedelta(days=20), 1, 'done', name='Priya Sharma', age=22, items=('ORS',),
                   review_days=14, answer='better', asked_days_ago=19)
        self.visit(o, p, t - datetime.timedelta(days=10), 1, 'done', name='Priya Sharma', reason='Not for Dr Rao')
        key = self.key_of(doc, 'Priya Sharma')
        self.as_user(doc)
        page = self.call('select public.doctor_patient_page(%s)', key)
        self.assertEqual((page['name'], page['age'], page['since']),
                         ('Priya Sharma', 22, (t - datetime.timedelta(days=20)).isoformat()))
        self.assertEqual(len(page['visits']), 1, 'another doctor’s visit never shows')
        self.assertNotIn('Not for Dr Rao', str(page))
        self.assertEqual(page['visits'][0]['plan']['medicines'], ['ORS'])
        self.assertEqual(page['visits'][0]['checkin']['answer'], 'better')
        self.assertEqual(page['review_on'], (t - datetime.timedelta(days=6)).isoformat())
        self.assertIsNone(page['card'], 'nothing shared today')
        self.assertNotIn('phone', str(page))
        # a second open within ten minutes is one look; the other doctor can't open her
        self.as_user(doc)
        self.call('select public.doctor_patient_page(%s)', key)
        # the other doctor who saw them opens only her own visit; a doctor who never saw them opens nothing
        self.as_user(other)
        theirs = self.call('select public.doctor_patient_page(%s)', key)
        self.assertEqual([x['reason'] for x in theirs['visits']], ['Not for Dr Rao'])
        self.assertEqual(theirs['visits'][0]['plan'], None)
        stranger, _ = self.doctor(name='Imran Khan', practice=(400, 'Khan Clinic', '9 Ring Road', 'Rajkot', '360001',
                                                                None, ['Hindi'], 15))
        self.as_user(stranger)
        self.assertEqual(self.error('select public.doctor_patient_page(%s)', key)[0], 'not_your_patient')
        self.as_user(p)
        looks = self.call('select public.my_doctor_looks(null)')
        self.assertEqual([x['doctor'] for x in looks], ['Kavya Iyer', 'Asha Rao'])

    def test_fl_09_the_card_only_while_shared(self):
        doc, d = self.doctor()
        p = self.patient()
        v = self.visit(d, p, today(), 2, 'checked_in', name='Priya Sharma')
        self.as_owner()
        self.q("update public.visits set shared_card = %s, shared_at = now() where id = %s",
               '{"allergies": ["Penicillin"], "conditions": []}', v)
        key = self.key_of(doc, 'Priya Sharma')
        self.as_user(doc)
        page = self.call('select public.doctor_patient_page(%s)', key)
        self.assertEqual(page['card']['allergies'], ['Penicillin'])
        self.assertEqual(page['card_day'], today().isoformat())
        # three days on, the share has ended
        self.as_owner()
        self.q("update public.visits set day = day - 3 where id = %s", v)
        self.as_user(doc)
        self.assertIsNone(self.call('select public.doctor_patient_page(%s)', key)['card'])

    def test_fl_10_someone_they_manage_is_their_own_page_and_own_looks(self):
        doc, d = self.doctor()
        p = self.patient()
        ba = self.person(p)['id']
        self.visit(d, p, today(), 2, 'done', name='Kamla Sharma')
        self.visit(d, p, today(), 3, 'done', name='Savitaben Shah', age=78, person=ba)
        self.as_user(doc)
        self.call('select public.doctor_patient_page(%s)', self.key_of(doc, 'Savitaben Shah'))
        self.as_user(p)
        self.assertEqual(self.call('select public.my_doctor_looks(null)'), [])
        self.as_user(p)
        self.assertEqual([x['doctor'] for x in self.call('select public.my_doctor_looks(%s)', ba)], ['Asha Rao'])

    def test_fl_11_nothing_reaches_the_public(self):
        self.as_anon()
        for sql in ('select public.doctor_watch()', 'select public.doctor_letters()',
                    'select public.my_letters(null)', 'select public.my_doctor_looks(null)',
                    "select public.doctor_patient_page('x')"):
            self.assertIsNotNone(self.error(sql), sql)
        self.as_owner()
        for table in ('doctor_letters', 'doctor_looks'):
            self.assertTrue(self.one('select relrowsecurity from pg_class where oid = %s::regclass',
                                     f'public.{table}'))

    def test_fl_12_everything_goes_with_the_account(self):
        doc, d = self.doctor()
        p = self.patient()
        v = self.visit(d, p, today(), 2, 'done', name='Priya Sharma')
        letter = self.draft(doc, v)
        self.as_user(doc)
        self.call('select public.doctor_patient_page(%s)', self.key_of(doc, 'Priya Sharma'))
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.assertEqual(self.one('select count(*) from public.doctor_letters where id = %s', letter['id']), 0)
        self.assertEqual(self.one('select count(*) from public.doctor_looks where patient_id = %s', p), 0)


if __name__ == '__main__':
    unittest.main()
