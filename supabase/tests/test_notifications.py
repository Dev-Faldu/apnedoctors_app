"""Notifications on the server (GS8): what may tap you, the last step of setup.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py). Case IDs come from
docs/product/specs/getting-in.md (GS8).
"""
import unittest

from test_getting_in import GettingIn


class Notifications(GettingIn):
    def at(self, step):
        u = self.adult()
        self.as_owner()
        self.q('update public.profiles set onboarding_step = %s where id = %s', step, u)
        self.as_user(u)
        return u

    def save(self, *flags):
        return self.call('select public.save_notification_choices(%s, %s, %s, %s, %s, %s)', *flags)

    def test_gi_100_saving_finishes_setup(self):
        u = self.at('notifications')
        self.assertEqual(self.save(True, True, False, True, True, True), {'next_step': 'done'})
        p = self.profile(u)
        self.assertEqual(p['onboarding_step'], 'done')
        self.assertIsNotNone(p['onboarded_at'])
        self.assertEqual(self.call('select public.my_notification_choices()'),
                         {'visits': True, 'medicines': True, 'family': False, 'handled': True, 'quiet_nights': True,
                          'os_allowed': True})

    def test_gi_101_not_now_keeps_the_kind_defaults_and_finishes_setup_too(self):
        u = self.at('notifications')
        self.assertEqual(self.call('select public.save_notification_choices()'), {'next_step': 'done'})
        self.assertEqual(self.call('select public.my_notification_choices()')['os_allowed'], False)
        self.assertEqual(self.profile(u)['onboarding_step'], 'done')

    def test_gi_102_changing_them_later_never_moves_setup(self):
        u = self.at('done')
        self.assertEqual(self.save(False, False, False, False, False, False), {'next_step': 'done'})
        self.assertEqual(self.call('select public.my_notification_choices()')['quiet_nights'], False)
        self.assertEqual(self.profile(u)['onboarding_step'], 'done')
        # a step before notifications is left alone
        v = self.at('health')
        self.assertEqual(self.save(True, True, True, True, True, False), {'next_step': 'health'})
        self.assertEqual(self.profile(v)['onboarding_step'], 'health')

    def test_gi_103_nobody_else_can_read_or_write_them(self):
        self.at('notifications')
        self.save(True, True, True, True, True, True)
        self.at('notifications')
        self.assertIsNone(self.call('select public.my_notification_choices()'))
        self.assertIsNotNone(self.error('select * from public.notification_choices'))
        self.as_anon()
        for sql in ('select public.my_notification_choices()', 'select public.save_notification_choices()',
                    'select * from public.notification_choices'):
            self.assertIsNotNone(self.error(sql))


if __name__ == '__main__':
    unittest.main()
