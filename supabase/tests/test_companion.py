"""The companion, wave A (docs/product/specs/companion.md: CO, AU, AI): what the assistant may read and remember, its
log of actions, the built-in automations and the moments they leave.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import unittest

from test_book import BookHelpers, at, soon
from test_getting_in import today
import test_meds
from test_meds import CET, ORS


class Companion(BookHelpers):
    signed = test_meds.Meds.signed
    meds = test_meds.Meds.meds
    key = test_meds.Meds.key
    log = test_meds.Meds.log

    # ---- helpers -------------------------------------------------------------------------------
    def engine(self, when=None):
        self.as_owner()   # pg_cron runs it as the owner
        n = self.call('select private.run_automations(%s)', when) if when else self.call(
            'select private.run_automations()')
        self.as_owner()
        return n

    def companion(self, u):
        self.as_user(u)
        return self.call('select public.my_companion()')

    def moments(self, u, kind=None):
        return [m for m in self.companion(u)['moments'] if kind is None or m['kind'] == kind]

    # ---- AI-01 · what it may read --------------------------------------------------------------
    def test_ai_01_settings_default_on_and_saved(self):
        me = self.patient()
        self.assertEqual(self.companion(me)['settings'], {'read_care': True, 'use_memory': True})
        self.as_user(me)
        self.call('select public.save_ai_settings(false, true)')
        self.assertEqual(self.companion(me)['settings'], {'read_care': False, 'use_memory': True})
        self.as_user(me)
        self.assertEqual(self.error('select public.save_ai_settings(null, true)')[0], 'field_invalid')
        # someone else's are their own
        self.assertEqual(self.companion(self.patient())['settings']['read_care'], True)

    # ---- AI-02 · memory, only what you approved ------------------------------------------------
    def test_ai_02_remember_forget_one_and_all(self):
        me = self.patient()
        self.as_user(me)
        m = self.call('select public.remember(%s)', '  Ba   prefers mornings ')
        self.assertEqual(m['text'], 'Ba prefers mornings')
        self.as_user(me)
        self.assertEqual(self.error('select public.remember(%s)', 'ba prefers MORNINGS')[0], 'already_remembered')
        self.as_user(me)
        self.assertEqual(self.error('select public.remember(%s)', 'x')[0], 'field_invalid')
        self.as_user(me)
        self.assertEqual(self.error('select public.remember(%s)', 'y' * 201)[0], 'field_invalid')
        self.as_user(me)
        self.call('select public.remember(%s)', 'I work night shifts')
        self.assertEqual([x['text'] for x in self.companion(me)['memory']], ['Ba prefers mornings', 'I work night shifts'])
        # nobody else can forget mine, or see it
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error('select public.forget(%s)', m['id'])[0], 'not_found')
        self.assertEqual(self.companion(other)['memory'], [])
        self.as_user(me)
        self.assertEqual(self.call('select public.forget(%s)', m['id']), 1)
        self.as_user(me)
        self.assertEqual(self.call('select public.forget()'), 1)
        self.assertEqual(self.companion(me)['memory'], [])

    def test_ai_02_memory_holds_at_most_50(self):
        me = self.patient()
        for i in range(50):
            self.as_user(me)
            self.call('select public.remember(%s)', f'fact number {i}')
        self.as_user(me)
        self.assertEqual(self.error('select public.remember(%s)', 'one more')[0], 'memory_full')

    # ---- AI-03 · the log of what it did ---------------------------------------------------------
    def test_ai_03_actions_logged_in_my_own_log_only(self):
        me = self.patient()
        self.as_user(me)
        self.call("select public.log_ai_action('book', 'Booked token 4 with Dr Asha Rao at 10:30', 'done')")
        self.as_user(me)
        self.call("select public.log_ai_action('cancel_visit', 'Cancel token 4', 'declined')")
        got = self.companion(me)
        self.assertEqual([(a['intent'], a['outcome']) for a in got['actions']],
                         [('cancel_visit', 'declined'), ('book', 'done')])
        self.assertEqual(got['handled_today'], 1)  # only what was done counts
        self.as_user(me)
        self.assertEqual(self.error("select public.log_ai_action('pay', 'Paid', 'done')")[0], 'field_invalid')
        self.as_user(me)
        self.assertEqual(self.error("select public.log_ai_action('book', 'x', 'done')")[0], 'field_invalid')
        self.assertEqual(self.companion(self.patient())['actions'], [])

    # ---- AU-01 · switches ----------------------------------------------------------------------
    def test_au_01_defaults_on_except_my_own_dose_nudge_and_switches_per_person(self):
        me = self.patient()
        ba = self.person(me)['id']
        autos = {(a['kind'], a['person_id']): a['enabled'] for a in self.companion(me)['automations']}
        self.assertEqual(len(autos), 10)
        self.assertFalse(autos[('dose_missed', None)])
        self.assertTrue(autos[('dose_missed', ba)])
        self.assertTrue(autos[('new_plan', None)])
        self.as_user(me)
        self.call("select public.set_automation('dose_missed', true)")
        self.as_user(me)
        self.call("select public.set_automation('stock_low', false, %s)", ba)
        self.as_user(me)
        self.call("select public.set_automation('stock_low', true, %s)", ba)
        self.as_user(me)
        self.call("select public.set_automation('stock_low', false, %s)", ba)
        autos = {(a['kind'], a['person_id']): a['enabled'] for a in self.companion(me)['automations']}
        self.assertTrue(autos[('dose_missed', None)])
        self.assertFalse(autos[('stock_low', ba)])
        self.assertTrue(autos[('stock_low', None)])
        self.as_user(me)
        self.assertEqual(self.error("select public.set_automation('pay_bills', true)")[0], 'field_invalid')
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error("select public.set_automation('stock_low', false, %s)", ba)[0], 'not_found')

    # ---- AU-02 · a new plan --------------------------------------------------------------------
    def test_au_02_a_signed_plan_is_announced_once_for_me_and_for_ba(self):
        doc, d = self.doctor()
        me = self.patient()
        ba = self.person(me)['id']
        self.signed(doc, d, me, [ORS, CET])
        self.signed(doc, d, me, [ORS], token=4, person=ba)
        self.engine()
        plans = self.moments(me, 'new_plan')
        self.assertEqual(sorted((m['title'], m['body']) for m in plans), [
            ('Asha Rao\'s plan is here.', 'Its 2 medicines are placed in the day already. Check they look right.'),
            ('Savitaben\'s plan from Asha Rao is here.', 'Its medicine is placed in the day already. Check it looks right.'),
        ])
        self.engine()
        self.assertEqual(len(self.moments(me, 'new_plan')), 2)
        # switched off: nothing more
        other = self.patient()
        self.as_user(other)
        self.call("select public.set_automation('new_plan', false)")
        self.signed(doc, d, other, [ORS], token=5)
        self.engine()
        self.assertEqual(self.moments(other, 'new_plan'), [])

    # ---- AU-03 · a token tomorrow --------------------------------------------------------------
    def test_au_03_a_token_tomorrow_from_6_pm_with_be_there_by(self):
        _, d = self.doctor()
        me = self.patient()
        self.book(me, d, at(soon(1), 10, 30))
        self.engine(at(today(), 17, 0))
        self.assertEqual(self.moments(me, 'visit_tomorrow'), [])
        self.engine(at(today(), 18, 30))
        m = self.moments(me, 'visit_tomorrow')
        self.assertEqual(len(m), 1)
        self.assertRegex(m[0]['title'], r'^Tomorrow: token \d+ with Asha Rao\.$')
        self.assertIn('At 10:30', m[0]['body'])
        self.assertIn('Be there by 10:15.', m[0]['body'])
        self.engine(at(today(), 21, 0))
        self.assertEqual(len(self.moments(me, 'visit_tomorrow')), 1)

    # ---- AU-04 · the doctor's check-in ---------------------------------------------------------
    def test_au_04_the_check_in_from_8_am_until_answered(self):
        doc, d = self.doctor()
        me = self.patient()
        v, _ = self.signed(doc, d, me, [ORS])
        self.as_owner()
        self.q('update public.visit_checkins set due_on = %s where visit_id = %s', today(), v)
        self.engine(at(today(), 7, 30))
        self.assertEqual(self.moments(me, 'checkin_due'), [])
        self.engine(at(today(), 8, 5))
        m = self.moments(me, 'checkin_due')
        self.assertEqual((m[0]['title'], m[0]['body']),
                         ('How are you feeling today?', 'Asha Rao asked to know: better, the same, or worse.'))
        # answered before it ran: nothing
        other = self.patient()
        v2, _ = self.signed(doc, d, other, [ORS], token=6)
        self.as_owner()
        self.q('update public.visit_checkins set due_on = %s where visit_id = %s', today(), v2)
        self.as_user(other)
        self.call("select public.answer_checkin(%s, 'better')", v2)
        self.engine(at(today(), 9, 0))
        self.assertEqual(self.moments(other, 'checkin_due'), [])

    # ---- AU-05 · a strip running low -----------------------------------------------------------
    def test_au_05_running_low_only_when_the_course_needs_more(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [CET], days_ago=1)   # one at night, ends in 3 days: 4 more nights with tonight
        k = self.key(me, 'Cetirizine 10 mg tablet')
        self.as_user(me)
        self.call('select public.set_med_stock(%s, 4)', k)
        self.engine()
        self.assertEqual(self.moments(me, 'stock_low'), [])   # exactly enough: no nudge
        self.as_user(me)
        self.call('select public.set_med_stock(%s, 3)', k)
        self.engine()
        m = self.moments(me, 'stock_low')
        self.assertEqual((m[0]['title'], m[0]['body']), ('Cetirizine 10 mg tablet: 3 left.',
                                                         'Time to get more. Your plan is ready to show at the chemist.'))
        self.engine()
        self.assertEqual(len(self.moments(me, 'stock_low')), 1)
        self.as_user(me)
        self.call('select public.set_med_stock(%s, 20)', k)
        self.engine()
        self.assertEqual(len(self.moments(me, 'stock_low')), 1)

    # ---- AU-06 · a dose not marked -------------------------------------------------------------
    def test_au_06_an_hour_after_a_moment_ba_is_not_marked_tells_me(self):
        doc, d = self.doctor()
        me = self.patient()
        ba = self.person(me)['id']
        self.signed(doc, d, me, [ORS], days_ago=1, person=ba)  # breakfast 8:30 by default
        self.engine(at(today(), 9, 15))
        self.assertEqual(self.moments(me, 'dose_missed'), [])
        self.engine(at(today(), 9, 31))
        m = self.moments(me, 'dose_missed')
        self.assertEqual((m[0]['title'], m[0]['body'], m[0]['person_id']),
                         ("Savitaben's breakfast medicines aren't marked yet.", 'Breakfast was at 8:30. A quick call?', ba))
        self.assertEqual(m[0]['data']['medicines'], ['ORS sachet'])

    def test_au_06_taken_or_later_is_not_missed_and_mine_only_when_turned_on(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [ORS], days_ago=1)
        k = self.key(me, 'ORS sachet')
        self.engine(at(today(), 9, 31))
        self.assertEqual(self.moments(me, 'dose_missed'), [])   # my own: off by default
        self.as_user(me)
        self.call("select public.set_automation('dose_missed', true)")
        self.log(me, k, today(), 'morning', 'taken', at(today(), 0, 1))
        self.engine(at(today(), 9, 31))
        self.assertEqual(self.moments(me, 'dose_missed'), [])
        self.engine(at(today(), 14, 31))   # lunch at 1:30, not marked
        m = self.moments(me, 'dose_missed')
        self.assertEqual(m[0]['title'], "Your lunch medicines aren't marked yet.")
        self.assertEqual(m[0]['body'], "Mark them if you've taken them. Lunch was at 1:30.")

    # ---- AU-07 · an account without its yes to care --------------------------------------------
    def test_au_07_nothing_runs_once_the_yes_to_care_is_taken_back(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [ORS])
        self.as_user(me)
        self.call("select public.withdraw_consent('care')")
        self.engine()
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.moments where user_id = %s', me), 0)

    # ---- CO-01, CO-03 · the inbox --------------------------------------------------------------
    def test_co_01_co_03_handled_today_and_seen(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [ORS])
        self.engine()
        got = self.companion(me)
        self.assertEqual(got['handled_today'], 1)
        self.assertEqual([m['seen'] for m in got['moments']], [False])
        self.as_user(me)
        self.assertEqual(self.call('select public.moments_seen()'), 1)
        self.assertEqual([m['seen'] for m in self.moments(me)], [True])
        # only mine
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.call('select public.moments_seen(%s)', [got['moments'][0]['id']]), 0)

    def test_co_sec_the_engine_is_the_servers_alone(self):
        me = self.patient()
        self.as_user(me)
        self.assertTrue(self.denied('select private.run_automations()'))
        self.as_anon()
        self.assertTrue(self.denied('select public.my_companion()'))


if __name__ == '__main__':
    unittest.main()
