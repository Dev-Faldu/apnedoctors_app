"""Family's AI is one shared pool (founder, 2026-12-27): the payer adds up to four people from their fam, and the five
share the plan's 5-hour window and week. AIF-01 … AIF-06.
"""
import unittest

from test_ai_plans import AiBase


class AiFamily(AiBase):
    # fam's own helpers (copied, so fam's tests don't run twice)
    def person(self, first='Priya'):
        u = self.new_user()
        self.basics(u, *self.years_ago(30), first=first)
        self.agreed(u, gender=None)
        return u

    def invite(self, owner, name='Papa', relation='father'):
        self.as_user(owner)
        return self.call('select public.fam_invite(%s, %s)', name, relation)

    def joined(self):
        priya = self.person('Priya')
        code = self.invite(priya)['code']
        papa = self.person('Rakesh')
        self.call("select public.fam_join(%s, array['visits', 'okay'])", code)
        link = self.call('select public.my_fam()')['look_out_for_me'][0]['id']
        return priya, papa, link

    def family(self, owner):
        self.as_user(owner)
        return self.call('select public.family_plan()')

    def put(self, owner, link, on=True):
        self.as_user(owner)
        return self.call('select public.family_plan_set(%s, %s)', link, on)

    def test_aif_01_the_payer_adds_someone_from_their_fam_and_they_share_the_pool(self):
        priya, papa, link = self.joined()
        self.assertEqual(self.allow(papa), {'allowed': False, 'why': 'no_plan'})
        self.plan(priya, 'family')
        f = self.family(priya)
        self.assertEqual((f['family'], f['room'], f['on']), (True, 4, []))
        self.assertEqual([x['name'] for x in f['can_add']], ['Papa'])
        f = self.put(priya, link)
        self.assertEqual((f['room'], [x['name'] for x in f['on']], f['can_add']), (3, ['Papa'], []))
        a = self.allow(papa)
        self.assertEqual((a['allowed'], a['plan'], a['paid_from']), (True, 'family', 'plan'))
        m = self.mine(papa)
        self.assertEqual((m['plan'], m['shared_by']), ('family', 'Priya'))
        self.assertEqual(self.mine(priya)['members'], 1)

    def test_aif_02_what_one_uses_comes_off_the_whole_familys_window(self):
        priya, papa, link = self.joined()
        self.plan(priya, 'family')
        self.put(priya, link)
        self.use(papa, i=6000, o=4000)  # 25 paise of Family's 197-paise window
        self.assertEqual(self.mine(priya)['session']['used'], self.mine(papa)['session']['used'])
        self.assertGreater(self.mine(priya)['session']['used'], 0)
        while self.allow(priya).get('paid_from') == 'plan':
            self.use(priya, i=6000, o=4000)
        self.assertEqual(self.allow(papa)['why'], 'window')  # spent by Priya, closed for Papa too
        self.as_owner()
        self.assertEqual(self.q("select count(distinct pool_owner) from public.ai_usage where user_id in (%s, %s)",
                                priya, papa), [(1,)])

    def test_aif_03_only_from_the_payers_fam_and_at_most_four(self):
        priya, papa, link = self.joined()
        self.as_user(priya)
        self.assertEqual(self.error('select public.family_plan_set(%s, true)', link)[0], 'no_family_plan')
        self.plan(priya, 'family')
        stranger = self.person('Asha')
        self.as_user(stranger)
        self.assertEqual(self.error('select public.family_plan_set(%s, true)', link)[0], 'no_family_plan')
        self.plan(stranger, 'family')
        self.as_user(stranger)
        self.assertEqual(self.error('select public.family_plan_set(%s, true)', link)[0], 'not_in_fam')
        # four on the plan, then a fifth is refused
        links = []
        for name in ('Ba', 'Kaka', 'Didi', 'Bhai'):
            code = self.invite(priya, name, 'other')['code']
            self.person(name)
            self.call("select public.fam_join(%s, array['okay'])", code)
            self.as_user(priya)
            links.append(next(x['link_id'] for x in self.call('select public.family_plan()')['can_add']
                              if x['name'] == name))
        for x in links:
            self.put(priya, x)
        self.as_user(priya)
        self.assertEqual(self.error('select public.family_plan_set(%s, true)', link)[0], 'family_full')
        self.assertEqual(self.put(priya, links[0], False)['room'], 1)

    def test_aif_04_a_persons_own_better_plan_wins_and_their_credit_stays_their_own(self):
        priya, papa, link = self.joined()
        self.plan(priya, 'family')
        self.put(priya, link)
        self.plan(papa, 'pro')
        self.assertEqual(self.mine(papa)['plan'], 'pro')
        self.assertIsNone(self.mine(papa)['shared_by'])
        self.svc('select public.ai_credit_topup(%s, 11800, %s)', priya, 'pay_p')
        self.assertEqual(self.mine(papa)['credit_rupees'], 0)
        self.assertEqual(self.mine(priya)['credit_rupees'], 97.21)

    def test_aif_05_they_can_leave_and_a_link_ended_takes_nothing_but_the_link(self):
        priya, papa, link = self.joined()
        self.plan(priya, 'family')
        self.put(priya, link)
        self.as_user(papa)
        self.call('select public.family_plan_leave()')
        self.assertEqual(self.allow(papa), {'allowed': False, 'why': 'no_plan'})
        self.assertEqual(self.family(priya)['room'], 4)
        # a Plus plan never shares
        self.plan(priya, 'plus', ends=60)
        self.as_owner()
        self.cur.execute("delete from public.subscriptions where user_id = %s and plan = 'family'", (priya,))
        self.as_user(priya)
        self.assertEqual(self.family(priya), {'family': False})
        self.as_user(priya)
        self.assertEqual(self.error('select public.family_plan_set(%s, true)', link)[0], 'no_family_plan')

    def test_aif_06_nobody_else_reads_or_writes_the_members(self):
        priya, papa, link = self.joined()
        self.plan(priya, 'family')
        self.put(priya, link)
        self.as_user(papa)
        for sql in ('select * from public.subscription_members',
                    "insert into public.subscription_members values (gen_random_uuid(), auth.uid())"):
            self.assertIsNotNone(self.error(sql), sql)
        self.as_user(papa)
        self.assertEqual(self.call('select public.family_plan()'), {'family': False})
        self.as_anon()
        self.assertIsNotNone(self.error('select public.family_plan()'))


if __name__ == '__main__':
    unittest.main()
