"""Her space for women now, the Aadhaar check at the door later (founder, 2026-12-22: "Woman now, Aadhaar soon").

Migration 20261208090000_her_space_open. Runs every migration on Supabase's own Postgres image as the real roles (see
test_database.py). Case IDs: HO-01–HO-06 (docs/product/specs/her-space.md).
"""
import unittest

from test_getting_in import GettingIn, today


class HerSpaceOpen(GettingIn):
    def person(self, gender='woman', age=30, check=None):
        u = self.new_user()
        self.basics(u, *self.years_ago(age), first='Priya' if gender == 'woman' else 'Rohan', gender=gender)
        self.agreed(u, gender=check)
        self.as_user(u)
        return u

    def test_ho_01_a_woman_from_about_you_opens_her_space_now(self):
        self.person()
        self.assertEqual(self.call('select public.my_gender_check()'),
                         {'checked': False, 'woman': False, 'opens': True, 'needs_check': False})
        self.assertEqual(self.call("select public.set_my_space('her', 'periods')")['kind'], 'her')
        self.call('select public.her_period_started(%s)', today())
        self.call("select public.her_log_body(%s, 'light', null, null)", today())
        self.assertEqual(len(self.call('select public.my_her_space()')['periods']), 1)
        self.assertEqual(len(self.call('select public.my_her_more()')['logs']), 1)

    def test_ho_01_a_girl_gets_the_age_right_parts_only(self):
        u = self.new_user('919833333333')
        self.basics(u, *self.years_ago(15))
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted', onboarding_step = 'data_consent' where id = %s", u)
        self.agreed(u, gender=None)
        self.as_user(u)
        self.assertEqual(self.call("select public.set_my_space('her', 'first_period_waiting')")['kind'], 'her')
        self.assertEqual(self.error("select public.set_my_space('her', 'trying')")[0], 'stage_not_for_age')

    def test_ho_02_anyone_who_didnt_choose_woman_is_refused(self):
        for g in ('man', 'another', 'undisclosed'):
            self.person(gender=g)
            self.assertFalse(self.call('select public.my_gender_check()')['opens'])
            for sql in ("select public.set_my_space('her')", 'select public.my_her_space()',
                        'select public.my_her_more()', 'select public.her_period_started(current_date)'):
                self.assertEqual(self.error(sql)[0], 'her_needs_check', f'{g}: {sql}')

    def test_ho_03_an_aadhaar_check_on_file_always_wins(self):
        self.person(check='M')  # About you said woman; Aadhaar said otherwise
        self.assertEqual(self.call('select public.my_gender_check()'),
                         {'checked': True, 'woman': False, 'opens': False, 'needs_check': False})
        self.assertEqual(self.error("select public.set_my_space('her')")[0], 'her_needs_check')
        self.person(gender='man', check='F')  # and a confirmed woman gets in whatever was typed
        self.assertTrue(self.call('select public.my_gender_check()')['opens'])
        self.assertEqual(self.call("select public.set_my_space('her', 'periods')")['kind'], 'her')

    def test_ho_04_the_switch_puts_the_check_at_the_door_and_her_logs_wait_for_her(self):
        u = self.person()
        self.call("select public.set_my_space('her', 'periods')")
        self.call('select public.her_period_started(%s)', today())
        self.door(True)
        self.as_user(u)
        self.assertEqual(self.call('select public.my_gender_check()'),
                         {'checked': False, 'woman': False, 'opens': False, 'needs_check': True})
        for sql in ('select public.my_her_space()', 'select public.my_her_more()',
                    "select public.her_log_body(current_date, 'light', null, null)"):
            self.assertEqual(self.error(sql)[0], 'her_needs_check', sql)
        self.assertEqual(self.checked(u, 'F'), {'result': 'woman'})  # she confirms with Aadhaar
        self.as_user(u)
        self.assertEqual(len(self.call('select public.my_her_space()')['periods']), 1, 'her logs waited for her')

    def test_ho_05_a_missing_switch_fails_closed(self):
        self.person()
        self.as_owner()
        self.q("delete from private.switches where name = 'her_needs_aadhaar' returning name")
        self.as_user(self.person())
        self.assertEqual(self.call('select public.my_gender_check()')['needs_check'], True)
        self.assertEqual(self.error('select public.my_her_space()')[0], 'her_needs_check')

    def test_ho_06_nobody_but_the_owner_reads_or_turns_the_switch(self):
        self.person()
        for sql in ('select * from private.switches', "update private.switches set is_on = false",
                    'select private.her_needs_aadhaar()', 'select private.her_opens(null::public.profiles)'):
            self.assertIsNotNone(self.error(sql), sql)
        self.as_anon()
        self.assertIsNotNone(self.error('select * from private.switches'))
        self.assertIsNotNone(self.error('select public.my_gender_check()'))


if __name__ == '__main__':
    unittest.main()
