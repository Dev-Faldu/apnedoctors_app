"""CT, care threads (`20261228160000_care_threads`): what the person chose for a thread (its name in their words, closed,
merged into another), only for a doctor they have a visit with or someone they manage, read by nobody else, gone with
the account.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import unittest

from test_book import BookHelpers, at, soon


class CareThreads(BookHelpers):
    def threads(self, u):
        self.as_user(u)
        return {t['key']: t for t in self.call('select public.my_care_threads()')}

    def name(self, u, key, name):
        self.as_user(u)
        return self.call('select public.care_thread_name(%s, %s)', key, name)

    def err(self, u, sql, *args):
        self.as_user(u)
        return self.error(sql, *args)[0]

    def seen(self):
        doc, d = self.doctor()
        me = self.patient()
        self.book(me, d, at(soon(1), 10, 30))
        return me, d

    def test_ct_01_a_doctors_thread_takes_a_name_in_their_words_and_gives_it_back(self):
        me, d = self.seen()
        k = f'doctor:{d}'
        self.name(me, k, '  My skin  ')
        self.assertEqual(self.threads(me)[k]['name'], 'My skin', 'trimmed, kept as typed')
        self.name(me, k, None)
        self.assertIsNone(self.threads(me)[k]['name'], 'null gives the thread its own name back')
        self.assertEqual(self.err(me, 'select public.care_thread_name(%s, %s)', k, 'x' * 41), 'field_invalid')

    def test_ct_02_only_the_persons_own_doctors_and_people(self):
        me, d = self.seen()
        _, other_d = self.doctor(name='Ravi Iyer')
        self.assertEqual(self.err(me, 'select public.care_thread_name(%s, %s)', f'doctor:{other_d}', 'Hmm'), 'not_found',
                         'a doctor never seen or booked is no thread of theirs')
        other = self.patient()
        theirs = self.person(other, name='Kamla Devi')['id']
        self.assertEqual(self.err(me, 'select public.care_thread_name(%s, %s)', f'person:{theirs}', 'Hmm'), 'not_found')
        self.assertEqual(self.err(me, 'select public.care_thread_name(%s, %s)', 'her:space', 'Hmm'), 'field_invalid',
                         'her space is never a thread')
        mine = self.person(me)['id']
        self.name(me, f'person:{mine}', 'Ba’s knee')
        self.assertEqual(self.threads(me)[f'person:{mine}']['name'], 'Ba’s knee')

    def test_ct_03_closed_when_they_say_and_open_again(self):
        me, d = self.seen()
        k = f'doctor:{d}'
        self.as_user(me)
        self.call('select public.care_thread_close(%s, true)', k)
        first = self.threads(me)[k]['closed_at']
        self.assertIsNotNone(first)
        self.as_user(me)
        self.call('select public.care_thread_close(%s, true)', k)
        self.assertEqual(self.threads(me)[k]['closed_at'], first, 'closing twice keeps when it was closed')
        self.as_user(me)
        self.call('select public.care_thread_close(%s, false)', k)
        self.assertIsNone(self.threads(me)[k]['closed_at'])

    def test_ct_04_merged_never_into_itself_and_never_a_chain(self):
        me, d = self.seen()
        _, d2 = self.doctor(name='Ravi Iyer')
        self.book(me, d2, at(soon(2), 11, 0))
        ba = self.person(me)['id']
        a, b, c = f'doctor:{d}', f'doctor:{d2}', f'person:{ba}'
        sql = 'select public.care_thread_merge(%s, %s)'
        self.assertEqual(self.err(me, sql, a, a), 'field_invalid')
        self.as_user(me)
        self.call(sql, a, b)
        self.assertEqual(self.threads(me)[a]['merged_into'], b)
        self.assertEqual(self.err(me, sql, c, a), 'field_invalid', 'never into a thread that is itself merged')
        self.assertEqual(self.err(me, sql, b, c), 'field_invalid', 'a thread others are merged into stays put')
        self.as_user(me)
        self.call(sql, a, None)
        self.assertIsNone(self.threads(me)[a]['merged_into'], 'unmerged')

    def test_ct_05_nobody_else_reads_them_and_they_go_with_the_account(self):
        me, d = self.seen()
        self.name(me, f'doctor:{d}', 'My skin')
        other = self.patient()
        self.assertEqual(self.threads(other), {})
        self.as_anon()
        self.assertTrue(self.denied('select public.my_care_threads()'))
        self.assertTrue(self.denied('select public.care_thread_name(%s, %s)', f'doctor:{d}', 'x'))
        self.as_owner()
        self.q('delete from auth.users where id = %s', me)
        self.assertEqual(self.one('select count(*) from public.care_threads where user_id = %s', me), 0)


def load_tests(loader, tests, pattern):
    return unittest.TestSuite(loader.loadTestsFromName(f'{__name__}.CareThreads.{n}')
                              for n in CareThreads.__dict__ if n.startswith('test_'))


if __name__ == '__main__':
    unittest.main()
