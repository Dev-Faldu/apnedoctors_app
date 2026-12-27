"""ANON, ANSWER, DOC (deep 10), H7 (deep 08), P6, P7 (deep 13): ask a doctor anonymously
(20261227100000_anon_questions; AQ-01 … AQ-12).

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import unittest

from test_book import BookHelpers


class Anon(BookHelpers):
    def ask(self, u, text='Is it normal to get acne before exams?', topic='Skin', via='discover', share=False,
            crisis=False):
        self.as_user(u)
        return self.call('select public.anon_ask(%s, %s, %s, %s, %s)', via, topic, text, share, crisis)

    def ask_error(self, u, text='Is it normal to get acne before exams?', topic='Skin', via='discover', share=False):
        self.as_user(u)
        return self.error('select public.anon_ask(%s, %s, %s, %s, false)', via, topic, text, share)

    def waiting(self, doc_user):
        self.as_user(doc_user)
        return self.call('select public.doctor_anon_questions()')

    def answer(self, doc_user, qid, text='Stress and sleep changes around exams can make skin break out for many.'):
        self.as_user(doc_user)
        return self.call('select public.doctor_anon_answer(%s, %s)', qid, text)

    def answer_error(self, doc_user, qid, text='Stress and sleep changes around exams can make skin break out.'):
        self.as_user(doc_user)
        return self.error('select public.doctor_anon_answer(%s, %s)', qid, text)

    def teen_with_yes(self, phone='919833333333'):
        u = self.teen(phone)
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted', onboarding_step = 'data_consent' where id = %s", u)
        self.agreed(u)
        return u

    # ---- AQ-01 … AQ-06: asking ------------------------------------------------------------------
    def test_aq_01_asked_in_their_words_with_a_topic_never_who_asked(self):
        u = self.patient()
        q = self.ask(u)
        self.assertEqual((q['via'], q['topic'], q['text'], q['share'], q['answer']),
                         ('discover', 'Skin', 'Is it normal to get acne before exams?', False, None))
        doc, _ = self.doctor()
        seen = self.waiting(doc)
        self.assertEqual([w['text'] for w in seen], ['Is it normal to get acne before exams?'])
        self.assertNotIn('asker', seen[0])
        self.assertEqual(set(seen[0]), {'id', 'via', 'topic', 'text', 'teen', 'crisis', 'share', 'asked_at'})

    def test_aq_02_the_server_takes_out_what_the_phone_left(self):
        u = self.patient()
        q = self.ask(u, 'I am Priya Sharma, call me on 98765 43210 or priya@mail.com, born 12/03/2004, @priya_s. '
                        'Aadhaar 1234 5678 9012. Is acne normal?')
        self.assertEqual(q['text'], 'I am [name] [name], call me on [number] or [taken out], born [date], '
                                    '[taken out]. Aadhaar [number]. Is acne normal?')
        # what was kept for the doctor is exactly what she read back
        doc, _ = self.doctor()
        self.assertEqual(self.waiting(doc)[0]['text'], q['text'])
        # a question that's nothing once stripped is refused in words
        self.assertEqual(self.ask_error(u, '9876543210 priya@mail.com'), ('field_invalid', 'text'))

    def test_aq_03_care_consent_first_and_a_teen_needs_their_parents_yes(self):
        self.assertEqual(self.ask_error(self.adult()), ('consent_needed', None))
        # a teen can't agree to care before their parent's yes, so nothing is asked
        self.assertEqual(self.ask_error(self.teen()), ('consent_needed', None))
        # and should the parent's yes lapse, asking waits for it again
        ok = self.teen_with_yes()
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'expired' where id = %s", ok)
        self.assertEqual(self.ask_error(ok), ('parent_needed', None))
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted' where id = %s", ok)
        self.assertTrue(self.ask(ok, topic='Periods')['teen'])

    def test_aq_04_a_teen_never_asks_the_adult_topics_and_never_shares(self):
        t = self.teen_with_yes()
        self.assertEqual(self.ask_error(t, topic='Sexual health'), ('field_invalid', 'topic'))
        self.assertEqual(self.ask_error(t, topic='Pregnancy'), ('field_invalid', 'topic'))
        self.assertFalse(self.ask(t, topic='Skin', share=True)['share'])
        self.assertEqual(self.ask_error(self.patient(), topic='Astrology'), ('field_invalid', 'topic'))

    def test_aq_05_her_space_asks_only_when_it_opens_for_her_and_never_shares(self):
        her = self.patient()
        q = self.ask(her, 'My periods are 40 days apart. Is that worth a check?', topic='Periods', via='her',
                     share=True)
        self.assertEqual((q['via'], q['share']), ('her', False))
        man = self.new_user()
        self.basics(man, *self.years_ago(30), first='Rohan', gender='man')
        self.agreed(man, gender=None)
        self.assertEqual(self.ask_error(man, via='her', topic='Skin'), ('her_needs_check', None))
        # from Discover the asker's yes lets others read it, never by name
        self.assertTrue(self.ask(man, share=True)['share'])

    def test_aq_06_three_waiting_and_five_a_day_at_most(self):
        u = self.patient()
        for i in range(3):
            self.ask(u, f'Question number {"one two three".split()[i]} about skin?')
        self.assertEqual(self.ask_error(u, 'One more question about skin?'), ('too_many', None))
        doc, _ = self.doctor()
        for q in self.waiting(doc):
            self.answer(doc, q['id'])
        self.ask(u, 'A fourth question about skin today?')
        self.ask(u, 'A fifth question about skin today?')
        self.assertEqual(self.ask_error(u, 'A sixth question about skin today?'), ('too_many_today', None))

    # ---- AQ-07, AQ-08: the asker's own --------------------------------------------------------------
    def test_aq_07_the_answer_comes_back_to_the_asker_with_who_answered_and_seen_once(self):
        u = self.patient()
        q = self.ask(u)
        doc, d = self.doctor('Meera Shah')
        self.answer(doc, q['id'])
        self.as_user(u)
        a = self.call('select public.my_anon_questions()')[0]
        self.assertEqual((a['doctor']['id'], a['doctor']['name'], a['seen_at']), (str(d), 'Meera Shah', None))
        self.assertIn('exams', a['answer'])
        self.call('select public.anon_seen(%s)', q['id'])
        self.assertIsNotNone(self.call('select public.my_anon_questions()')[0]['seen_at'])
        # nobody else reads it, and an unanswered one can't be marked seen
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.call('select public.my_anon_questions()'), [])
        self.assertEqual(self.error('select public.anon_seen(%s)', q['id']), ('not_found', None))

    def test_aq_08_the_asker_deletes_theirs_at_any_time_and_it_goes_with_the_account(self):
        u = self.patient()
        q = self.ask(u, share=True)
        doc, d = self.doctor()
        self.answer(doc, q['id'])
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error('select public.anon_delete(%s)', q['id']), ('not_found', None))
        self.as_user(u)
        self.call('select public.anon_delete(%s)', q['id'])
        self.assertEqual(self.call('select public.doctor_public(%s)', d)['answers'], [])
        q2 = self.ask(u, 'Another question about skin here?')
        self.as_owner()
        self.q('delete from auth.users where id = %s', u)
        self.assertEqual(self.one('select count(*) from public.anon_questions where id = %s', q2['id']), 0)

    # ---- AQ-09, AQ-10: the doctor ----------------------------------------------------------------
    def test_aq_09_her_spaces_questions_reach_only_a_woman_doctor(self):
        her = self.patient()
        self.ask(her, 'My periods are 40 days apart. Is that worth a check?', topic='Periods', via='her')
        self.ask(her, 'Why does sunscreen sting my eyes?', topic='Eyes')
        woman, _ = self.doctor('Ritu Desai')
        man, _ = self.doctor('Arjun Iyer', woman=False)
        self.assertEqual(sorted(q['via'] for q in self.waiting(woman)), ['discover', 'her'])
        self.assertEqual([q['via'] for q in self.waiting(man)], ['discover'])
        hq = next(q for q in self.waiting(woman) if q['via'] == 'her')
        self.assertEqual(self.answer_error(man, hq['id']), ('women_only', None))
        # her own Aadhaar answer wins over her account's
        self.checked(woman, 'M', identity='w' * 40)
        self.assertEqual([q['via'] for q in self.waiting(woman)], ['discover'])
        # not a verified doctor: nothing
        self.as_user(her)
        self.assertEqual(self.error('select public.doctor_anon_questions()'), ('not_a_verified_doctor', None))

    def test_aq_10_answered_once_as_written_never_with_a_patients_details(self):
        u = self.patient()
        q = self.ask(u)
        doc, _ = self.doctor()
        doc2, _ = self.doctor('Meera Shah')
        self.assertEqual(self.answer_error(doc, q['id'], 'Too short'), ('field_invalid', 'text'))
        self.assertEqual(self.answer_error(doc, q['id'], 'Message me on 9876543210 and I will tell you more.'),
                         ('looks_like_patient', None))
        self.assertEqual(self.answer_error(doc, q['id'], 'Write to clinic@mail.com and we will look at it.'),
                         ('looks_like_patient', None))
        a = self.answer(doc, q['id'], '  Stress and sleep changes around exams can make skin break out.  ')
        self.assertEqual(a['answer'], 'Stress and sleep changes around exams can make skin break out.')
        self.assertEqual(self.answer_error(doc2, q['id']), ('already_answered', None))
        self.assertEqual(self.waiting(doc2), [])
        # a doctor never answers her own question
        self.agreed(doc2, gender=None)
        own = self.ask(doc2, 'A question the doctor asked herself?')
        self.assertEqual([w['id'] for w in self.waiting(doc2)], [])
        self.assertEqual(self.answer_error(doc2, own['id']), ('not_found', None))
        self.assertEqual([w['id'] for w in self.waiting(doc)], [own['id']])

    def test_aq_10_a_question_that_needed_help_now_is_flagged_and_not_answered_here(self):
        u = self.patient()
        q = self.ask(u, 'I do not want to live anymore', topic='Mind', crisis=True)
        doc, _ = self.doctor()
        self.assertEqual([w['crisis'] for w in self.waiting(doc)], [True])
        self.assertEqual(self.answer_error(doc, q['id']), ('needs_help_now', None))

    # ---- AQ-11, AQ-12: the doctor's page and today's five ------------------------------------------
    def test_aq_11_a_doctors_page_shows_only_the_answers_their_askers_let_others_read(self):
        doc, d = self.doctor('Meera Shah')
        shared = self.ask(self.patient(), 'Why does acne come back on the jawline?', share=True)
        private = self.ask(self.patient(), 'Is sunscreen needed indoors?')
        her = self.ask(self.patient(), 'Is a 40 day cycle normal for me?', topic='Periods', via='her', share=True)
        for q in (shared, private, her):
            self.answer(doc, q['id'])
        self.as_user(self.patient())
        page = self.call('select public.doctor_public(%s)', d)
        self.assertEqual((page['name'], page['bookable'], [a['text'] for a in page['answers']]),
                         ('Meera Shah', True, ['Why does acne come back on the jawline?']))
        self.assertNotIn('asker', page['answers'][0])
        self.assertEqual(self.error('select public.doctor_public(%s)', shared['id']), ('not_found', None))

    def test_aq_12_todays_five_newest_shared_answers_and_a_teen_never_sees_adult_topics(self):
        doc, _ = self.doctor()
        for i in range(6):
            q = self.ask(self.patient(), f'Shared question number {i} about sleep?', topic='Sleep', share=True)
            self.answer(doc, q['id'])
        adult_q = self.ask(self.patient(), 'An adult question about sexual health?', topic='Sexual health',
                           share=True)
        self.answer(doc, adult_q['id'])
        self.as_user(self.patient())
        five = self.call('select public.discover_answers()')
        self.assertEqual(len(five), 5)
        self.assertEqual(five[0]['topic'], 'Sexual health')
        t = self.teen_with_yes()
        self.as_user(t)
        self.assertNotIn('Sexual health', [a['topic'] for a in self.call('select public.discover_answers()')])

    def test_aq_the_public_reads_and_asks_nothing(self):
        self.as_anon()
        for sql, args in [('select public.anon_ask(%s, %s, %s, false, false)', ('discover', 'Skin', 'Is acne normal?')),
                          ('select public.my_anon_questions()', ()), ('select public.discover_answers()', ()),
                          ('select public.doctor_anon_questions()', ())]:
            self.assertIsNotNone(self.error(sql, *args))
        self.as_anon()
        self.assertIsNotNone(self.error('select * from public.anon_questions'))


if __name__ == '__main__':
    unittest.main()
