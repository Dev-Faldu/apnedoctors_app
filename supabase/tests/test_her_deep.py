"""Her space, in depth (wave F; docs/product/specs/her-space-deep.md: HD): her day's body log, her changes, her dates,
the week after a birth, a loss, and deleting all her cycle data. Only she can reach any of it; teens never get the
fertility or adult parts.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import unittest

import test_her_space
from test_getting_in import today


class HerDeep(test_her_space.HerSpaceHome.__bases__[0]):
    woman = test_her_space.HerSpaceHome.woman

    def more(self):
        return self.call('select public.my_her_more()')

    def teen_girl(self):
        u = self.teen('919844444444')
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted', onboarding_step = 'data_consent' where id = %s", u)
        self.agreed(u)
        self.call("select public.set_my_space('her', 'periods')")
        return u

    # ---- HD-01 · her day -----------------------------------------------------------------------
    def test_hd_01_flow_cramps_and_what_she_used_saved_and_replaced(self):
        self.woman()
        r = self.call("select public.her_log_body(%s, 'medium', 'strong', 'pad')", today())
        self.assertEqual((r['flow'], r['pain'], r['product'], r['cup_at']), ('medium', 'strong', 'pad', None))
        r = self.call("select public.her_log_body(%s, 'light', null, 'cup')", today())
        self.assertEqual((r['flow'], r['pain'], r['product']), ('light', None, 'cup'))
        self.assertIsNotNone(r['cup_at'])
        cup_at = r['cup_at']
        # saving again with the cup still in keeps when it went in
        self.assertEqual(self.call("select public.her_log_body(%s, 'light', 'none', 'cup')", today())['cup_at'], cup_at)
        self.assertEqual([x['flow'] for x in self.more()['logs']], ['light'])
        # an earlier day: no cup time (that nudge is for today)
        r = self.call("select public.her_log_body(%s, 'heavy', null, 'cup')", today() - datetime.timedelta(days=2))
        self.assertIsNone(r['cup_at'])

    def test_hd_01_only_known_words_this_week_never_the_future(self):
        self.woman()
        self.assertEqual(self.error("select public.her_log_body(%s, 'gushing', null, null)", today())[0], 'field_invalid')
        self.assertEqual(self.error("select public.her_log_body(%s, 'light', null, null)",
                                    today() - datetime.timedelta(days=8))[0], 'day_out_of_range')
        self.assertEqual(self.error("select public.her_log_body(%s, 'light', null, null)",
                                    today() + datetime.timedelta(days=1))[0], 'day_out_of_range')

    # ---- HD-05 · trying: an ovulation test, adults only ----------------------------------------
    def test_hd_05_an_ovulation_test_for_an_adult_never_a_teen(self):
        self.woman('trying')
        self.assertEqual(self.call("select public.her_log_body(%s, null, null, null, 'positive')", today())['test'],
                         'positive')
        self.teen_girl()
        self.assertEqual(self.error("select public.her_log_body(%s, null, null, null, 'positive')", today())[0],
                         'not_for_age')
        self.assertEqual(self.call("select public.her_log_body(%s, 'light', null, 'pad')", today())['flow'], 'light')

    # ---- HD-07 · her changes -------------------------------------------------------------------
    def test_hd_07_changes_none_a_little_a_lot_kept_beside_her_day(self):
        self.woman('changing')
        self.call("select public.her_log_body(%s, 'spotting', null, null)", today())
        r = self.call('select public.her_log_change(%s, 2, 1, 0, null)', today())
        self.assertEqual((r['flow'], r['hot_flushes'], r['sleep_trouble'], r['mood_dips'], r['joint_aches']),
                         ('spotting', 2, 1, 0, None))
        self.assertEqual(self.error('select public.her_log_change(%s, 3, 0, 0, 0)', today())[0], 'field_invalid')
        self.teen_girl()
        self.assertEqual(self.error('select public.her_log_change(%s, 1, 0, 0, 0)', today())[0], 'not_for_age')

    # ---- HD-08, HD-09 · her dates and the week after the birth ---------------------------------
    def test_hd_08_hd_09_due_date_and_born_on_within_reason(self):
        self.woman('pregnant')
        due = today() + datetime.timedelta(days=112)
        self.assertEqual(self.call('select public.her_set_life(%s, null)', due)['due_on'], due.isoformat())
        self.assertEqual(self.more()['life']['due_on'], due.isoformat())
        self.assertEqual(self.error('select public.her_set_life(%s, null)', today() + datetime.timedelta(days=301))[0],
                         'day_out_of_range')
        born = today() - datetime.timedelta(days=19)
        self.assertEqual(self.call('select public.her_set_life(null, %s)', born)['born_on'], born.isoformat())
        self.assertEqual(self.error('select public.her_set_life(null, %s)', today() + datetime.timedelta(days=1))[0],
                         'day_out_of_range')
        self.assertEqual(self.call("select public.her_after_mood('up_down')")['after_mood'], 'up_down')
        self.assertEqual(self.error("select public.her_after_mood('fine')")[0], 'field_invalid')
        self.teen_girl()
        self.assertEqual(self.error('select public.her_set_life(%s, null)', due)[0], 'not_for_age')

    # ---- HD-10 · a loss ------------------------------------------------------------------------
    def test_hd_10_a_loss_puts_pregnancy_away(self):
        u = self.woman('pregnant')
        self.call('select public.her_set_life(%s, null)', today() + datetime.timedelta(days=150))
        r = self.call('select public.her_lost_pregnancy()')
        self.assertEqual((r['loss_on'], r['stage']), (today().isoformat(), 'just_care'))
        m = self.more()
        self.assertEqual((m['stage'], m['life']['due_on'], m['life']['loss_on']), ('just_care', None, today().isoformat()))
        # a new due date later ends the quiet
        self.as_user(u)
        self.call('select public.her_set_life(%s, null)', today() + datetime.timedelta(days=200))
        self.assertIsNone(self.more()['life']['loss_on'])

    # ---- HD-12 · delete all my cycle data ------------------------------------------------------
    def test_hd_12_delete_all_my_cycle_data_keeps_her_space(self):
        self.woman()
        self.call('select public.her_period_started(%s)', today())
        self.call("select public.her_log_day(%s, array['calm'])", today())
        self.call("select public.her_log_body(%s, 'light', null, null)", today())
        self.assertEqual(self.call('select public.her_clear_all()'), {'periods': 1, 'days': 1, 'logs': 1})
        self.assertEqual((self.more()['logs'], self.more()['stage']), ([], 'periods'))
        self.assertEqual(self.call('select public.my_her_space()')['periods'], [])

    # ---- HD-11 · only her ----------------------------------------------------------------------
    def test_hd_11_only_a_confirmed_woman_and_nobody_else_reads_it(self):
        self.woman()
        self.call("select public.her_log_body(%s, 'light', null, null)", today())
        other = self.new_user()
        self.basics(other, *self.years_ago(30), first='Rohan', gender='man')
        self.agreed(other, gender=None)
        self.as_user(other)
        self.assertEqual(self.error('select public.my_her_more()')[0], 'her_needs_check')
        self.assertIsNotNone(self.error('select * from public.her_logs'))
        self.assertIsNotNone(self.error('select * from public.her_life'))


if __name__ == '__main__':
    unittest.main()
