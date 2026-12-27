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

    def test_gi_38_signing_up_again_after_deletion_is_a_fresh_account_and_nothing_old_comes_back(self):
        phone = '919822222222'
        old = self.new_user(phone)
        self.basics(old, *self.years_ago(30))
        self.agreed(old)
        self.as_owner()
        self.q("update public.profiles set onboarding_step = 'health' where id = %s", old)
        self.as_user(old)
        self.call("select public.save_emergency_card('B+', array['Penicillin'], array[]::text[], '[]'::jsonb, 'indigo')")
        self.as_user(old)
        self.call('select public.request_account_deletion()')
        self.as_owner()
        self.q("update public.profiles set deletion_scheduled_for = now() - interval '1 second' where id = %s", old)
        self.one('select private.erase_due_accounts()')
        # the same number signs up again: a new account, starting at the first step, with nothing of the old one
        new = self.new_user(phone)
        self.assertNotEqual(new, old)
        self.as_user(new)
        state = self.call('select public.my_launch_state()')
        self.assertEqual(state['onboarding_step'], 'basics')
        self.as_user(new)
        self.assertIsNone(self.call('select public.my_emergency_card()'))
        self.as_owner()
        self.assertEqual(self.q('select count(*) from public.profiles where id = %s', old)[0][0], 0)
        self.assertEqual(self.q('select count(*) from public.consents where user_id = %s', new)[0][0], 0)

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

    # ---- a partner's uploaded documents (PR-22) ------------------------------------------------------------------
    def due_with_files(self):
        u = self.ready()
        self.as_user(u)
        self.call('select public.request_account_deletion()')
        self.as_owner()
        self.q("update public.profiles set deletion_scheduled_for = now() - interval '1 minute' where id = %s", u)
        self.q("insert into storage.objects (bucket_id, name, owner, metadata) values ('pro-docs', %s, %s, %s)",
               f'{u}/certificate-1.pdf', u, json.dumps({'mimetype': 'application/pdf', 'size': 2048}))
        return u

    def test_pr_22_an_account_with_files_left_is_never_erased_without_them(self):
        u = self.due_with_files()
        self.assertEqual(self.one('select private.erase_due_accounts()'), 0)
        self.assertEqual(self.q('select count(*) from auth.users where id = %s', u)[0][0], 1, 'kept until the files go')

    def test_pr_22_the_function_finds_who_is_due_then_erases_once_the_files_are_gone(self):
        u = self.due_with_files()
        waiting = self.ready()
        self.as_user(waiting)
        self.call('select public.request_account_deletion()')
        self.as_role('service_role')
        self.assertEqual([r[0] for r in self.q('select id from public.accounts_due_for_erasing()')], [u])
        self.as_owner()
        # what the Storage API does for the function (direct deletes are refused on the hosted project)
        self.q("delete from storage.objects where bucket_id = 'pro-docs' and name like %s", f'{u}/%')
        self.as_role('service_role')
        self.assertEqual(self.one('select public.erase_due_accounts_now()'), 1)
        self.as_owner()
        self.assertEqual(self.q('select count(*) from auth.users where id = %s', u)[0][0], 0)
        self.assertEqual(self.q('select count(*) from auth.users where id = %s', waiting)[0][0], 1)

    def test_pr_22_only_the_server_can_ask_who_is_due_or_erase(self):
        u = self.ready()
        for role in ('anon', 'authenticated'):
            for fn in ('accounts_due_for_erasing', 'erase_due_accounts_now'):
                self.assertFalse(self.one(f"select has_function_privilege('{role}', 'public.{fn}()', 'execute')"),
                                 f'{role} {fn}')
        self.as_user(u)
        self.assertTrue(self.denied('select public.erase_due_accounts_now()'))


if __name__ == '__main__':
    unittest.main()
