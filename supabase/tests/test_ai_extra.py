"""The AI they take, they pay for (founder, 2026-12-27), as Anthropic does for its Pro customers: the plan's included
use, the model each person picks, and extra usage on paid credit at the real cost times the commission. AIX-01 … AIX-07.
"""
import json
import unittest

from test_ai_plans import AiBase


class AiExtra(AiBase):
    def topup(self, uid, paid_paise, ref):
        return self.svc('select public.ai_credit_topup(%s, %s, %s)', uid, paid_paise, ref)

    def credit(self, uid):
        self.as_owner()
        return self.q('select coalesce(sum(paise), 0) from public.ai_credit where user_id = %s', uid)[0][0]

    def spend_plan(self, uid):
        """Uses the plan's included 5-hour window, Fast's most at a time, until it can't pay for one more."""
        while self.allow(uid).get('paid_from') == 'plan':
            self.use(uid, i=6000, o=4000)

    def test_aix_01_each_person_picks_a_model_from_those_offered(self):
        u = self.adult()
        self.plan(u)
        m = self.mine(u)
        self.assertEqual(m['model'], 'claude-haiku-5-5')
        self.assertEqual([(x['label'], x['faster']) for x in m['models']], [('Fast', 1), ('Deeper', 20), ('Deepest', 40)])
        self.pick(u, 'claude-opus-5-6')
        self.assertEqual(self.mine(u)['model'], 'claude-opus-5-6')
        self.as_user(u)
        self.assertEqual(self.error("select public.set_ai_model('gpt-5')")[0], 'field_invalid')
        # a model taken off the list falls back to the default, never a model nobody offers
        self.set_ai('{models}', [{'id': 'claude-haiku-5-5', 'label': 'Fast'}])
        self.assertEqual(self.mine(u)['model'], 'claude-haiku-5-5')
        self.assertEqual(self.allow(u)['model'], 'claude-haiku-5-5')
        # the pick never changes the other settings
        self.as_owner()
        self.assertEqual(self.q('select read_care, use_memory from public.ai_settings where user_id = %s', u),
                         [(True, True)])

    def test_aix_02_credit_is_what_was_paid_less_gst_and_the_fee_once_per_payment(self):
        u = self.adult()
        self.plan(u)
        # ₹118 paid: ₹100 after GST, less 2.36% of ₹118 for the payment fee = ₹97.21
        self.assertEqual(self.topup(u, 11800, 'pay_1'), {'credit_paise': 9721, 'left_paise': 9721})
        self.assertEqual(self.mine(u)['credit_rupees'], 97.21)
        self.as_owner()
        self.cur.execute('set local role service_role')
        self.assertEqual(self.error("select public.ai_credit_topup(%s, 11800, 'pay_1')", u)[0], 'already_added')
        self.assertEqual(self.error("select public.ai_credit_topup(%s, 50, 'pay_2')", u)[0], 'field_invalid')
        self.assertEqual(self.error("select public.ai_credit_topup(%s, 11800, null)", u)[0], 'field_invalid')

    def test_aix_03_once_the_included_use_is_spent_extra_usage_goes_on_at_cost_times_the_commission(self):
        u = self.adult()
        self.plan(u)
        self.spend_plan(u)
        self.assertEqual(self.allow(u)['why'], 'window')
        self.topup(u, 11800, 'pay_1')
        a = self.allow(u)
        self.assertEqual((a['allowed'], a['paid_from']), (True, 'credit'))
        before = self.mine(u)['session']['used']
        # an answer that costs more than the window has left (Fast's most, 25 paise; 23 left) goes on the credit
        r = self.use(u, i=6000, o=4000)
        self.assertEqual(r, {'cost_paise': 25, 'paid_from': 'credit', 'charged_paise': 75})
        self.assertEqual(self.credit(u), 9721 - 75)
        # extra usage never counts against the plan's windows
        self.assertEqual(self.mine(u)['session']['used'], before)
        # one the window can still cover (a usual question, 4 paise) comes from the plan, never the credit
        self.assertEqual(self.use(u, i=1200, o=600)['paid_from'], 'plan')
        self.assertEqual(self.credit(u), 9721 - 75)

    def test_aix_04_deepest_on_plus_runs_on_credit_only(self):
        u = self.adult()
        self.plan(u)
        self.pick(u, 'claude-opus-5-6')
        self.assertEqual(self.allow(u)['why'], 'needs_credit')
        # Opus's most is 988 paise; times 3 is 2,964: ₹29.64 of credit is needed before it starts
        self.topup(u, 3000, 'pay_small')  # ₹30 paid is ₹24.71 of credit: not enough
        self.assertEqual(self.allow(u)['why'], 'needs_credit')
        self.topup(u, 11800, 'pay_1')
        a = self.allow(u)
        self.assertEqual((a['allowed'], a['paid_from'], a['model']), (True, 'credit', 'claude-opus-5-6'))
        r = self.use(u, 'claude-opus-5-6', i=1200, o=600)  # 16,800 millionths of a dollar: 160 paise
        self.assertEqual(r, {'cost_paise': 160, 'paid_from': 'credit', 'charged_paise': 480})
        self.assertEqual(self.mine(u)['session'], {'used': 0, 'resets_at': None})

    def test_aix_05_every_answer_on_credit_is_charged_at_least_the_commission_over_its_cost(self):
        u = self.adult()
        self.plan(u, 'pro')
        self.topup(u, 500000, 'pay_big')
        self.pick(u, 'claude-sonnet-5-6')
        self.spend_plan(u)
        for i, o in ((10, 1), (1200, 600), (6000, 4000), (3, 0)):
            self.use(u, 'claude-sonnet-5-6', i=i, o=o)
        self.as_owner()
        rows = self.q("select cost_paise, charged_paise from public.ai_usage where user_id = %s and paid_from = 'credit'",
                      u)
        self.assertGreater(len(rows), 0)
        for cost, charged in rows:
            self.assertGreaterEqual(charged, 3 * cost)
        # the commission is the founder's number
        self.set_ai('{commission}', 5)
        r = self.use(u, 'claude-sonnet-5-6', i=6000, o=4000)  # Sonnet's most, 494 paise: more than the window has left
        self.assertEqual((r['paid_from'], r['charged_paise']), ('credit', 2470))
        # below 1 (selling under cost) the assistant stops rather than lose money
        self.set_ai('{commission}', 0.5)
        self.assertEqual(self.allow(u)['why'], 'not_ready')

    def test_aix_06_no_person_adds_credit_reads_the_ledger_or_picks_for_someone_else(self):
        u, v = self.adult(), self.adult()
        self.plan(u)
        self.as_user(u)
        for sql in ('select * from public.ai_credit',
                    "select public.ai_credit_topup('%s', 100000, 'mine')" % u,
                    "insert into public.ai_credit (user_id, paise, kind) values ('%s', 100000, 'topup')" % u):
            self.assertIsNotNone(self.error(sql), sql)
        self.pick(v, 'claude-opus-5-6')
        self.assertEqual(self.mine(u)['model'], 'claude-haiku-5-5')
        self.as_anon()
        self.assertIsNotNone(self.error("select public.set_ai_model('claude-haiku-5-5')"))

    def test_aix_07_without_a_plan_credit_does_nothing_and_everything_goes_with_the_account(self):
        u = self.adult()
        self.topup(u, 11800, 'pay_1')
        self.assertEqual(self.allow(u), {'allowed': False, 'why': 'no_plan'})
        self.plan(u)
        self.spend_plan(u)
        self.use(u, i=1200, o=600)
        self.as_owner()
        self.cur.execute('delete from auth.users where id = %s', (u,))
        for t in ('public.ai_credit', 'public.ai_usage', 'public.subscriptions', 'public.ai_settings'):
            self.assertEqual(self.q(f'select count(*) from {t} where user_id = %s', u), [(0,)], t)


if __name__ == '__main__':
    unittest.main()
