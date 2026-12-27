"""BM-01 (a birthday month counts from its first day) and G6 (an account nobody set up is swept after a day).

Migrations 20261227150000_age_from_birthday_month and 20261227151000_sweep_unset_accounts. The founder, 2026-12-27:
"From the 1st of the month" and "Send a code, then offer setup".
"""
import datetime
import json
import unittest
import uuid

import psycopg

from test_database import Db

IST = datetime.timezone(datetime.timedelta(hours=5, minutes=30))


def today():
    return datetime.datetime.now(IST).date()


class AgeAndSweep(Db):
    # ---- helpers (the same as test_getting_in's) -----------------------------------------------
    def new_user(self, phone=None):
        self.as_owner()
        uid = uuid.uuid4()
        self.q("insert into auth.users (id, aud, role, phone) values (%s, 'authenticated', 'authenticated', %s)",
               uid, phone)
        return uid

    def years_ago(self, years, month_offset=-1):
        t = today()
        m = t.month + month_offset
        y = t.year - years
        while m < 1:
            m += 12
            y -= 1
        while m > 12:
            m -= 12
            y += 1
        return y, m

    def basics(self, uid, year=None, month=None, age=None):
        self.as_user(uid)
        return self.one('select public.set_basics(%s, %s, %s, %s, %s, %s, %s)',
                        'Priya', 'Sharma', 'woman', year, month, age, False)

    def age(self, y, m):
        self.as_owner()
        return self.one('select private.age_from(%s, %s)', y, m)

    def made(self, uid, hours_ago, signed_in_hours_ago=None):
        self.as_owner()
        self.q("update auth.users set created_at = now() - make_interval(hours => %s), "
               "last_sign_in_at = case when %s::int is null then null else now() - make_interval(hours => %s) end "
               "where id = %s", hours_ago, signed_in_hours_ago, signed_in_hours_ago or 0, uid)

    def sweep(self):
        self.as_owner()
        return self.one('select private.sweep_unset_accounts()')

    def exists(self, uid):
        self.as_owner()
        return self.one('select exists (select 1 from auth.users where id = %s)', uid)

    # ---- BM-01 -----------------------------------------------------------------------------------
    def test_bm_01_a_birthday_month_counts_from_its_first_day(self):
        self.assertEqual(self.age(*self.years_ago(13, 0)), 13, 'born this month: had their birthday on the 1st')
        self.assertEqual(self.age(*self.years_ago(13, -1)), 13)
        self.assertEqual(self.age(*self.years_ago(13, 1)), 12, 'born next month: not yet')
        self.assertEqual(self.age(today().year - 40, None), 40, 'an estimate counts as its year')

    def test_bm_01_thirteen_in_their_birthday_month_gets_in_and_a_month_early_waits(self):
        teen = self.new_user()
        r = self.basics(teen, *self.years_ago(13, 0))
        self.assertEqual(r['result'], 'ok')
        self.assertEqual(r['age_band'], '13-17')
        child = self.new_user()
        self.assertEqual(self.basics(child, *self.years_ago(13, 1))['result'], 'under_13')

    def test_bm_01_eighteen_in_their_birthday_month_is_an_adult_from_the_1st(self):
        u = self.new_user()
        self.assertEqual(self.basics(u, *self.years_ago(18, 0))['age_band'], '18+')
        v = self.new_user()
        self.assertEqual(self.basics(v, *self.years_ago(18, 1))['age_band'], '13-17')

    def test_bm_01_the_daily_job_moves_a_teen_to_18_on_the_1st_of_their_birthday_month(self):
        u = self.new_user()
        self.basics(u, *self.years_ago(17, -1))
        self.as_owner()
        y, m = self.years_ago(18, 0)
        self.q("update public.profiles set birth_year = %s, birth_month = %s where id = %s", y, m, u)
        self.q('select private.daily_age_and_consent()')
        self.assertEqual(self.one('select age_band from public.profiles where id = %s', u), '18+')

    # ---- G6: the sweep ---------------------------------------------------------------------------
    def test_g6_01_an_account_nobody_set_up_goes_after_a_day(self):
        old = self.new_user('919811100001')
        self.made(old, 25)
        young = self.new_user('919811100002')
        self.made(young, 23)
        self.assertEqual(self.sweep(), 1)
        self.assertFalse(self.exists(old))
        self.assertEqual(self.one('select count(*) from public.profiles where id = %s', old), 0)
        self.assertTrue(self.exists(young), 'under a day: kept')

    def test_g6_02_a_day_counts_from_the_last_sign_in_too(self):
        u = self.new_user('919811100003')
        self.made(u, 72, signed_in_hours_ago=2)
        self.sweep()
        self.assertTrue(self.exists(u), 'signed in two hours ago: still deciding')
        self.made(u, 72, signed_in_hours_ago=30)
        self.sweep()
        self.assertFalse(self.exists(u))

    def test_g6_03_anyone_who_started_setup_is_never_swept(self):
        named = self.new_user('919811100004')
        self.basics(named, *self.years_ago(30))
        self.made(named, 24 * 30)
        teen = self.new_user('919811100005')
        self.basics(teen, *self.years_ago(15))
        self.made(teen, 24 * 30)
        self.sweep()
        self.assertTrue(self.exists(named))
        self.assertTrue(self.exists(teen), 'a teen waiting for a parent keeps their account')

    def test_g6_04_anything_of_theirs_anywhere_keeps_the_account(self):
        # a parent who said yes (the record of that yes points at them)
        teen = self.new_user('919811100006')
        self.basics(teen, *self.years_ago(15))
        parent = self.new_user('919811100007')
        self.as_user(teen)
        self.one('select public.request_parent_consent(%s)', '9811100007')
        self.as_user(parent)
        req = self.one('select public.my_parent_requests()')[0]
        self.one('select public.answer_parent_request(%s, true)', req['request_id'])
        self.made(parent, 48)
        # a file stored under them
        filer = self.new_user('919811100008')
        self.as_owner()
        self.q("insert into storage.objects (bucket_id, name, owner) values ('pro-docs', %s, %s)", f'{filer}/x.pdf',
               filer)
        self.made(filer, 48)
        # nothing at all
        empty = self.new_user('919811100009')
        self.made(empty, 48)
        self.assertEqual(self.sweep(), 1)
        self.assertTrue(self.exists(parent), 'a parent’s yes is kept with who gave it')
        self.as_owner()
        self.assertEqual(self.one('select decided_by from public.parent_consent_requests where id = %s',
                                  req['request_id']), parent)
        self.assertTrue(self.exists(filer))
        self.assertFalse(self.exists(empty))

    def test_g6_05_a_doctors_application_keeps_the_account(self):
        u = self.new_user('919811100010')
        self.as_user(u)
        self.one('select public.save_pro_application(%s, %s)', 'doctor', json.dumps(
            {'full_name': 'Asha Rao', 'council': 'Gujarat Medical Council', 'registration_number': 'G-12345',
             'registration_year': '2012', 'speciality': 'General medicine'}))
        self.made(u, 48)
        self.sweep()
        self.assertTrue(self.exists(u))

    def test_g6_06_on_hold_set_to_be_deleted_or_waiting_after_under_13_is_left_alone(self):
        held = self.new_user('919811100011')
        going = self.new_user('919811100012')
        child = self.new_user('919811100013')
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", held)
        self.q("update public.profiles set account_status = 'deletion_scheduled', "
               "deletion_scheduled_for = now() + interval '20 days' where id = %s", going)
        self.q("update public.profiles set blocked_until = now() + interval '3 hours' where id = %s", child)
        for u in (held, going, child):
            self.made(u, 48)
        self.assertEqual(self.sweep(), 0)
        self.as_owner()
        self.q("update public.profiles set blocked_until = now() - interval '1 hour' where id = %s", child)
        self.assertEqual(self.sweep(), 1, 'once the wait is over, an empty account goes like any other')
        self.assertFalse(self.exists(child))

    def test_g6_07_only_the_server_runs_the_sweep(self):
        u = self.new_user('919811100014')
        self.as_user(u)
        self.assertIsNotNone(self.denied('select private.sweep_unset_accounts()'))
        self.as_anon()
        self.assertIsNotNone(self.denied('select private.sweep_unset_accounts()'))
        self.assertIsNotNone(self.denied("select private.account_has_rows('%s'::uuid)" % u))

    def test_g6_08_the_sweep_runs_every_hour(self):
        self.as_owner()
        try:
            rows = self.q("select schedule from cron.job where jobname = 'sweep-unset-accounts'")
        except psycopg.errors.UndefinedTable:
            self.skipTest('pg_cron is not in this image')
        self.assertEqual(rows, [('23 * * * *',)])


if __name__ == '__main__':
    unittest.main()
