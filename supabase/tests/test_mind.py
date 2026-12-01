"""Mind, and his space (wave F, part 2; docs/product/specs/mind-and-his-space.md: MN, HM): a one-tap check-in a day,
his day, and a plan to quit tobacco. Only the person reaches any of it, after the care consent; never their words.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import unittest

from test_getting_in import GettingIn, today


def ago(days):
    return today() - datetime.timedelta(days=days)


class Mind(GettingIn):
    def man(self, space='his'):
        u = self.adult()
        self.agreed(u, gender=None)
        if space:
            self.call('select public.set_my_space(%s)', space)
        return u

    # ---- MN · Mind ------------------------------------------------------------------------------
    def test_mn_01_one_check_in_a_day_and_a_second_tap_replaces_it(self):
        self.man()
        r = self.call("select public.mind_check_in('low', array['work', 'sleep'])")
        self.assertEqual(r, {'day': today().isoformat(), 'mood': 'low', 'about': ['work', 'sleep']})
        self.call("select public.mind_check_in('okay')")
        m = self.call('select public.my_mind()')
        self.assertEqual(m['checkins'], [{'day': today().isoformat(), 'mood': 'okay', 'about': []}])
        self.assertEqual((m['today'], m['teen']), (today().isoformat(), False))

    def test_mn_01_only_the_known_moods_and_words_and_at_most_four(self):
        self.man()
        for sql in ("select public.mind_check_in('sad')", 'select public.mind_check_in(null)',
                    "select public.mind_check_in('okay', array['my boss is awful'])",
                    "select public.mind_check_in('okay', array['work','studies','family','friends','love'])"):
            self.assertEqual(self.error(sql), ('field_invalid', None), sql)

    def test_mn_02_her_last_thirty_days_only(self):
        u = self.man()
        self.as_owner()
        for d in (0, 3, 30, 31):
            self.q("insert into public.mind_checkins (person_id, day, mood) values (%s, %s, 'good')", u, ago(d))
        self.as_user(u)
        self.assertEqual([c['day'] for c in self.call('select public.my_mind()')['checkins']],
                         [ago(30).isoformat(), ago(3).isoformat(), today().isoformat()])

    def test_mn_03_a_teen_can_check_in_and_is_told_so(self):
        u = self.teen('919855555555')
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted', onboarding_step = 'data_consent' where id = %s", u)
        self.agreed(u, gender=None)
        self.call("select public.mind_check_in('really_low')")
        self.assertTrue(self.call('select public.my_mind()')['teen'])

    def test_mn_07_forget_every_check_in(self):
        self.man()
        self.call("select public.mind_check_in('great')")
        self.assertEqual(self.call('select public.mind_forget()'), {'checkins': 1})
        self.assertEqual(self.call('select public.my_mind()')['checkins'], [])

    # ---- HM · his space -------------------------------------------------------------------------
    def test_hm_01_his_day_saved_replaced_and_cleared_part_by_part(self):
        self.man()
        r = self.call("select public.space_log_day(%s, 'rough', 'a_lot', null)", today())
        self.assertEqual(r, {'day': today().isoformat(), 'sleep': 'rough', 'stress': 'a_lot', 'moved': None})
        self.call("select public.space_log_day(%s, 'rough', 'some', 'walked')", today())
        self.call("select public.space_log_day(%s, null, null, 'rest')", ago(7))
        h = self.call('select public.my_space_home()')
        self.assertEqual(h['days'], [
            {'day': ago(7).isoformat(), 'sleep': None, 'stress': None, 'moved': 'rest'},
            {'day': today().isoformat(), 'sleep': 'rough', 'stress': 'some', 'moved': 'walked'},
        ])
        self.assertEqual((h['kind'], h['teen'], h['quit']), ('his', False, None))

    def test_hm_01_only_known_words_this_week_never_the_future(self):
        self.man()
        self.assertEqual(self.error("select public.space_log_day(%s, 'great', null, null)", today()), ('field_invalid', None))
        for d in (ago(-1), ago(8), None):
            self.assertEqual(self.error("select public.space_log_day(%s, 'okay', null, null)", d), ('day_out_of_range', None))

    def test_hm_02_your_space_has_its_topics(self):
        u = self.adult()
        self.agreed(u, gender=None)
        self.call("select public.set_my_space('your', null, array['mind', 'mens_health'])")
        h = self.call('select public.my_space_home()')
        self.assertEqual((h['kind'], h['topics']), ('your', ['mind', 'mens_health']))

    def test_hm_04_a_quit_plan_within_reason(self):
        self.man()
        r = self.call("select public.quit_set(array['cigarettes', 'chewing'], %s)", ago(10))
        self.assertEqual(r, {'uses': ['cigarettes', 'chewing'], 'quit_on': ago(10).isoformat()})
        self.assertEqual(self.call('select public.my_space_home()')['quit'], r)
        for d in (ago(366), ago(-31), None):
            self.assertEqual(self.error("select public.quit_set(array['bidi'], %s)", d), ('day_out_of_range', None))
        for uses in ("array['cigars']", "'{}'::text[]", 'null'):
            self.assertEqual(self.error(f'select public.quit_set({uses}, %s)', today()), ('field_invalid', None))

    def test_hm_05_had_one_starts_again_from_today(self):
        self.man()
        self.assertEqual(self.error('select public.quit_again()'), ('no_plan', None))
        self.call("select public.quit_set(array['vape'], %s)", ago(20))
        self.assertEqual(self.call('select public.quit_again()')['quit_on'], today().isoformat())

    def test_hm_07_clear_his_space_keeps_the_space(self):
        self.man()
        self.call("select public.space_log_day(%s, 'okay', null, null)", today())
        self.call("select public.quit_set(array['bidi'], %s)", today())
        self.assertEqual(self.call('select public.space_clear()'), {'days': 1, 'quit': 1})
        h = self.call('select public.my_space_home()')
        self.assertEqual((h['kind'], h['days'], h['quit']), ('his', [], None))

    # ---- the walls ------------------------------------------------------------------------------
    def test_mn_hm_only_after_the_care_consent_and_nobody_else(self):
        u = self.adult()
        self.as_user(u)
        for sql in ('select public.my_mind()', "select public.mind_check_in('okay')", 'select public.my_space_home()',
                    "select public.space_log_day(current_date, 'okay', null, null)",
                    "select public.quit_set(array['bidi'], current_date)"):
            self.assertEqual(self.error(sql), ('consent_needed', None), sql)
        self.agreed(u, gender=None)
        self.call("select public.mind_check_in('low', array['money'])")
        self.call("select public.space_log_day(current_date, 'rough', null, null)")
        other = self.man()
        self.assertEqual(self.call('select public.my_mind()')['checkins'], [])
        self.assertEqual(self.call('select public.my_space_home()')['days'], [])
        self.assertIsNotNone(other)
        for role in ('anon', 'authenticated'):
            self.as_owner()
            self.cur.execute(f'set local role {role}')
            for table in ('mind_checkins', 'space_days', 'quit_plans'):
                self.assertIsNotNone(self.error(f'select * from public.{table}'), (role, table))

    def test_mn_hm_go_with_the_account(self):
        u = self.man()
        self.call("select public.mind_check_in('good')")
        self.call("select public.quit_set(array['bidi'], current_date)")
        self.as_owner()
        self.q('delete from auth.users where id = %s', u)
        self.assertEqual(self.q('select count(*) from public.mind_checkins')[0][0], 0)
        self.assertEqual(self.q('select count(*) from public.quit_plans')[0][0], 0)


if __name__ == '__main__':
    unittest.main()
