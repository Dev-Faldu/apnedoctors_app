"""PLIST, the patient list (deep 11; PT-01 … PT-05): the verified doctor's own patients from her own visits.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import unittest

from test_book import BookHelpers, at
from test_getting_in import today

KEYS = {'key', 'name', 'age', 'seen', 'last_seen', 'today_token', 'today_status', 'next', 'worse_on', 'review_on'}


class Patients(BookHelpers):
    def visit(self, d, booker, day, token, status, name='Kamla Sharma', age=61, person=None, review_days=None,
              answer=None, answered_days_ago=1):
        """A visit on any day, as the day would have left it; a signed prescription and a check-in when asked."""
        place = self.place_of(d)
        start = at(day, 10) + datetime.timedelta(minutes=15 * token)
        self.as_owner()
        v = self.one("insert into public.visits (patient_id, person_id, for_self, doctor_id, place_id, day, token, "
                     "starts_at, ends_at, visitor_name, visitor_age, fee_rupees, status) values "
                     "(%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, 500, %s) returning id",
                     booker, person, person is None, d, place, day, token, start,
                     start + datetime.timedelta(minutes=15), name, age, status)
        if review_days is not None:
            self.q("insert into public.prescriptions (visit_id, doctor_id, review_days, signed_at) "
                   "values (%s, %s, %s, now())", v, d, review_days)
        if answer is not None:
            self.q("insert into public.visit_checkins (visit_id, due_on, answer, answered_at) values "
                   "(%s, %s, %s, now() - make_interval(days => %s))", v, day + datetime.timedelta(days=1), answer,
                   answered_days_ago)
        return v

    def managed(self, owner, name='Savitaben Shah'):
        self.as_owner()
        return self.one("insert into public.people_i_manage (owner_id, name, relation, birth_year) values "
                        "(%s, %s, 'grandmother', 1948) returning id", owner, name)

    def mine(self, u):
        self.as_user(u)
        return self.call('select public.my_patients()')

    def test_pt_01_one_row_per_person_with_seen_last_today_and_next(self):
        doc, d = self.doctor()
        kamla = self.patient()
        ba = self.managed(kamla)
        t = today()
        self.visit(d, kamla, t - datetime.timedelta(days=20), 1, 'done')
        self.visit(d, kamla, t - datetime.timedelta(days=5), 2, 'done')
        self.visit(d, kamla, t, 3, 'checked_in')
        self.visit(d, kamla, t + datetime.timedelta(days=3), 1, 'booked', name='Savitaben Shah', age=78, person=ba)
        got = {p['name']: p for p in self.mine(doc)}
        self.assertEqual(set(got), {'Kamla Sharma', 'Savitaben Shah'}, 'the booker and the one she manages apart')
        k = got['Kamla Sharma']
        self.assertEqual((k['seen'], k['last_seen'], k['today_token'], k['today_status'], k['next']),
                         (2, (t - datetime.timedelta(days=5)).isoformat(), 3, 'checked_in', None))
        s = got['Savitaben Shah']
        self.assertEqual((s['seen'], s['age'], s['today_token']), (0, 78, None))
        self.assertIsNotNone(s['next'])
        self.assertNotEqual(k['key'], s['key'])

    def test_pt_02_a_worse_from_the_last_fourteen_days(self):
        doc, d = self.doctor()
        meera, ravi = self.patient(), self.patient()
        t = today()
        self.visit(d, meera, t - datetime.timedelta(days=2), 1, 'done', name='Meera Joshi', answer='worse')
        self.visit(d, ravi, t - datetime.timedelta(days=30), 1, 'done', name='Ravi Patel', answer='worse',
                   answered_days_ago=29)
        got = {p['name']: p for p in self.mine(doc)}
        self.assertIsNotNone(got['Meera Joshi']['worse_on'])
        self.assertIsNone(got['Ravi Patel']['worse_on'], 'an old Worse is not news')

    def test_pt_03_a_review_she_set_comes_due_until_something_is_booked(self):
        doc, d = self.doctor()
        kamla, priya, ravi = self.patient(), self.patient(), self.patient()
        t = today()
        self.visit(d, kamla, t - datetime.timedelta(days=15), 1, 'done', review_days=14)
        self.visit(d, priya, t - datetime.timedelta(days=3), 1, 'done', name='Priya Sharma', review_days=14)
        self.visit(d, ravi, t - datetime.timedelta(days=15), 2, 'done', name='Ravi Patel', review_days=14)
        self.visit(d, ravi, t + datetime.timedelta(days=1), 1, 'booked', name='Ravi Patel')
        got = {p['name']: p for p in self.mine(doc)}
        self.assertEqual(got['Kamla Sharma']['review_on'], (t - datetime.timedelta(days=1)).isoformat())
        self.assertIsNone(got['Priya Sharma']['review_on'], 'not due yet')
        self.assertIsNone(got['Ravi Patel']['review_on'], 'booked since')

    def test_pt_04_only_her_own_patients_nothing_more_than_they_brought(self):
        doc, d = self.doctor()
        other, d2 = self.doctor('Bela Iyer', practice=(400, 'Iyer Clinic', '7 Lake Road', 'Ahmedabad', '380015', None,
                                                        ['Hindi'], 15))
        kamla, gone = self.patient(), self.patient()
        self.visit(d2, kamla, today(), 1, 'done')
        self.visit(d, gone, today() + datetime.timedelta(days=2), 1, 'cancelled', name='Zoya Khan')
        self.assertEqual(self.mine(doc), [], 'her own visits only; a cancelled-only booking is not a patient')
        got = self.mine(other)
        self.assertEqual(len(got), 1)
        self.assertEqual(set(got[0]), KEYS)
        self.assertNotIn(str(kamla), str(got), 'never an account id')

    def test_pt_05_only_a_verified_doctor_and_never_the_public(self):
        me = self.patient()
        self.as_user(me)
        self.assertEqual(self.error('select public.my_patients()')[0], 'not_a_verified_doctor')
        self.as_anon()
        self.assertIsNotNone(self.denied('select public.my_patients()'))


if __name__ == '__main__':
    unittest.main()
