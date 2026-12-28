"""S3 and the specialty tools (deep 11, deep 12; TL-01 … TL-10): which tools each specialty starts with, her choices,
what a tool keeps about her own patients, and S7's reviews she set.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest

from test_getting_in import today
import test_my_patients


class ProTools(test_my_patients.Patients):
    # Patients' helpers only; its own tests run in test_my_patients
    test_pt_01_one_row_per_person_with_seen_last_today_and_next = None
    test_pt_02_a_worse_from_the_last_fourteen_days = None
    test_pt_03_a_review_she_set_comes_due_until_something_is_booked = None
    test_pt_04_only_her_own_patients_nothing_more_than_they_brought = None
    test_pt_05_only_a_verified_doctor_and_never_the_public = None

    def tools(self, u):
        self.as_user(u)
        got = self.call('select public.my_pro_tools()')
        return got, {t['tool']: t for t in got['tools']}

    def speciality(self, u, s):
        self.as_owner()
        self.q('update public.doctors set speciality = %s where user_id = %s', s, u)

    def key_of(self, doc, name):
        self.as_user(doc)
        return next(p['key'] for p in self.call('select public.my_patients()') if p['name'] == name)

    def test_tl_01_her_specialty_starts_its_own_tools_and_nothing_else(self):
        doc, _ = self.doctor()
        self.speciality(doc, 'Paediatrics')
        got, t = self.tools(doc)
        self.assertEqual((got['speciality'], got['approved']), ('Paediatrics', True))
        self.assertEqual(len(t), 39, 'every tool S4 … S42 is listed once')
        self.assertEqual([k for k, v in t.items() if v['on']], ['S8'])
        self.assertTrue(t['S8']['own'])
        self.assertFalse(t['S7']['own'])
        self.speciality(doc, '  general PHYSICIAN ')
        _, t = self.tools(doc)
        self.assertTrue(t['S7']['on'], 'the register’s other ways of writing a specialty count, in any case')

    def test_tl_02_her_own_switch_off_and_another_specialtys_tool_added(self):
        doc, _ = self.doctor()
        self.speciality(doc, 'General medicine')
        self.as_user(doc)
        self.call("select public.pro_tool_set('S7', false)")
        self.call("select public.pro_tool_set('S11', true)")
        _, t = self.tools(doc)
        self.assertEqual((t['S7']['own'], t['S7']['on']), (True, False))
        self.assertEqual((t['S11']['own'], t['S11']['on']), (False, True))
        self.as_user(doc)
        self.call("select public.pro_tool_set('S7', true)")
        _, t = self.tools(doc)
        self.assertTrue(t['S7']['on'])
        got, _ = self.tools(doc)
        self.assertEqual(got['speciality'], 'General medicine', 'adding a tool never changes her specialty')
        self.as_user(doc)
        for bad in ("'S3'", "'S43'", "'Today'", 'null'):
            self.assertEqual(self.error(f'select public.pro_tool_set({bad}, true)')[0], 'field_invalid')
        self.assertEqual(self.error("select public.pro_tool_set('S7', null)")[0], 'field_invalid')

    def test_tl_03_set_up_while_a_person_checks_is_kept_and_only_doctors_have_tools(self):
        u = self.new_user()
        self.basics(u, *self.years_ago(35), first='Neha', gender='woman')
        self.as_owner()
        self.q("insert into public.pro_applications (user_id, kind, details) values (%s, 'doctor', %s)", u,
               json.dumps({'speciality': 'Paediatrics'}))
        got, t = self.tools(u)
        self.assertEqual((got['speciality'], got['approved']), ('Paediatrics', False))
        self.as_user(u)
        self.call("select public.pro_tool_set('S8', false)")
        _, t = self.tools(u)
        self.assertFalse(t['S8']['on'], 'kept while she waits')
        self.as_user(u)
        self.assertEqual(self.error("select public.pro_tool_entries('x', 'S8')")[0], 'not_a_verified_doctor')
        me = self.patient()
        self.as_user(me)
        self.assertEqual(self.error('select public.my_pro_tools()')[0], 'not_a_doctor')
        self.assertEqual(self.error("select public.pro_tool_set('S7', true)")[0], 'not_a_doctor')

    def test_tl_04_no_tool_keeps_anything_it_does_not_name(self):
        doc, d = self.doctor()
        kamla = self.patient()
        self.visit(d, kamla, today() - datetime.timedelta(days=3), 1, 'done')
        key = self.key_of(doc, 'Kamla Sharma')
        self.as_user(doc)
        self.assertEqual(self.call("select public.pro_tool_entries(%s, 'S7')", key), [])
        self.assertEqual(self.error("select public.pro_tool_add(%s, 'S7', 'note', '{\"text\": \"x\"}', now())",
                                    key)[0], 'field_invalid')
        self.assertEqual(self.error("select public.pro_tool_prefs_set('S7', '{\"x\": 1}')")[0], 'field_invalid')

    def test_tl_05_only_her_own_patients_and_only_tools_that_are_on(self):
        doc, d = self.doctor()
        other, d2 = self.doctor('Bela Iyer', practice=(400, 'Iyer Clinic', '7 Lake Road', 'Ahmedabad', '380015', None,
                                                        ['Hindi'], 15))
        kamla = self.patient()
        self.visit(d, kamla, today() - datetime.timedelta(days=3), 1, 'done')
        key = self.key_of(doc, 'Kamla Sharma')
        self.as_user(other)
        self.assertEqual(self.error("select public.pro_tool_entries(%s, 'S7')", key)[0], 'not_your_patient')
        self.as_user(doc)
        self.call("select public.pro_tool_set('S7', false)")
        self.assertEqual(self.error("select public.pro_tool_add(%s, 'S7', 'note', '{}', now())", key)[0], 'tool_off')
        self.as_anon()
        for sql in ('select public.my_pro_tools()', "select public.pro_tool_set('S7', true)",
                    "select public.pro_tool_entries('x', 'S7')", 'select public.doctor_reviews()',
                    "select public.pro_tool_add('x', 'S7', 'note', '{}', now())",
                    "select public.doctor_review_remind('x', 'Hello')"):
            self.assertIsNotNone(self.denied(sql), sql)

    def test_tl_06_a_booked_visit_alone_is_not_someone_seen(self):
        doc, d = self.doctor()
        ravi = self.patient()
        self.visit(d, ravi, today() + datetime.timedelta(days=2), 1, 'booked', name='Ravi Patel')
        key = self.key_of(doc, 'Ravi Patel')
        self.as_owner()
        # a kind a later tool names, for this test only
        self.q("create or replace function private.pro_tool_entry_ok(p_tool text, p_kind text, p_data jsonb) "
               "returns boolean language sql immutable set search_path = '' as $f$ "
               "select p_tool = 'S7' and p_kind = 'test' and p_data ? 'n' $f$")
        self.as_user(doc)
        self.assertEqual(self.error("select public.pro_tool_add(%s, 'S7', 'test', '{\"n\": 1}', now())", key)[0],
                         'not_seen')
        self.visit(d, ravi, today(), 2, 'checked_in', name='Ravi Patel')
        self.as_user(doc)
        e = self.call("select public.pro_tool_add(%s, 'S7', 'test', '{\"n\": 1}', now())", key)
        self.assertEqual(self.error("select public.pro_tool_add(%s, 'S7', 'test', '{\"n\": 1}', "
                                    "now() + interval '1 day')", key)[0], 'field_invalid', 'never in the future')
        self.assertEqual(self.error("select public.pro_tool_strike(%s, 'no')", e)[0], 'field_invalid')
        self.call("select public.pro_tool_strike(%s, 'Wrong patient')", e)
        self.assertEqual(self.error("select public.pro_tool_strike(%s, 'Again please')", e)[0], 'not_found')
        got = self.call("select public.pro_tool_entries(%s, 'S7')", key)
        self.assertEqual((len(got), got[0]['struck_reason']), (1, 'Wrong patient'), 'struck, and still there')
        self.as_owner()
        self.q('delete from auth.users where id = %s', ravi)
        self.assertEqual(self.one('select count(*) from public.pro_tool_entries'), 0, 'goes with their account')

    def test_tl_07_reviews_past_upcoming_and_closed_on_their_own(self):
        doc, d = self.doctor()
        kamla, priya, ravi, zoya = self.patient(), self.patient(), self.patient(), self.patient()
        t = today()
        self.visit(d, kamla, t - datetime.timedelta(days=40), 1, 'done', review_days=30)
        self.visit(d, priya, t - datetime.timedelta(days=20), 1, 'done', name='Priya Sharma', review_days=30)
        self.visit(d, ravi, t - datetime.timedelta(days=20), 2, 'done', name='Ravi Patel', review_days=14)
        self.visit(d, ravi, t + datetime.timedelta(days=2), 1, 'booked', name='Ravi Patel')
        self.visit(d, zoya, t - datetime.timedelta(days=5), 2, 'done', name='Zoya Khan', review_days=60)
        self.as_user(doc)
        got = {r['name']: r for r in self.call('select public.doctor_reviews()')}
        self.assertEqual(set(got), {'Kamla Sharma', 'Priya Sharma', 'Ravi Patel'}, 'Zoya’s is two months away')
        self.assertEqual((got['Kamla Sharma']['state'], got['Kamla Sharma']['review_on']),
                         ('past', (t - datetime.timedelta(days=10)).isoformat()))
        self.assertEqual((got['Kamla Sharma']['review_days'], got['Kamla Sharma']['set_on']),
                         (30, (t - datetime.timedelta(days=40)).isoformat()))
        self.assertEqual(got['Priya Sharma']['state'], 'upcoming')
        self.assertEqual((got['Ravi Patel']['state'], got['Ravi Patel']['later_day']),
                         ('closed', (t + datetime.timedelta(days=2)).isoformat()))
        self.assertEqual([r['state'] for r in self.call('select public.doctor_reviews()')],
                         ['past', 'upcoming', 'closed'], 'past first')

    def test_tl_08_a_reminder_goes_to_their_conversation_once_in_three_days(self):
        doc, d = self.doctor()
        kamla, zoya = self.patient(), self.patient()
        ba = self.managed(kamla)
        t = today()
        self.visit(d, kamla, t - datetime.timedelta(days=40), 1, 'done', name='Savitaben Shah', person=ba,
                   review_days=30)
        self.visit(d, zoya, t - datetime.timedelta(days=5), 2, 'done', name='Zoya Khan', review_days=60)
        key = self.key_of(doc, 'Savitaben Shah')
        self.as_user(doc)
        self.assertEqual(self.error("select public.doctor_review_remind(%s, '  ')", key)[0], 'field_invalid')
        when = self.call("select public.doctor_review_remind(%s, 'Savitaben, your review was due. Book a time.')", key)
        self.assertIsNotNone(when)
        self.assertEqual(self.error("select public.doctor_review_remind(%s, 'Again')", key)[0], 'too_soon')
        self.assertEqual(self.error("select public.doctor_review_remind(%s, 'Zoya')",
                                    self.key_of(doc, 'Zoya Khan'))[0], 'not_due', 'two months away')
        self.as_user(doc)
        self.assertEqual(self.call('select public.doctor_reviews()')[0]['reminded_at'] is not None, True)
        self.as_user(kamla)
        thread = self.call('select public.msg_thread(%s, %s)', d, ba)
        self.assertEqual([(m['from_doctor'], m['text']) for m in thread['messages']],
                         [(True, 'Savitaben, your review was due. Book a time.')], 'in Ba’s conversation, through her')
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.patient_threads where owner_id = %s and person_id '
                                  'is null', kamla), 0, 'not in Kamla’s own')

    def test_tl_08b_her_own_next_free_tokens_to_offer(self):
        doc, d = self.doctor()
        self.as_user(doc)
        got = self.call('select public.my_free_tokens()')
        self.assertLessEqual(len(got), 9)
        self.assertTrue(all(set(t) == {'token', 'at', 'day'} for t in got))
        if got:
            kamla = self.patient()
            first = got[0]
            self.book(kamla, d, first['at'])
            self.as_user(doc)
            self.assertNotIn(first['at'], [t['at'] for t in self.call('select public.my_free_tokens()')],
                             'a taken token is never offered')

    def test_tl_09_a_review_closed_or_never_set_gets_no_reminder(self):
        doc, d = self.doctor()
        ravi, meera = self.patient(), self.patient()
        t = today()
        self.visit(d, ravi, t - datetime.timedelta(days=20), 1, 'done', name='Ravi Patel', review_days=14)
        self.visit(d, ravi, t + datetime.timedelta(days=2), 1, 'booked', name='Ravi Patel')
        self.visit(d, meera, t - datetime.timedelta(days=20), 2, 'done', name='Meera Joshi')
        self.as_user(doc)
        self.assertEqual(self.error("select public.doctor_review_remind(%s, 'Hi')", self.key_of(doc, 'Ravi Patel'))[0],
                         'not_due', 'booked since')
        self.assertEqual(self.error("select public.doctor_review_remind(%s, 'Hi')",
                                    self.key_of(doc, 'Meera Joshi'))[0], 'not_your_patient', 'no review set')

    def test_tl_10_only_a_verified_doctor_reads_reviews(self):
        me = self.patient()
        self.as_user(me)
        self.assertEqual(self.error('select public.doctor_reviews()')[0], 'not_a_verified_doctor')
        self.assertEqual(self.error("select public.doctor_review_remind('x', 'Hi')")[0], 'not_a_verified_doctor')
        self.assertEqual(self.error('select public.my_free_tokens()')[0], 'not_a_verified_doctor')


if __name__ == '__main__':
    unittest.main()
