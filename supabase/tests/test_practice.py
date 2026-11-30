"""PR9 · a verified doctor's practice and hours (docs/product/specs/book.md, PR-41–PR-50).

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import json
import unittest

from test_getting_in import GettingIn

PRACTICE = (500, 'Rao Clinic', '12 Station Road, Navrangpura', 'Ahmedabad', '380009',
            'General physician. I listen first.', ['Hindi', 'English', 'Gujarati'], 15)


class Practice(GettingIn):
    def doctor(self):
        u = self.adult()
        self.as_owner()
        self.q("insert into public.doctors (user_id, full_name, council, registration_number, verified_at) "
               "values (%s, 'Asha Rao', 'Gujarat Medical Council', %s, now())", u, f'G-{str(u)[:6]}')
        return u

    def save(self, u, *args):
        self.as_user(u)
        return self.call('select public.save_my_practice(%s, %s, %s, %s, %s, %s, %s, %s)', *(args or PRACTICE))

    def hours(self, u, hours):
        self.as_user(u)
        return self.error('select public.save_my_hours(%s)', json.dumps(hours))

    def test_pr_41_only_a_verified_doctor_with_an_active_account(self):
        patient = self.adult()
        self.as_user(patient)
        for sql in ('select public.my_practice()', "select public.save_my_hours('[]')"):
            self.as_user(patient)
            self.assertEqual(self.error(sql)[0], 'not_a_verified_doctor', sql)
        self.as_user(patient)
        self.assertEqual(self.error('select public.save_my_practice(%s, %s, %s, %s, %s, %s, %s, %s)', *PRACTICE)[0],
                         'not_a_verified_doctor')
        u = self.doctor()
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", u)
        self.as_user(u)
        self.assertEqual(self.error('select public.my_practice()')[0], 'not_a_verified_doctor')
        # nobody reads or writes the tables directly
        self.as_user(u)
        self.assertIsNotNone(self.denied('select * from public.doctor_practices'))
        self.as_user(u)
        self.assertIsNotNone(self.denied('select * from public.doctor_hours'))

    def test_pr_42_each_field_is_checked_and_named(self):
        u = self.doctor()
        cases = [
            ((10001,) + PRACTICE[1:], 'fee_rupees'),
            ((500, 'R') + PRACTICE[2:], 'clinic_name'),
            (PRACTICE[:2] + ('12',) + PRACTICE[3:], 'address'),
            (PRACTICE[:3] + ('A',) + PRACTICE[4:], 'city'),
            (PRACTICE[:4] + ('080009',) + PRACTICE[5:], 'pincode'),
            (PRACTICE[:4] + ('38000',) + PRACTICE[5:], 'pincode'),
            (PRACTICE[:5] + ('x' * 301,) + PRACTICE[6:], 'about'),
            (PRACTICE[:6] + (['Klingon'],) + PRACTICE[7:], 'languages'),
            (PRACTICE[:7] + (12,), 'visit_minutes'),
        ]
        for args, field in cases:
            self.as_user(u)
            self.assertEqual(self.error('select public.save_my_practice(%s, %s, %s, %s, %s, %s, %s, %s)', *args),
                             ('field_invalid', field), field)

    def test_pr_43_at_least_one_language(self):
        u = self.doctor()
        self.as_user(u)
        self.assertEqual(self.error('select public.save_my_practice(%s, %s, %s, %s, %s, %s, %s, %s)',
                                    *PRACTICE[:6], [], 15)[0], 'languages_needed')

    def test_pr_44_saved_and_read_back_as_left(self):
        u = self.doctor()
        self.as_user(u)
        self.assertEqual(self.call('select public.my_practice()'), {'practice': None, 'hours': []})
        self.save(u)
        self.assertIsNone(self.hours(u, [{'weekday': 1, 'starts': '09:00', 'ends': '13:00'},
                                         {'weekday': 1, 'starts': '17:00', 'ends': '20:30'},
                                         {'weekday': 6, 'starts': '10:00', 'ends': '12:00'}]))
        self.as_user(u)
        got = self.call('select public.my_practice()')
        self.assertEqual(got['practice'], {
            'fee_rupees': 500, 'clinic_name': 'Rao Clinic', 'address': '12 Station Road, Navrangpura',
            'city': 'Ahmedabad', 'pincode': '380009', 'about': 'General physician. I listen first.',
            'languages': ['English', 'Gujarati', 'Hindi'], 'visit_minutes': 15})
        self.assertEqual(got['hours'], [{'weekday': 1, 'starts': '09:00', 'ends': '13:00'},
                                        {'weekday': 1, 'starts': '17:00', 'ends': '20:30'},
                                        {'weekday': 6, 'starts': '10:00', 'ends': '12:00'}])
        # saving again replaces, never duplicates
        self.save(u, 0, *PRACTICE[1:5], '  ', ['English'], 20)
        self.as_user(u)
        p = self.call('select public.my_practice()')['practice']
        self.assertEqual((p['fee_rupees'], p['about'], p['visit_minutes']), (0, None, 20))

    def test_pr_45_times_on_the_quarter_hour_end_after_start_one_visit_long(self):
        u = self.doctor()
        self.save(u)  # 15-minute visits
        for bad in ({'weekday': 2, 'starts': '09:10', 'ends': '10:00'},
                    {'weekday': 2, 'starts': '10:00', 'ends': '09:00'},
                    {'weekday': 2, 'starts': '10:00', 'ends': '10:00'},
                    {'weekday': 8, 'starts': '09:00', 'ends': '10:00'},
                    {'weekday': 2, 'starts': '9am', 'ends': '10:00'},
                    {'weekday': 2, 'starts': '24:00', 'ends': '10:00'}):
            self.assertEqual(self.hours(u, [bad])[0], 'hours_invalid', bad)
        self.assertEqual(self.hours(u, [{'weekday': 3, 'starts': '09:00', 'ends': '09:15'}]), None)

    def test_pr_46_two_times_a_day_at_most_never_overlapping(self):
        u = self.doctor()
        self.save(u)
        self.assertEqual(self.hours(u, [{'weekday': 4, 'starts': '09:00', 'ends': '12:00'},
                                        {'weekday': 4, 'starts': '11:30', 'ends': '13:00'}]),
                         ('hours_invalid', '4'))
        self.assertEqual(self.hours(u, [{'weekday': 4, 'starts': '09:00', 'ends': '10:00'},
                                        {'weekday': 4, 'starts': '09:00', 'ends': '10:00'}]),
                         ('hours_invalid', '4'))
        self.assertEqual(self.hours(u, [{'weekday': 5, 'starts': '07:00', 'ends': '08:00'},
                                        {'weekday': 5, 'starts': '09:00', 'ends': '10:00'},
                                        {'weekday': 5, 'starts': '11:00', 'ends': '12:00'}]),
                         ('hours_invalid', '5'))
        # back to back is fine
        self.assertIsNone(self.hours(u, [{'weekday': 4, 'starts': '09:00', 'ends': '12:00'},
                                         {'weekday': 4, 'starts': '12:00', 'ends': '13:00'}]))

    def test_pr_47_every_day_off_is_allowed(self):
        u = self.doctor()
        self.save(u)
        self.assertIsNone(self.hours(u, [{'weekday': 1, 'starts': '09:00', 'ends': '10:00'}]))
        self.assertIsNone(self.hours(u, []))
        self.as_user(u)
        self.assertEqual(self.call('select public.my_practice()')['hours'], [])

    def test_pr_50_a_time_shorter_than_one_visit_is_refused(self):
        u = self.doctor()
        self.save(u, *PRACTICE[:7], 30)
        self.assertEqual(self.hours(u, [{'weekday': 1, 'starts': '09:00', 'ends': '09:15'}])[0], 'hours_invalid')

    def test_the_practice_goes_with_the_directory_entry(self):
        u = self.doctor()
        self.save(u)
        self.assertIsNone(self.hours(u, [{'weekday': 1, 'starts': '09:00', 'ends': '10:00'}]))
        self.as_owner()
        self.q('delete from public.doctors where user_id = %s', u)
        self.assertEqual(self.q('select (select count(*) from public.doctor_practices), '
                                '(select count(*) from public.doctor_hours)')[0], (0, 0))


if __name__ == '__main__':
    unittest.main()
