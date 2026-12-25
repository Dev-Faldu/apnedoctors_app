"""X14 down for maintenance (plan/deep/10-plans-and-system.md X14; 20261225190000_app_maintenance): the team says
ApneDoctors is paused until a time, and app_requirements() tells every app, signed in or not. Nothing else changes.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import unittest

from test_database import Db


class AppMaintenance(Db):

    def pause(self, value_sql):
        self.as_owner()
        self.q(f"insert into private.app_config (key, value) values ('maintenance', {value_sql}) "
               "on conflict (key) do update set value = excluded.value")

    def requirements(self, who=None):
        if who is None:
            self.as_anon()
        else:
            self.as_user(who)
        return self.one('select public.app_requirements()')

    def test_mt_01_nothing_paused_answers_exactly_as_before(self):
        self.assertEqual(self.requirements(), {'min_version': {'android': '0.1.0', 'ios': '0.1.0'}})

    def test_mt_02_a_pause_still_to_come_is_told_to_anyone_signed_in_or_not(self):
        self.pause("jsonb_build_object('until', now() + interval '2 hours')")
        r = self.requirements()
        self.assertEqual(set(r), {'min_version', 'maintenance'})
        self.assertEqual(r['min_version'], {'android': '0.1.0', 'ios': '0.1.0'})
        self.as_owner()
        self.assertTrue(self.one("select %s::timestamptz = now() + interval '2 hours'", r['maintenance']['until']))
        self.as_owner()
        u = self.new_user()
        self.assertEqual(set(self.requirements(u)), {'min_version', 'maintenance'})

    def test_mt_03_a_pause_past_its_time_over_a_day_ahead_or_not_a_time_is_ignored(self):
        for value in ("jsonb_build_object('until', now() - interval '1 minute')",
                      "jsonb_build_object('until', now() + interval '25 hours')",
                      "'{\"until\": \"after lunch\"}'::jsonb",
                      "'{}'::jsonb"):
            self.pause(value)
            self.assertEqual(self.requirements(), {'min_version': {'android': '0.1.0', 'ios': '0.1.0'}}, value)

    def test_mt_04_only_the_team_sets_it_an_app_can_only_read(self):
        u = self.new_user()
        self.as_user(u)
        self.assertIsNotNone(self.denied(
            "insert into private.app_config (key, value) values ('maintenance', '{}'::jsonb)"))
        self.as_anon()
        self.assertIsNotNone(self.denied("delete from private.app_config where key = 'min_version'"))


if __name__ == '__main__':
    unittest.main()
