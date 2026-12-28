"""RK-01–RK-04: what someone gave to register is kept 180 days after their account goes (IT Rules, 2021, rule
3(1)(h)), and nothing else; nobody signed in can read it; a daily job erases it after.

Migration 20261229120000_registration_kept.
"""
import unittest
import uuid

from test_database import Db


class RegistrationKept(Db):
    def user(self, phone='919000000123', first='Priya', last='Sharma'):
        self.as_owner()
        uid = uuid.uuid4()
        self.q("insert into auth.users (id, aud, role, phone) values (%s, 'authenticated', 'authenticated', %s)",
               uid, phone)
        self.q("update public.profiles set first_name = %s, last_name = %s where id = %s", first, last, uid)
        return uid

    def test_rk_01_a_deleted_account_keeps_only_its_registration_for_180_days(self):
        u = self.user()
        self.as_owner()
        self.q('delete from auth.users where id = %s', u)
        rows = self.q('select phone, email, first_name, last_name, '
                      "keep_until - closed_at = interval '180 days' from private.closed_accounts where user_id = %s", u)
        self.assertEqual(rows, [('919000000123', None, 'Priya', 'Sharma', True)])
        cols = {r[0] for r in self.q("select column_name from information_schema.columns "
                                     "where table_schema = 'private' and table_name = 'closed_accounts'")}
        self.assertEqual(cols, {'user_id', 'phone', 'email', 'first_name', 'last_name', 'made_at', 'closed_at',
                                'keep_until'})

    def test_rk_02_every_way_an_account_goes_is_kept_the_same(self):
        due = self.user(phone='919000000124')
        self.q("update public.profiles set account_status = 'deletion_scheduled', "
               "deletion_scheduled_for = now() - interval '1 minute' where id = %s", due)
        self.assertEqual(self.one('select private.erase_due_accounts()'), 1)
        self.assertEqual(self.q('select count(*) from private.closed_accounts where user_id = %s', due)[0][0], 1)
        self.assertEqual(self.q('select count(*) from public.profiles where id = %s', due)[0][0], 0)

    def test_rk_03_nobody_signed_in_or_signed_out_reads_or_purges_it(self):
        u = self.user()
        self.as_owner()
        self.q('delete from auth.users where id = %s', u)
        other = self.user(phone='919000000125')
        for who in (lambda: self.as_user(other), self.as_anon):
            who()
            self.assertIsNotNone(self.denied('select * from private.closed_accounts'))
            self.assertIsNotNone(self.denied('select private.purge_closed_accounts()'))
        self.as_owner()

    def test_rk_04_the_daily_job_erases_what_is_past_its_180_days_and_nothing_sooner(self):
        old, recent = self.user(phone='919000000126'), self.user(phone='919000000127')
        self.as_owner()
        self.q('delete from auth.users where id = any(%s)', [old, recent])
        self.q("update private.closed_accounts set keep_until = now() - interval '1 second' where user_id = %s", old)
        self.assertEqual(self.one('select private.purge_closed_accounts()'), 1)
        left = {r[0] for r in self.q('select user_id from private.closed_accounts')}
        self.assertNotIn(old, left)
        self.assertIn(recent, left)


if __name__ == '__main__':
    unittest.main()
