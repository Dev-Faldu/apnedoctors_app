"""P10a, insights: your practice (deep 13; PI-01 … PI-04). Counts only, the verified doctor's own visits.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import unittest

from test_book import BookHelpers, at
from test_getting_in import today

KEYS = {'week', 'booked', 'seen', 'missed', 'cancelled_by_patient', 'cancelled_by_you', 'follow_ups', 'wait_minutes'}


class Insights(BookHelpers):
    def visit(self, d, day, token, status, follow_up=False, cancelled_by=None, wait=None):
        """A visit on any day, as the day would have left it (wait: minutes from checking in to the room)."""
        me = self.patient()
        place = self.place_of(d)
        start = at(day, 10) + datetime.timedelta(minutes=15 * token)
        checked = start if wait is not None else None
        room = start + datetime.timedelta(minutes=wait) if wait is not None else None
        self.as_owner()
        self.q("insert into public.visits (patient_id, doctor_id, place_id, day, token, starts_at, ends_at, "
               "visitor_name, fee_rupees, status, follow_up, cancelled_by, checked_in_at, in_room_at) values "
               "(%s, %s, %s, %s, %s, %s, %s, 'Kamla Sharma', 500, %s, %s, %s, %s, %s)",
               me, d, place, day, token, start, start + datetime.timedelta(minutes=15), status, follow_up,
               cancelled_by, checked, room)

    def weeks(self, u, n=None):
        self.as_user(u)
        return self.call('select public.my_practice_weeks(%s)', n) if n is not None else \
            self.call('select public.my_practice_weeks()')

    def test_pi_01_counts_by_week_oldest_first(self):
        doc, d = self.doctor()
        t = today()
        monday = t - datetime.timedelta(days=t.isoweekday() - 1)
        self.visit(d, t, 1, 'done', wait=10)
        self.visit(d, t, 2, 'done', follow_up=True, wait=20)
        self.visit(d, t, 3, 'missed')
        self.visit(d, t, 4, 'cancelled', cancelled_by='patient')
        self.visit(d, t, 5, 'booked')
        self.visit(d, monday - datetime.timedelta(days=3), 1, 'done', wait=5)
        self.visit(d, monday - datetime.timedelta(days=3), 2, 'cancelled', cancelled_by='doctor')
        got = self.weeks(doc)
        self.assertEqual(len(got), 8)
        self.assertEqual([w['week'] for w in got],
                         [(monday - datetime.timedelta(days=7 * k)).isoformat() for k in range(7, -1, -1)])
        this, last = got[-1], got[-2]
        self.assertEqual({k: this[k] for k in KEYS - {'week'}},
                         {'booked': 4, 'seen': 2, 'missed': 1, 'cancelled_by_patient': 1, 'cancelled_by_you': 0,
                          'follow_ups': 1, 'wait_minutes': 15})
        self.assertEqual((last['booked'], last['seen'], last['cancelled_by_you'], last['wait_minutes']), (1, 1, 1, 5))
        # a quiet week is counted as nothing, never left out
        self.assertEqual((got[0]['booked'], got[0]['wait_minutes']), (0, None))

    def test_pi_02_counts_only_and_only_their_own(self):
        doc, d = self.doctor()
        other, d2 = self.doctor('Bela Iyer', practice=(400, 'Iyer Clinic', '7 Lake Road', 'Ahmedabad', '380015', None,
                                                        ['Hindi'], 15))
        self.visit(d2, today(), 1, 'done', wait=30)
        got = self.weeks(doc)
        self.assertTrue(all(set(w) == KEYS for w in got), 'nothing about a patient, only counts')
        self.assertEqual(sum(w['booked'] for w in got), 0)
        self.assertEqual(self.weeks(other)[-1]['seen'], 1)

    def test_pi_03_only_a_verified_doctor_and_never_the_public(self):
        me = self.patient()
        self.as_user(me)
        self.assertEqual(self.error('select public.my_practice_weeks()')[0], 'not_a_verified_doctor')
        self.as_anon()
        self.assertIsNotNone(self.denied('select public.my_practice_weeks()'))

    def test_pi_04_between_one_and_twenty_six_weeks(self):
        doc, _ = self.doctor()
        self.assertEqual(len(self.weeks(doc, 0)), 1)
        self.assertEqual(len(self.weeks(doc, 100)), 26)
        self.assertEqual(len(self.weeks(doc, 4)), 4)


if __name__ == '__main__':
    unittest.main()
