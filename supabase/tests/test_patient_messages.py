"""MSG messages with your doctor (plan/deep/04-visit-day-and-care.md MSG; 20261225180000_patient_messages): only with a
doctor who has seen that person and takes messages, as typed, ten a day at most, the doctor knowing them only by their
visit name, every reply typed by the doctor.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import unittest

from test_book import IYER, BookHelpers


class PatientMessages(BookHelpers):

    token = 2

    def seen_visit(self, p, d, person=None, name='Kamla Sharma'):
        """A visit with this doctor, marked seen (the doctor has seen them), each on its own token."""
        self.token += 1
        v = self.today_visit(p, d, self.token, status='in_room', minutes_ago=30)
        self.as_owner()
        self.q("update public.visits set status = 'done', seen_at = clock_timestamp(), person_id = %s, "
               "for_self = %s, visitor_name = %s where id = %s", person, person is None, name, v)
        return v

    def takes(self, du, on=True, hours=48):
        self.as_user(du)
        return self.call('select public.doctor_set_messages(%s, %s)', on, hours)

    def send(self, p, d, text, person=None):
        self.as_user(p)
        return self.call('select public.msg_send(%s, %s, %s)', d, text, person)

    def send_error(self, p, d, text, person=None):
        self.as_user(p)
        return self.error('select public.msg_send(%s, %s, %s)', d, text, person)[0]

    def test_pm_01_only_a_doctor_who_has_seen_them_and_takes_messages(self):
        du, d = self.doctor()
        p = self.patient()
        self.as_user(p)
        self.assertEqual(self.call('select public.msg_doctors(null)'), [])
        self.assertEqual(self.send_error(p, d, 'Hello doctor'), 'not_your_doctor')
        # a token booked but not seen opens nothing either
        self.today_visit(p, d, 5, status='booked')
        self.assertEqual(self.send_error(p, d, 'Hello doctor'), 'not_your_doctor')
        self.seen_visit(p, d)
        self.as_user(p)
        docs = self.call('select public.msg_doctors(null)')
        self.assertEqual([(x['name'], x['takes'], x['reply_hours']) for x in docs], [('Asha Rao', False, 48)])
        self.assertEqual(self.send_error(p, d, 'Hello doctor'), 'not_taking')
        self.assertEqual(self.takes(du, True, 24), {'takes': True, 'reply_hours': 24})
        self.assertIsNotNone(self.send(p, d, '  The rash is spreading to my arm.  '))
        self.as_user(p)
        t = self.call('select public.msg_thread(%s, null)', d)
        self.assertEqual((t['doctor']['takes'], t['doctor']['reply_hours']), (True, 24))
        self.assertEqual([(m['text'], m['from_doctor']) for m in t['messages']],
                         [('The rash is spreading to my arm.', False)])

    def test_pm_02_as_typed_one_to_a_thousand_letters_ten_a_day(self):
        du, d = self.doctor()
        p = self.patient()
        self.seen_visit(p, d)
        self.takes(du)
        self.assertEqual(self.send_error(p, d, '   '), 'field_invalid')
        self.assertEqual(self.send_error(p, d, 'x' * 1001), 'field_invalid')
        for n in range(10):
            self.send(p, d, f'Message {n}')
        self.assertEqual(self.send_error(p, d, 'One more'), 'too_many')
        # the doctor can still answer
        self.as_user(du)
        t = self.call('select public.doctor_threads()')['threads'][0]
        self.assertIsNotNone(self.call('select public.doctor_reply(%s, %s)', t['id'], 'Come in tomorrow.'))

    def test_pm_03_the_doctor_sees_them_by_their_visit_name_waiting_longest_first(self):
        du, d = self.doctor()
        a = self.patient()
        b = self.patient()
        self.seen_visit(a, d)
        self.seen_visit(b, d)
        self.takes(du)
        self.send(a, d, 'First question')
        self.send(b, d, 'Second question')
        self.as_user(du)
        r = self.call('select public.doctor_threads()')
        self.assertEqual((r['takes'], r['reply_hours']), (True, 48))
        names = [(x['name'], x['unread'], x['waiting_since'] is not None) for x in r['threads']]
        self.assertEqual(names, [('Kamla Sharma', 1, True), ('Kamla Sharma', 1, True)])
        self.assertNotIn('phone', str(r))
        first = r['threads'][0]
        self.assertEqual(first['last']['text'], 'First question')
        # opening reads it; replying answers it, so it no longer waits
        t = self.call('select public.doctor_thread(%s)', first['id'])
        self.assertEqual([m['text'] for m in t['messages']], ['First question'])
        self.call('select public.doctor_reply(%s, %s)', first['id'], 'Keep it dry; see me if it spreads.')
        r = self.call('select public.doctor_threads()')
        self.assertEqual([x['last']['text'] for x in r['threads']],
                         ['Second question', 'Keep it dry; see me if it spreads.'])
        self.assertEqual(r['threads'][1]['unread'], 0)
        self.assertIsNone(r['threads'][1]['waiting_since'])
        # the patient sees the reply, unread until the conversation opens
        self.as_user(a)
        self.assertEqual(self.call('select public.msg_doctors(null)')[0]['unread'], 1)
        self.call('select public.msg_thread(%s, null)', d)
        self.assertEqual(self.call('select public.msg_doctors(null)')[0]['unread'], 0)

    def test_pm_08_opening_a_conversation_reads_the_patients_messages_once(self):
        du, d = self.doctor()
        p = self.patient()
        self.seen_visit(p, d)
        self.takes(du)
        self.send(p, d, 'The rash is spreading')
        self.send(p, d, 'And it itches at night')
        self.as_user(du)
        thread = self.call('select public.doctor_threads()')['threads'][0]
        self.assertEqual(thread['unread'], 2)
        t = self.call('select public.doctor_thread(%s)', thread['id'])
        self.assertEqual(t['name'], 'Kamla Sharma')
        self.assertTrue(all(m['seen_at'] for m in t['messages']))
        first = [m['seen_at'] for m in t['messages']]
        self.assertEqual(self.call('select public.doctor_threads()')['threads'][0]['unread'], 0)
        # opening again changes nothing; her own reply stays unread until the patient opens it
        self.call('select public.doctor_reply(%s, %s)', thread['id'], 'Keep it dry.')
        again = self.call('select public.doctor_thread(%s)', thread['id'])['messages']
        self.assertEqual([m['seen_at'] for m in again if not m['from_doctor']], first)
        self.assertIsNone([m for m in again if m['from_doctor']][0]['seen_at'])
        # the patient sees that the doctor read theirs
        self.as_user(p)
        mine = self.call('select public.msg_thread(%s, null)', d)['messages']
        self.assertTrue(all(m['seen_at'] for m in mine if not m['from_doctor']))

    def test_pm_09_every_reply_is_typed_by_the_doctor_as_written(self):
        du, d = self.doctor()
        p = self.patient()
        self.seen_visit(p, d)
        self.takes(du)
        self.send(p, d, 'Can I stop the cream?')
        self.as_user(du)
        thread = self.call('select public.doctor_threads()')['threads'][0]['id']
        for text in ('', '   ', 'x' * 1001):
            self.assertEqual(self.error('select public.doctor_reply(%s, %s)', thread, text)[0], 'field_invalid')
        self.call('select public.doctor_reply(%s, %s)', thread, '  Not yet. Use it for five more days.  ')
        # she can still answer what was waiting after she stops taking messages
        self.takes(du, False)
        self.as_user(du)
        self.call('select public.doctor_reply(%s, %s)', thread, 'x' * 1000)
        self.as_user(p)
        replies = [m['text'] for m in self.call('select public.msg_thread(%s, null)', d)['messages'] if m['from_doctor']]
        self.assertEqual(replies, ['Not yet. Use it for five more days.', 'x' * 1000])

    def test_pm_04_only_their_own_doctor_reads_or_replies(self):
        du, d = self.doctor()
        ou, other = self.doctor(name='Kavya Iyer', practice=IYER)
        p = self.patient()
        self.seen_visit(p, d)
        self.takes(du)
        self.send(p, d, 'For Dr Rao only')
        self.as_user(du)
        thread = self.call('select public.doctor_threads()')['threads'][0]['id']
        self.as_user(ou)
        self.assertEqual(self.call('select public.doctor_threads()')['threads'], [])
        self.assertEqual(self.error('select public.doctor_thread(%s)', thread)[0], 'not_found')
        self.assertEqual(self.error('select public.doctor_reply(%s, %s)', thread, 'Hi')[0], 'not_found')
        # a patient is no doctor
        self.as_user(p)
        self.assertEqual(self.error('select public.doctor_threads()')[0], 'not_a_verified_doctor')
        self.assertIsNotNone(other)

    def test_pm_05_someone_i_manage_has_their_own_conversation(self):
        du, d = self.doctor()
        p = self.patient()
        ba = self.person(p)
        self.seen_visit(p, d, person=ba['id'], name='Savitaben Shah')
        self.takes(du)
        self.assertEqual(self.send_error(p, d, 'For me'), 'not_your_doctor')
        self.send(p, d, 'Her knee still hurts at night', person=ba['id'])
        self.as_user(p)
        self.assertEqual(self.call('select public.msg_doctors(null)'), [])
        self.assertEqual(len(self.call('select public.msg_doctors(%s)', ba['id'])), 1)
        self.as_user(du)
        self.assertEqual(self.call('select public.doctor_threads()')['threads'][0]['name'], 'Savitaben Shah')
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error('select public.msg_doctors(%s)', ba['id'])[0], 'not_found')

    def test_pm_06_the_doctor_sets_it_only_with_a_practice_and_a_known_reply_time(self):
        du, d = self.doctor()
        self.as_user(du)
        self.assertEqual(self.error('select public.doctor_set_messages(true, 12)')[0], 'field_invalid')
        nu, _ = self.doctor(name='No Practice', practice=None, hours=None)
        self.as_user(nu)
        self.assertEqual(self.error('select public.doctor_set_messages(true, 48)')[0], 'no_practice')
        # turning it off stops new messages; what's there stays
        p = self.patient()
        self.seen_visit(p, d)
        self.takes(du)
        self.send(p, d, 'Before it was off')
        self.takes(du, False)
        self.assertEqual(self.send_error(p, d, 'After'), 'not_taking')
        self.as_user(p)
        self.assertEqual(len(self.call('select public.msg_thread(%s, null)', d)['messages']), 1)

    def test_pm_07_care_consent_first_nothing_for_the_public_and_it_goes_with_the_account(self):
        du, d = self.doctor()
        u = self.adult()
        self.as_user(u)
        self.assertEqual(self.error('select public.msg_doctors(null)')[0], 'consent_needed')
        self.assertEqual(self.error('select public.msg_send(%s, %s, null)', d, 'Hi')[0], 'consent_needed')
        self.as_anon()
        for sql, args in (('select public.msg_doctors(null)', ()),
                          ('select public.msg_thread(%s, null)', (d,)),
                          ('select public.msg_send(%s, %s, null)', (d, 'Hi')),
                          ('select public.doctor_threads()', ()),
                          ('select public.doctor_set_messages(true, 48)', ()),
                          ('select public.doctor_thread(gen_random_uuid())', ()),
                          ('select public.doctor_reply(gen_random_uuid(), %s)', ('Hi',))):
            self.assertIsNotNone(self.error(sql, *args), sql)
        p = self.patient()
        self.seen_visit(p, d)
        self.takes(du)
        self.send(p, d, 'Will this go with me?')
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.assertEqual(self.one('select count(*) from public.patient_threads where owner_id = %s', p), 0)
        self.assertEqual(self.one('select count(*) from public.patient_messages'), 0)


if __name__ == '__main__':
    unittest.main()
