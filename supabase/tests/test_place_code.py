"""V4 type the hospital code and G18 the place it opens (plan/deep/01-getting-in.md V4, G18;
20261225160000_place_code): the code read the way it was meant, one character off offered with the place, nothing
guessed past that, and a minute between tries after five misses in a row.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import unittest

from test_book import BookHelpers, IYER


class PlaceCode(BookHelpers):

    def lookup(self, u, code):
        self.as_user(u)
        return self.call('select public.place_lookup(%s)', code)

    def other(self, code):
        """Another place with a code we choose, its doctor bookable."""
        u, d = self.doctor(name='Kavya Iyer', practice=IYER)
        self.as_owner()
        self.q('update public.places set desk_code = %s where id = %s', code, self.place_of(d))
        return d

    def test_pc_01_any_case_spaces_dashes_dots_and_digits_read_as_letters(self):
        _, d = self.doctor()
        self.as_owner()
        self.q("update public.places set desk_code = 'RAOI7K' where id = %s", self.place_of(d))
        p = self.patient()
        for typed in ('RAOI7K', 'raoi7k', 'Rao-I 7k', 'r.a.o.i.7.k', 'RA0I7K', 'RAO17K', 'ra01-7k'):
            r = self.lookup(p, typed)
            self.assertEqual(r['kind'], 'found', typed)
            self.assertEqual(r['place']['name'], 'Rao Clinic')

    def test_pc_05_the_place_as_patients_see_it_with_its_bookable_doctors(self):
        _, d = self.doctor()
        code = self.code_of(d)
        p = self.patient()
        r = self.lookup(p, code)
        self.assertEqual(set(r['place']), {'id', 'name', 'address', 'city', 'doctors'})
        self.assertEqual(str(self.place_of(d)), r['place']['id'])
        self.assertEqual((r['place']['city'], r['place']['doctors']), ('Ahmedabad', 1))
        # a doctor with no hours can't be booked, so isn't counted
        _, d2 = self.doctor(name='No Hours', practice=IYER, hours=None)
        self.assertEqual(self.lookup(p, self.code_of(d2))['place']['doctors'], 0)

    def test_pc_02_one_character_off_one_place_is_offered_never_taken(self):
        _, d = self.doctor()
        self.as_owner()
        self.q("update public.places set desk_code = 'RAOC7K' where id = %s", self.place_of(d))
        p = self.patient()
        r = self.lookup(p, 'RAOC7X')
        self.assertEqual((r['kind'], r['code'], r['at']), ('near', 'RAOC7K', 5))
        self.assertEqual(r['place']['name'], 'Rao Clinic')
        self.assertEqual(self.lookup(p, 'RBOC7K')['at'], 1)

    def test_pc_03_two_off_or_two_equally_close_guesses_nothing(self):
        _, d = self.doctor()
        self.as_owner()
        self.q("update public.places set desk_code = 'RAOC7K' where id = %s", self.place_of(d))
        p = self.patient()
        self.assertEqual(self.lookup(p, 'RAOC9X'), {'kind': 'none'})
        self.other('RAOC7M')
        self.assertEqual(self.lookup(p, 'RAOC7X'), {'kind': 'none'})
        # too short or the wrong letters never match
        self.assertEqual(self.lookup(p, 'RAO'), {'kind': 'none'})

    def test_pc_04_five_misses_in_a_row_then_a_minute_between_tries(self):
        _, d = self.doctor()
        code = self.code_of(d)
        p = self.patient()
        for n in range(4):
            self.assertEqual(self.lookup(p, f'ZZZZ{n + 2}{n + 2}')['kind'], 'none')
        # a match ends the run: four misses and a hit, then four more misses still look up
        self.assertEqual(self.lookup(p, code)['kind'], 'found')
        for n in range(5):
            self.assertEqual(self.lookup(p, f'ZZZZ{n + 2}{n + 2}')['kind'], 'none')
        r = self.lookup(p, code)
        self.assertEqual(r['kind'], 'wait')
        self.assertTrue(1 <= r['seconds'] <= 60)
        # a minute after the last miss, one more try
        self.as_owner()
        self.q("update private.code_misses set at = at - interval '61 seconds' where user_id = %s", p)
        self.assertEqual(self.lookup(p, code)['kind'], 'found')
        self.as_owner()
        self.assertEqual(self.one('select count(*) from private.code_misses where user_id = %s', p), 0)
        # someone else's misses are their own
        q = self.patient()
        for n in range(5):
            self.lookup(p, f'ZZZZ{n + 2}{n + 2}')
        self.assertEqual(self.lookup(q, code)['kind'], 'found')
        self.assertEqual(self.lookup(p, code)['kind'], 'wait')

    def test_pc_06_only_signed_in_and_misses_go_with_the_account(self):
        _, d = self.doctor()
        code = self.code_of(d)
        self.as_anon()
        self.assertIsNotNone(self.error('select public.place_lookup(%s)', code))
        p = self.patient()
        self.lookup(p, 'ZZZZ22')
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.assertEqual(self.one('select count(*) from private.code_misses'), 0)


if __name__ == '__main__':
    unittest.main()
