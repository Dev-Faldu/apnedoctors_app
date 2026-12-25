"""READY getting ready for the next visit (plan/deep/04-visit-day-and-care.md READY; 20261225170000_visit_questions):
questions a patient saves for a doctor they've seen or booked, read by that doctor in the brief, asked once a visit
with that doctor is seen after them.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import unittest

from test_book import IYER, BookHelpers, at, soon


class VisitQuestions(BookHelpers):

    def mine(self, u, person=None):
        self.as_user(u)
        return self.call('select public.my_questions(%s)', person)

    def save(self, u, d, text, person=None):
        self.as_user(u)
        return self.call('select public.save_question(%s, %s, %s)', d, text, person)

    def save_error(self, u, d, text, person=None):
        self.as_user(u)
        return self.error('select public.save_question(%s, %s, %s)', d, text, person)[0]

    def brief(self, du, visit):
        self.as_user(du)
        return self.call('select public.brief_questions(%s)', visit)

    def seen(self, visit):
        self.as_owner()
        self.q("update public.visits set status = 'done', seen_at = clock_timestamp() where id = %s", visit)

    def test_vq_01_only_a_doctor_with_a_visit_for_that_person_and_their_next_visit(self):
        _, d = self.doctor()
        _, other = self.doctor(name='Kavya Iyer', practice=IYER)
        p = self.patient()
        self.assertEqual(self.mine(p), {'doctors': [], 'questions': []})
        self.assertEqual(self.save_error(p, d, 'Can I travel next week?'), 'not_your_doctor')
        v = self.book(p, d, at(soon(2), 9, 30))
        doctors = self.mine(p)['doctors']
        self.assertEqual([(x['name'], x['next'] is not None) for x in doctors], [('Asha Rao', True)])
        # another doctor stays closed; so does a cancelled visit
        self.assertEqual(self.save_error(p, other, 'Is this normal?'), 'not_your_doctor')
        w = self.book(p, other, at(soon(3), 10))
        self.as_user(p)
        self.call('select public.cancel_visit(%s)', w['id'])
        self.assertEqual(self.save_error(p, other, 'Is this normal?'), 'not_your_doctor')
        self.assertIsNotNone(self.save(p, d, 'Can I travel next week?'))
        self.assertEqual(v['status'], 'booked')

    def test_vq_02_as_typed_three_to_three_hundred_letters_the_same_words_kept_once(self):
        _, d = self.doctor()
        p = self.patient()
        self.book(p, d, at(soon(2), 9, 30))
        self.assertEqual(self.save_error(p, d, '  ok  '), 'field_invalid')
        self.assertEqual(self.save_error(p, d, 'x' * 301), 'field_invalid')
        a = self.save(p, d, '  Should I keep taking it with food?  ')
        self.assertEqual(self.save(p, d, 'should i keep taking it with food?'), a)
        q = self.mine(p)['questions']
        self.assertEqual([(x['text'], x['doctor'], x['asked_at']) for x in q],
                         [('Should I keep taking it with food?', 'Asha Rao', None)])

    def test_vq_03_ten_waiting_for_one_doctor_at_most(self):
        _, d = self.doctor()
        p = self.patient()
        self.book(p, d, at(soon(2), 9, 30))
        for n in range(10):
            self.save(p, d, f'Question number {n}')
        self.assertEqual(self.save_error(p, d, 'One more question'), 'too_many')

    def test_vq_04_someone_i_manage_has_their_own_questions_never_mixed(self):
        _, d = self.doctor()
        p = self.patient()
        ba = self.person(p)
        self.assertEqual(self.save_error(p, d, 'Her knee hurts at night', person=ba['id']), 'not_your_doctor')
        self.book(p, d, at(soon(2), 10), person=ba['id'])
        self.save(p, d, 'Her knee hurts at night', person=ba['id'])
        self.assertEqual(self.mine(p)['questions'], [])
        self.assertEqual(len(self.mine(p, ba['id'])['questions']), 1)
        # someone else's person is nobody's to ask for
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error('select public.my_questions(%s)', ba['id'])[0], 'not_found')

    def test_vq_05_deleted_only_while_waiting_and_never_someone_elses(self):
        du, d = self.doctor()
        p = self.patient()
        v = self.today_visit(p, d, 3, status='in_room')
        keep = self.save(p, d, 'What should I eat?')
        drop = self.save(p, d, 'Can I go to the gym?')
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error('select public.delete_question(%s)', drop)[0], 'not_found')
        self.as_user(p)
        self.call('select public.delete_question(%s)', drop)
        self.seen(v)
        q = self.mine(p)['questions']
        self.assertEqual(len(q), 1)
        self.assertIsNotNone(q[0]['asked_at'])
        self.as_user(p)
        self.assertEqual(self.error('select public.delete_question(%s)', keep)[0], 'already_asked')
        self.assertIsNotNone(du)

    def test_vq_06_the_doctor_reads_them_in_the_brief_only_for_that_visit_and_person(self):
        du, d = self.doctor()
        ou, other = self.doctor(name='Kavya Iyer', practice=IYER)
        p = self.patient()
        first = self.today_visit(p, d, 3, status='in_room', minutes_ago=30)
        self.save(p, d, 'Is the rash spreading?')
        self.assertEqual([x['text'] for x in self.brief(du, first)], ['Is the rash spreading?'])
        # another doctor can't open this visit's brief at all
        self.as_user(ou)
        self.assertEqual(self.error('select public.brief_questions(%s)', first)[0], 'visit_not_open')
        # seen: the question was asked at this visit, and the next visit's brief starts empty
        self.seen(first)
        self.assertEqual([x['text'] for x in self.brief(du, first)], ['Is the rash spreading?'])
        nxt = self.book(p, d, at(soon(2), 9, 30))
        self.assertEqual(self.brief(du, nxt['id']), [])
        self.save(p, d, 'Do I need the cream still?')
        self.assertEqual([x['text'] for x in self.brief(du, nxt['id'])], ['Do I need the cream still?'])
        # someone else's question for the same doctor never shows in Priya's brief
        q = self.patient()
        self.book(q, d, at(soon(2), 10))
        self.save(q, d, 'Another person asks this')
        self.assertEqual(len(self.brief(du, nxt['id'])), 1)
        self.assertIsNotNone(other)

    def test_vq_07_care_consent_first_and_nothing_for_the_public(self):
        _, d = self.doctor()
        u = self.adult()
        self.as_user(u)
        self.assertEqual(self.error('select public.my_questions(null)')[0], 'consent_needed')
        self.assertEqual(self.error('select public.save_question(%s, %s, null)', d, 'Hello doctor')[0],
                         'consent_needed')
        self.as_anon()
        for sql, args in (('select public.my_questions(null)', ()),
                          ('select public.save_question(%s, %s, null)', (d, 'Hello doctor')),
                          ('select public.delete_question(gen_random_uuid())', ()),
                          ('select public.brief_questions(gen_random_uuid())', ())):
            self.assertIsNotNone(self.error(sql, *args), sql)
        # the account goes, its questions go with it
        p = self.patient()
        self.book(p, d, at(soon(2), 9, 30))
        self.save(p, d, 'Will this go with me?')
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.assertEqual(self.one('select count(*) from public.visit_questions where owner_id = %s', p), 0)


if __name__ == '__main__':
    unittest.main()
