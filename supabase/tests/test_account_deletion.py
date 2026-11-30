"""Deleting your account (docs/product/specs/you.md, YOU-16–YOU-22): locked at once, erased after 30 days.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import json
import unittest

from test_getting_in import GettingIn


class AccountDeletion(GettingIn):
    def ready(self):
        u = self.adult()
        self.agreed(u)
        self.as_user(u)
        self.call("select public.record_consent('improve', 'privacy-v2-2026-11-29')")
        return u

    def active_consents(self, u):
        self.as_owner()
        return {r[0] for r in self.q('select purpose from public.consents where user_id = %s and withdrawn_at is null', u)}

    def test_you_16_asking_sets_the_day_30_days_on_and_takes_back_every_consent(self):
        u = self.ready()
        self.assertEqual(self.active_consents(u), {'care', 'improve'})
        self.as_user(u)
        r = self.call('select public.request_account_deletion()')
        self.as_owner()
        status, days = self.q("select account_status, extract(epoch from deletion_scheduled_for - now()) / 86400 "
                              "from public.profiles where id = %s", u)[0]
        self.assertEqual(status, 'deletion_scheduled')
        self.assertAlmostEqual(float(days), 30, delta=.01)
        self.assertIn('deletion_scheduled_for', r)
        self.assertEqual(self.active_consents(u), set())

    def test_you_17_locked_at_once_nothing_more_is_kept(self):
        u = self.ready()
        self.as_user(u)
        self.call('select public.request_account_deletion()')
        self.as_user(u)
        # every care function checks the care consent: it now refuses
        self.assertEqual(self.error("select public.save_emergency_card('B+')"), ('consent_needed', None))

    def test_you_18_asking_twice_keeps_the_first_day(self):
        u = self.ready()
        self.as_user(u)
        first = self.call('select public.request_account_deletion()')
        self.as_user(u)
        self.assertEqual(self.call('select public.request_account_deletion()'), first)

    def test_you_19_keep_my_account_within_the_30_days(self):
        u = self.ready()
        self.as_user(u)
        self.call('select public.request_account_deletion()')
        self.as_user(u)
        self.call('select public.keep_my_account()')
        self.assertEqual(self.profile(u)['account_status'], 'active')
        # their consents stay taken back until they agree again
        self.assertEqual(self.active_consents(u), set())

    def test_you_20_the_daily_job_erases_only_accounts_whose_day_has_come(self):
        due, waiting, other = self.ready(), self.ready(), self.ready()
        for u in (due, waiting):
            self.as_user(u)
            self.call('select public.request_account_deletion()')
        self.as_owner()
        self.q("update public.profiles set deletion_scheduled_for = now() - interval '1 minute' where id = %s", due)
        self.assertEqual(self.one('select private.erase_due_accounts()'), 1)
        self.assertEqual(self.q('select count(*) from auth.users where id = %s', due)[0][0], 0)
        self.assertEqual(self.q('select count(*) from public.profiles where id = %s', due)[0][0], 0)
        self.assertEqual(self.q('select count(*) from public.consents where user_id = %s', due)[0][0], 0)
        for u in (waiting, other):
            self.assertEqual(self.q('select count(*) from public.profiles where id = %s', u)[0][0], 1)

    def test_you_20_everything_theirs_goes_with_them(self):
        u = self.adult()
        self.agreed(u)
        self.as_owner()
        self.q("update public.profiles set onboarding_step = 'health' where id = %s", u)
        self.as_user(u)
        self.call("select public.save_emergency_card('B+', array['Penicillin'], array[]::text[], '[]'::jsonb, 'indigo')")
        self.as_user(u)
        self.call('select public.request_account_deletion()')
        self.as_owner()
        self.q("update public.profiles set deletion_scheduled_for = now() - interval '1 second' where id = %s", u)
        self.one('select private.erase_due_accounts()')
        for table in ('emergency_cards', 'spaces', 'gender_checks', 'notification_choices', 'assistant_log'):
            self.assertEqual(self.q(f'select count(*) from public.{table} where person_id = %s', u)[0][0], 0, table)

    def test_you_21_an_account_on_hold_writes_to_the_grievance_officer_instead(self):
        u = self.ready()
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended', suspended_reason = 'checking' where id = %s", u)
        self.as_user(u)
        # private.me() refuses an account on hold before anything else
        self.assertEqual(self.error('select public.request_account_deletion()'), ('account_on_hold', None))

    def test_you_22_only_the_server_erases_and_nobody_asks_for_someone_else(self):
        u = self.ready()
        self.as_user(u)
        self.assertTrue(self.denied('select private.erase_due_accounts()'))
        self.as_anon()
        self.assertTrue(self.denied('select public.request_account_deletion()'))


if __name__ == '__main__':
    unittest.main()
