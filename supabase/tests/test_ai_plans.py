"""The assistant only for people who pay, with limits like Anthropic's (founder, 2026-12-27), on the server.

A paid plan (Plus, Family, Pro) gives the assistant; a 5-hour window and a week, each started by the first answer and
counted in what the answers cost; an answer starts only when what's left can pay for the most it could cost, so a plan's
AI stays under its share of what it brings in. AIP-01 … AIP-10.
"""
import datetime
import json
import unittest

from test_getting_in import GettingIn

UTC = datetime.timezone.utc


class AiBase(GettingIn):
    """The helpers both AI test files share (no tests of its own, so nothing runs twice)."""
    def plan(self, uid, plan='plus', status='active', starts=-1, ends=30, period='month'):
        """A subscription as the payment webhook (or the team by SQL) writes it; days from now."""
        self.as_owner()
        self.cur.execute('set local role service_role')
        self.cur.execute("""insert into public.subscriptions (user_id, plan, period, status, started_at, ends_at, source)
                            values (%s, %s, %s, %s, now() + make_interval(days => %s),
                                    now() + make_interval(days => %s), 'team')""",
                         (uid, plan, period, status, starts, ends))
        self.as_owner()

    def svc(self, sql, *args):
        self.as_owner()
        self.cur.execute('set local role service_role')
        r = self.one(sql, *args)
        self.as_owner()
        return r

    def allow(self, uid, mode='chat'):
        return self.svc('select public.ai_allowance(%s, %s)', uid, mode)

    def use(self, uid, model='claude-haiku-5-5', served=None, i=1000, o=500, mode='chat', cr=0, cw=0):
        return self.svc('select public.ai_record_use(%s, %s, %s, %s, %s, %s, %s, %s)', uid, mode, model, served, i, o,
                        cr, cw)

    def set_ai(self, path, value):
        self.as_owner()
        self.cur.execute("update private.app_config set value = jsonb_set(value, %s, %s::jsonb) where key = 'ai'",
                         (path, json.dumps(value)))

    def pick(self, uid, model):
        """The model this person picked in AI settings (Fast, Deeper, Deepest)."""
        self.as_user(uid)
        self.call('select public.set_ai_model(%s)', model)

    def age(self, uid, hours):
        """Moves everything back in time, as if [hours] had passed: both windows' starts and every answer."""
        self.as_owner()
        self.cur.execute('update private.ai_windows set started_at = started_at - make_interval(hours => %s) '
                         'where user_id = %s', (hours, uid))
        self.cur.execute('update public.ai_usage set at = at - make_interval(hours => %s) where user_id = %s',
                         (hours, uid))

    def mine(self, uid):
        self.as_user(uid)
        return self.call('select public.my_ai_usage()')


class AiPlans(AiBase):
    # ---- AIP-01 ---------------------------------------------------------------------------------
    def test_aip_01_only_a_running_paid_plan_gives_the_assistant(self):
        u = self.adult()
        self.assertEqual(self.allow(u), {'allowed': False, 'why': 'no_plan'})
        self.assertEqual(self.mine(u), {'plan': None, 'credit_rupees': 0})
        # one that hasn't started, one that ended, one stopped: still nothing
        self.plan(u, starts=2, ends=30)
        self.plan(u, starts=-40, ends=-1)
        self.plan(u, status='ended')
        self.assertEqual(self.allow(u)['why'], 'no_plan')
        # a cancelled plan runs until its end, as Anthropic's does
        self.plan(u, status='cancelled', ends=3)
        a = self.allow(u)
        self.assertEqual((a['allowed'], a['plan'], a['model'], a['max_tokens']), (True, 'plus', 'claude-haiku-5-5', 4000))
        self.assertEqual(self.allow(u, 'card')['max_tokens'], 3000)
        self.assertTrue(self.mine(u)['cancelled'])
        # nobody can record an answer without a plan
        v = self.adult()
        self.as_owner()
        self.cur.execute('set local role service_role')
        self.assertEqual(self.error("select public.ai_record_use(%s, 'chat', 'claude-haiku-5-5', null, 10, 10)", v)[0],
                         'no_plan')

    def test_aip_02_the_best_running_plan_wins_and_the_model_is_the_persons_pick(self):
        self.set_ai('{session_of_week}', 0.4)
        u = self.adult()
        self.plan(u, 'plus')
        self.plan(u, 'pro')
        a = self.allow(u)
        self.assertEqual((a['plan'], a['model']), ('pro', 'claude-haiku-5-5'))  # Fast, until they pick another
        self.pick(u, 'claude-sonnet-5-6')
        self.assertEqual(self.allow(u)['model'], 'claude-sonnet-5-6')
        self.assertEqual(self.mine(u)['plan'], 'pro')

    # ---- AIP-03 ---------------------------------------------------------------------------------
    def test_aip_03_an_answer_costs_its_tokens_at_the_dearer_of_the_asked_and_served_model(self):
        u = self.adult()
        self.plan(u)
        # Opus 5.6: 1,000 in at $4/M and 500 out at $20/M = $0.014 = 14,000 millionths; at ₹95 that's 133 paise
        self.assertEqual(self.use(u, 'claude-opus-5-6', i=1000, o=500)['cost_paise'], 133)
        # Haiku asked, but a fallback model not on the list served it: priced at the high default row
        self.assertEqual(self.use(u, 'claude-haiku-5-5', 'claude-opus-4-8', i=1000, o=500)['cost_paise'], 333)
        # cache reads and writes are counted too
        self.assertEqual(self.use(u, 'claude-haiku-5-5', i=0, o=0, cr=1_000_000, cw=0)['cost_paise'], 950)
        self.as_owner()
        rows = self.q('select model, cost_micro_usd, cost_paise from public.ai_usage where user_id = %s order by id', u)
        self.assertEqual(rows, [('claude-opus-5-6', 14000, 133), ('claude-opus-4-8', 35000, 333),
                                ('claude-haiku-5-5', 100000, 950)])

    # ---- AIP-04, AIP-05 -------------------------------------------------------------------------
    def test_aip_04_the_window_starts_with_the_first_answer_and_resets_five_hours_later(self):
        u = self.adult()
        self.plan(u)
        m = self.mine(u)
        self.assertEqual(m['session'], {'used': 0, 'resets_at': None})
        self.assertEqual(m['week'], {'used': 0, 'resets_at': None})
        # Plus: ₹83.25 a month, less GST and the fee, a quarter of it to AI: 394 paise a week, 98 a window
        self.as_owner()
        self.assertEqual(self.q("select week_paise, session_paise from private.ai_limits('plus')"), [(394, 98)])
        self.use(u, i=6000, o=4000)  # Haiku's most: 25 paise
        m = self.mine(u)
        self.assertEqual(m['session']['used'], 26)  # 25 of 98, rounded up
        reset = datetime.datetime.fromisoformat(m['session']['resets_at'])
        self.assertAlmostEqual((reset - datetime.datetime.now(UTC)).total_seconds(), 5 * 3600, delta=60)
        # answers until what's left can't pay for one more at its most (25 paise): 98 - 75 = 23 left after three
        self.use(u, i=6000, o=4000)
        self.use(u, i=6000, o=4000)
        a = self.allow(u)
        self.assertEqual((a['allowed'], a['why']), (False, 'window'))
        self.assertEqual(datetime.datetime.fromisoformat(a['resets_at']), reset)
        # the start of the window doesn't move while it runs
        self.as_owner()
        started = self.q("select started_at from private.ai_windows where user_id = %s and kind = 'session'", u)[0][0]
        # five hours on, a fresh window; the week keeps counting
        self.age(u, 5)
        self.as_owner()
        aged = self.q("select started_at from private.ai_windows where user_id = %s and kind = 'session'", u)[0][0]
        self.assertEqual(started - aged, datetime.timedelta(hours=5))
        self.assertTrue(self.allow(u)['allowed'])
        self.assertEqual(self.mine(u)['session'], {'used': 0, 'resets_at': None})
        self.assertEqual(self.mine(u)['week']['used'], 20)  # 75 of 394, rounded up
        self.use(u)
        self.as_owner()
        again = self.q("select started_at from private.ai_windows where user_id = %s and kind = 'session'", u)[0][0]
        self.assertGreater(again, aged)

    def test_aip_05_the_week_runs_out_too_and_is_said_first(self):
        u = self.adult()
        self.plan(u)
        # 394 paise a week: spend it window by window (98 each), 10 paise an answer
        while True:
            a = self.allow(u)
            if a.get('paid_from') == 'plan':
                self.use(u, i=0, o=2_000)  # 2,000 out at $0.5/M = $0.001: 9.5 paise, rounded up to 10
            elif a.get('why') == 'window':
                self.age(u, 5)
            else:
                break
        self.assertEqual((a['allowed'], a['why']), (False, 'week'))
        self.as_owner()
        start = self.q("select started_at from private.ai_windows where user_id = %s and kind = 'week'", u)[0][0]
        self.assertEqual(datetime.datetime.fromisoformat(a['resets_at']), start + datetime.timedelta(days=7))
        self.assertGreaterEqual(self.mine(u)['week']['used'], 94)
        # a week on, it's all fresh
        self.age(u, 7 * 24)
        self.assertTrue(self.allow(u)['allowed'])

    # ---- AIP-06 ---------------------------------------------------------------------------------
    def test_aip_06_a_plan_never_spends_more_than_its_share_and_a_model_too_dear_for_it_is_off(self):
        # Opus 5.6 at its most (6,000 in, 4,000 out) is 988 paise: more than even Pro's 5-hour window, so Deepest runs
        # only on extra usage (credit); Fast fits the plan
        u = self.adult()
        self.plan(u, 'pro')
        self.pick(u, 'claude-opus-5-6')
        self.assertEqual(self.allow(u), {'allowed': False, 'why': 'needs_credit', 'plan': 'pro',
                                         'model': 'claude-opus-5-6'})
        self.pick(u, 'claude-haiku-5-5')
        self.assertTrue(self.allow(u)['allowed'])
        # the share follows the founder's number: half the share, half the limit
        self.as_owner()
        before = self.q("select week_paise from private.ai_limits('pro')")[0][0]
        self.set_ai('{ai_share}', 0.125)
        after = self.q("select week_paise from private.ai_limits('pro')")[0][0]
        self.assertIn(after, (before // 2, before // 2 - 1, before // 2 + 1))
        # whatever is spent in a window never passes its limit: every answer starts only with its most left over
        self.set_ai('{ai_share}', 0.25)
        spent = 0
        while self.allow(u)['allowed']:
            self.use(u, i=6000, o=4000)
            spent += 25
        self.as_owner()
        limit = self.q("select session_paise from private.ai_limits('pro')")[0][0]
        self.assertLessEqual(spent, limit)
        self.assertGreater(spent, limit - 25 * 2)

    # ---- AIP-07, AIP-08, AIP-10 -----------------------------------------------------------------
    def test_aip_07_you_see_only_your_own_share_used_never_money_or_anyone_elses(self):
        u, v = self.adult(), self.adult()
        self.plan(u)
        self.plan(v)
        self.use(v, i=6000, o=4000)
        m = self.mine(u)
        self.assertEqual(set(m), {'plan', 'ends_at', 'cancelled', 'session', 'week', 'model', 'models', 'credit_rupees',
                                  'shared_by', 'members'})
        self.assertEqual(m['session']['used'], 0)
        self.assertNotIn('paise', json.dumps(m))
        self.as_anon()
        self.assertIsNotNone(self.error('select public.my_ai_usage()'))

    def test_aip_08_no_person_reads_plans_or_use_or_gives_themselves_the_assistant(self):
        u = self.adult()
        self.plan(u)
        self.as_user(u)
        for sql in ('select * from public.subscriptions', 'select * from public.ai_usage',
                    "select public.ai_allowance('%s', 'chat')" % u,
                    "select public.ai_record_use('%s', 'chat', 'claude-haiku-5-5', null, 1, 1)" % u,
                    "insert into public.subscriptions (user_id, plan, period, ends_at, source) "
                    "values ('%s', 'pro', 'year', now() + interval '1 year', 'team')" % u,
                    'select * from private.ai_windows'):
            self.assertIsNotNone(self.error(sql), sql)
        self.as_anon()
        self.assertIsNotNone(self.error("select public.ai_allowance('%s', 'chat')" % u))
        self.assertIsNotNone(self.error('select * from public.subscriptions'))

    def test_aip_10_a_wrong_mode_or_plan_is_refused(self):
        u = self.adult()
        self.plan(u)
        self.as_owner()
        self.cur.execute('set local role service_role')
        self.assertEqual(self.error("select public.ai_allowance(%s, 'poem')", u)[0], 'bad_mode')
        self.assertIsNotNone(self.error("insert into public.subscriptions (user_id, plan, period, ends_at, source) "
                                        "values (%s, 'gold', 'month', now() + interval '1 day', 'team')", u))

    # ---- AIP-09 ---------------------------------------------------------------------------------
    def test_aip_09_everything_goes_with_the_account(self):
        u = self.adult()
        self.plan(u)
        self.use(u)
        self.as_owner()
        self.cur.execute('delete from auth.users where id = %s', (u,))
        for t in ('public.subscriptions', 'public.ai_usage', 'private.ai_windows'):
            self.assertEqual(self.q(f'select count(*) from {t} where user_id = %s', u), [(0,)], t)


if __name__ == '__main__':
    unittest.main()
