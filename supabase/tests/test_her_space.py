"""Her space on the server (HS1, the lotus): her periods and how she feels, readable by her alone.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py). Case IDs come from
docs/product/specs/her-space.md.
"""
import datetime
import unittest

from test_getting_in import GettingIn, today


def ago(days):
    return today() - datetime.timedelta(days=days)


class HerSpaceHome(GettingIn):
    def woman(self, stage='periods'):
        u = self.adult()
        self.agreed(u)
        if stage:
            self.call('select public.set_my_space(%s, %s)', 'her', stage)
        return u

    def space(self, since=None):
        return self.call('select public.my_her_space(%s)', since)

    def test_hs_01_only_a_confirmed_woman_with_the_care_consent_gets_in(self):
        u = self.adult()
        self.as_user(u)
        self.assertEqual(self.error('select public.my_her_space()'), ('consent_needed', None))
        self.agreed(u, gender=None)
        self.door(True)  # with the Aadhaar check at the door
        self.as_user(u)
        for sql in ('select public.my_her_space()', 'select public.her_period_started(current_date)',
                    "select public.her_log_day(current_date, array['calm'])"):
            self.assertEqual(self.error(sql), ('her_needs_check', None))
        self.door(False)  # and without it: an Aadhaar check that says otherwise still wins
        self.assertEqual(self.checked(u, 'M'), {'result': 'not_woman'})
        self.as_user(u)
        self.assertEqual(self.error('select public.my_her_space()'), ('her_needs_check', None))

    def test_hs_02_a_new_space_is_empty_and_says_where_she_is(self):
        self.woman('periods')
        self.assertEqual(self.space(), {'today': today().isoformat(), 'stage': 'periods', 'teen': False,
                                        'periods': [], 'days': []})

    def test_hs_02_without_the_welcome_it_still_opens(self):
        self.woman(stage=None)  # "Not now" on the welcome: no space row yet
        self.assertIsNone(self.space()['stage'])

    def test_hs_03_period_started_is_one_tap_and_a_second_tap_changes_nothing(self):
        self.woman()
        t = today().isoformat()
        self.assertEqual(self.call('select public.her_period_started(%s)', today()),
                         {'started_on': t, 'ended_on': None, 'already': False})
        self.assertEqual(self.call('select public.her_period_started(%s)', today()),
                         {'started_on': t, 'ended_on': None, 'already': True})
        self.assertEqual(self.space()['periods'], [{'started_on': t, 'ended_on': None}])

    def test_hs_03_a_day_inside_a_logged_period_returns_that_period(self):
        self.woman()
        self.call('select public.her_period_started(%s)', ago(4))
        r = self.call('select public.her_period_started(%s)', ago(2))
        self.assertEqual((r['started_on'], r['already']), (ago(4).isoformat(), True))
        self.call('select public.her_period_ended(%s)', ago(3))
        # after it ended, a later day is a new period
        self.assertFalse(self.call('select public.her_period_started(%s)', ago(1))['already'])

    def test_hs_04_she_can_say_it_started_earlier_but_never_in_the_future(self):
        self.woman()
        self.assertEqual(self.call('select public.her_period_started(%s)', ago(60))['started_on'], ago(60).isoformat())
        for d in (ago(-1), ago(61)):
            self.assertEqual(self.error('select public.her_period_started(%s)', d), ('day_out_of_range', None))
        self.assertEqual(self.error('select public.her_period_started(null)'), ('day_out_of_range', None))

    def test_hs_05_period_ended_closes_the_latest_one(self):
        self.woman()
        self.assertEqual(self.error('select public.her_period_ended(%s)', today()), ('no_period', None))
        self.call('select public.her_period_started(%s)', ago(5))
        self.assertEqual(self.call('select public.her_period_ended(%s)', today()),
                         {'started_on': ago(5).isoformat(), 'ended_on': today().isoformat()})
        # she corrects the end: it moves
        self.assertEqual(self.call('select public.her_period_ended(%s)', ago(1))['ended_on'], ago(1).isoformat())
        # an end before any start has no period to close
        self.assertEqual(self.error('select public.her_period_ended(%s)', ago(6)), ('no_period', None))

    def test_hs_05_an_end_three_weeks_on_is_refused(self):
        self.woman()
        self.call('select public.her_period_started(%s)', ago(25))
        self.assertEqual(self.error('select public.her_period_ended(%s)', today()), ('too_long', None))

    def test_hs_06_undo_forgets_the_start_and_twice_is_fine(self):
        self.woman()
        self.call('select public.her_period_started(%s)', today())
        self.assertEqual(self.call('select public.her_period_undo(%s)', today()), {'removed': True})
        self.assertEqual(self.call('select public.her_period_undo(%s)', today()), {'removed': False})
        self.assertEqual(self.space()['periods'], [])

    def test_hs_07_hows_today_saves_her_chips_and_nothing_picked_clears_the_day(self):
        self.woman()
        r = self.call("select public.her_log_day(%s, array['low', 'cramps', 'low'])", today())
        self.assertEqual(r, {'day': today().isoformat(), 'feelings': ['cramps', 'low']})
        self.call("select public.her_log_day(%s, array['energetic'])", ago(7))
        self.assertEqual(self.space()['days'], [{'day': ago(7).isoformat(), 'feelings': ['energetic']},
                                                {'day': today().isoformat(), 'feelings': ['cramps', 'low']}])
        self.call("select public.her_log_day(%s, '{}')", today())
        self.assertEqual(len(self.space()['days']), 1)

    def test_hs_07_only_known_chips_and_only_this_week(self):
        self.woman()
        self.assertEqual(self.error("select public.her_log_day(%s, array['weight'])", today()), ('feeling_unknown', None))
        self.assertEqual(self.error("select public.her_log_day(%s, array['calm'])", ago(8)), ('day_out_of_range', None))
        self.assertEqual(self.error("select public.her_log_day(%s, array['calm'])", ago(-1)), ('day_out_of_range', None))

    def test_hs_08_the_lotus_reads_a_year_of_periods_and_the_days_she_asks_for(self):
        u = self.woman()
        self.as_owner()
        for d in (401, 400, 120, 90, 60, 30):
            self.q('insert into public.her_periods (person_id, started_on) values (%s, %s)', u, ago(d))
        self.as_user(u)
        self.assertEqual([p['started_on'] for p in self.space()['periods']],
                         [ago(d).isoformat() for d in (400, 120, 90, 60, 30)])
        self.call("select public.her_log_day(%s, array['calm'])", ago(3))
        self.assertEqual(self.space(ago(2))['days'], [])
        self.assertEqual(len(self.space(ago(3))['days']), 1)

    def test_hs_09_nobody_else_can_read_or_write_it(self):
        a = self.woman()
        self.call('select public.her_period_started(%s)', today())
        self.call("select public.her_log_day(%s, array['calm'])", today())
        b = self.woman()
        self.assertEqual((self.space()['periods'], self.space()['days']), ([], []))
        for table in ('her_periods', 'her_days'):
            self.assertIsNotNone(self.error(f'select * from public.{table}'))
            self.assertIsNotNone(self.error(f'delete from public.{table}'))
        # undo acts on her own periods only
        self.assertEqual(self.call('select public.her_period_undo(%s)', today()), {'removed': False})
        self.as_anon()
        for sql in ('select public.my_her_space()', 'select * from public.her_periods', 'select * from public.her_days'):
            self.assertIsNotNone(self.error(sql))
        self.as_user(a)
        self.assertEqual(len(self.space()['periods']), 1)
        del b

    def test_hs_10_a_teen_is_told_she_is_a_teen_and_her_parent_has_no_way_in(self):
        u = self.teen('919833333333')
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted', onboarding_step = 'data_consent' where id = %s", u)
        self.agreed(u)
        self.call("select public.set_my_space('her', 'first_period_waiting')")
        self.assertEqual((self.space()['teen'], self.space()['stage']), (True, 'first_period_waiting'))
        self.call('select public.her_period_started(%s)', today())
        # her parent is a signed-in person like any other, even a woman with her own space: nothing of hers shows
        self.woman()
        self.assertEqual(self.space()['periods'], [])
        self.assertIsNotNone(self.error('select * from public.her_periods'))

    def test_hs_11_deleting_the_account_deletes_her_logs(self):
        u = self.woman()
        self.call('select public.her_period_started(%s)', today())
        self.call("select public.her_log_day(%s, array['calm'])", today())
        self.as_owner()
        self.q('delete from auth.users where id = %s', u)
        self.assertEqual(self.one('select count(*) from public.her_periods where person_id = %s', u), 0)
        self.assertEqual(self.one('select count(*) from public.her_days where person_id = %s', u), 0)


if __name__ == '__main__':
    unittest.main()
