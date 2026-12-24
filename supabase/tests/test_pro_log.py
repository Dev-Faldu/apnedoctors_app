"""PAILOG, the doctor's assistant's log (deep 13; PL-01 … PL-04). Fixed codes only, append-only, her own.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import unittest

from test_book import BookHelpers


class ProLog(BookHelpers):
    def log(self, u, what):
        self.as_user(u)
        return self.error('select public.pro_log(%s)', what)

    def mine(self, u, n=None):
        self.as_user(u)
        return self.call('select public.my_pro_log(%s)', n) if n is not None else self.call('select public.my_pro_log()')

    def test_pl_01_her_log_newest_first(self):
        doc, _ = self.doctor()
        self.assertIsNone(self.log(doc, 'answered_next'))
        self.assertIsNone(self.log(doc, 'paused_bookings'))
        got = self.mine(doc)
        self.assertEqual([r['what'] for r in got], ['paused_bookings', 'answered_next'])
        self.assertTrue(all(set(r) == {'what', 'at'} for r in got))

    def test_pl_02_only_fixed_codes_never_words(self):
        doc, _ = self.doctor()
        self.assertEqual(self.log(doc, 'Meera Joshi has a sore throat')[0], 'not_a_log_code')
        self.assertEqual(self.mine(doc), [])

    def test_pl_03_only_a_verified_doctor_and_only_her_own(self):
        doc, _ = self.doctor()
        other, _ = self.doctor(name='Ravi Mehta')
        self.log(doc, 'answered_waiting')
        self.assertEqual(self.mine(other), [])
        me = self.patient()
        self.assertEqual(self.log(me, 'answered_next')[0], 'not_a_verified_doctor')
        self.as_user(me)
        self.assertEqual(self.error('select public.my_pro_log()')[0], 'not_a_verified_doctor')
        self.as_anon()
        self.assertIsNotNone(self.denied('select public.my_pro_log()'))
        self.assertIsNotNone(self.denied("select public.pro_log('answered_next')"))

    def test_pl_04_append_only_and_no_table_access(self):
        doc, _ = self.doctor()
        self.log(doc, 'took_bookings_again')
        self.as_user(doc)
        self.assertIsNotNone(self.denied('select * from public.pro_assistant_log'))
        self.assertIsNotNone(self.denied('delete from public.pro_assistant_log'))
        self.assertIsNotNone(self.denied("update public.pro_assistant_log set what = 'answered_next'"))
        self.assertEqual(len(self.mine(doc, 500)), 1)


if __name__ == '__main__':
    unittest.main()
