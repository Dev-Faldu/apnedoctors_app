"""S9, OB-GYN's pregnancy line (deep 12; PG-01 … PG-07): how the pregnancy is dated, the stops on her plan, a stop
done with what was filed, the line closed; no field for the baby's sex and no word that would tell it (PCPNDT); a note
to that person's conversation.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest

from test_getting_in import today
import test_pro_tool_growth


def js(d):
    return json.dumps(d)


def day(n):
    return (today() + datetime.timedelta(days=n)).isoformat()


class Pregnancy(test_pro_tool_growth.Growth):
    # Growth's helpers only; its own tests run in test_pro_tool_growth
    test_gr_01_a_paediatrician_keeps_the_date_of_birth_measurements_and_doses = None
    test_gr_02_nothing_kept_that_s8_does_not_name = None
    test_gr_03_another_specialty_adds_it_first = None
    test_gr_04_her_schedule_is_the_national_one_or_iaps = None
    test_gr_05_a_note_goes_to_their_conversation_through_whoever_manages_them = None
    test_gr_06_a_note_only_for_someone_seen_from_a_tool_that_writes_and_is_on = None
    test_gr_07_only_her_own_patients_and_never_the_public = None
    test_gr_08_everything_goes_with_their_account = None

    def obgyn(self):
        doc, d = self.doctor()
        self.speciality(doc, 'Obstetrics and Gynaecology')
        return doc, d

    def sneha(self, d):
        """Sneha, with her own account, seen by the doctor two days ago."""
        sneha = self.patient()
        self.visit(d, sneha, today() - datetime.timedelta(days=2), 1, 'done', name='Sneha Desai', age=28)
        return sneha

    def put(self, key, kind, data, at='now()'):
        return str(self.call(f"select public.pro_tool_add(%s, 'S9', %s, %s, {at})", key, kind, js(data)))

    def no(self, key, kind, data, tool='S9'):
        return self.error('select public.pro_tool_add(%s, %s, %s, %s, now())', key, tool, kind, js(data))[0]

    def test_pg_01_an_obgyn_keeps_the_dating_her_plan_what_was_done_and_the_line_closed(self):
        doc, d = self.obgyn()
        self.sneha(d)
        key = self.key_of(doc, 'Sneha Desai')
        self.as_user(doc)
        dating = {'dated_by': 'scan', 'dated_on': day(-129), 'due_on': day(95)}
        self.put(key, 'pregnancy', dating, "now() - interval '129 days'")
        scan = self.put(key, 'stop', {'week': 8, 'kind': 'scan', 'what': 'Dating scan'})
        glucose = self.put(key, 'stop', {'week': 24, 'until_week': 28, 'kind': 'test', 'what': 'Glucose test'})
        self.put(key, 'done', {'stop': scan, 'filed': 'Single, heartbeat seen; due date set'},
                 "now() - interval '129 days'")
        self.put(key, 'done', {'stop': glucose})
        self.put(key, 'pregnancy', {'dated_by': 'lmp', 'dated_on': day(-180), 'due_on': day(100)})
        self.put(key, 'closed', {})
        got = self.call("select public.pro_tool_entries(%s, 'S9')", key)
        self.assertEqual(sorted(e['kind'] for e in got),
                         ['closed', 'done', 'done', 'pregnancy', 'pregnancy', 'stop', 'stop'])
        self.assertIn(dating, [e['data'] for e in got], 'kept as she set it')
        self.assertIn({'week': 24, 'until_week': 28, 'kind': 'test', 'what': 'Glucose test'},
                      [e['data'] for e in got])

    def test_pg_02_nothing_kept_that_s9_does_not_name(self):
        doc, d = self.obgyn()
        self.sneha(d)
        key = self.key_of(doc, 'Sneha Desai')
        self.as_user(doc)
        stop = self.put(key, 'stop', {'week': 20, 'kind': 'scan', 'what': 'Anomaly scan'})
        bad = [
            ('pregnancy', {'dated_by': 'lmp', 'dated_on': day(-100)}),
            ('pregnancy', {'dated_by': 'ivf', 'dated_on': day(-100), 'due_on': day(180)}),
            ('pregnancy', {'dated_by': 'lmp', 'dated_on': day(1), 'due_on': day(281)}),
            ('pregnancy', {'dated_by': 'lmp', 'dated_on': day(-100), 'due_on': day(100)}),
            ('pregnancy', {'dated_by': 'lmp', 'dated_on': day(-100), 'due_on': day(240)}),
            ('pregnancy', {'dated_by': 'scan', 'dated_on': day(-10), 'due_on': day(280)}),
            ('pregnancy', {'dated_by': 'scan', 'dated_on': day(-300), 'due_on': day(-70)}),
            ('pregnancy', {'dated_by': 'scan', 'dated_on': '2026-02-30', 'due_on': day(100)}),
            ('pregnancy', {'dated_by': 'scan', 'dated_on': day(-60), 'due_on': day(150), 'sex': 'F'}),
            ('stop', {'week': 3, 'kind': 'visit', 'what': 'Visit'}),
            ('stop', {'week': 43, 'kind': 'visit', 'what': 'Visit'}),
            ('stop', {'week': 20.5, 'kind': 'visit', 'what': 'Visit'}),
            ('stop', {'week': '20', 'kind': 'visit', 'what': 'Visit'}),
            ('stop', {'week': 24, 'until_week': 24, 'kind': 'test', 'what': 'Glucose test'}),
            ('stop', {'week': 24, 'until_week': 43, 'kind': 'test', 'what': 'Glucose test'}),
            ('stop', {'week': 24, 'kind': 'call', 'what': 'Call her'}),
            ('stop', {'week': 24, 'kind': 'visit', 'what': 'V'}),
            ('stop', {'week': 24, 'kind': 'visit', 'what': 'x' * 81}),
            ('stop', {'week': 24, 'kind': 'visit'}),
            ('stop', {'week': 24, 'kind': 'visit', 'what': 'Visit', 'note': 'tired'}),
            ('done', {'stop': 'scan-1'}),
            ('done', {'stop': stop, 'filed': ' '}),
            ('done', {'stop': stop, 'filed': 'x' * 301}),
            ('done', {'stop': stop, 'result': 'normal'}),
            ('closed', {'why': 'delivered'}),
            ('note', {'text': 'hello'}),
        ]
        for kind, data in bad:
            self.assertEqual(self.no(key, kind, data), 'field_invalid', (kind, data))
        self.assertEqual(len(self.call("select public.pro_tool_entries(%s, 'S9')", key)), 1)

    def test_pg_03_no_tool_keeps_or_shows_the_babys_sex(self):
        doc, d = self.obgyn()
        self.sneha(d)
        key = self.key_of(doc, 'Sneha Desai')
        self.as_user(doc)
        stop = self.put(key, 'stop', {'week': 20, 'kind': 'scan', 'what': 'Anomaly scan'})
        for words in ('Boy', 'It is a girl', 'female baby', 'Male', 'ladka hai', 'XY', 'gender reveal', 'sex seen'):
            self.assertEqual(self.no(key, 'stop', {'week': 20, 'kind': 'scan', 'what': words}), 'field_invalid', words)
            self.assertEqual(self.no(key, 'done', {'stop': stop, 'filed': words}), 'field_invalid', words)
        self.put(key, 'done', {'stop': stop, 'filed': 'Report filed by CIMS imaging'})
        self.as_owner()
        self.assertEqual(self.one("select count(*) from public.pro_tool_entries where tool = 'S9' and "
                                  "private.tells_sex(data::text)"), 0)

    def test_pg_04_s8_and_s9_keep_their_own_fields_and_s8_works_as_before(self):
        doc, d = self.obgyn()
        self.sneha(d)
        key = self.key_of(doc, 'Sneha Desai')
        self.as_user(doc)
        self.call("select public.pro_tool_set('S8', true)")
        self.assertEqual(self.no(key, 'stop', {'week': 20, 'kind': 'scan', 'what': 'Anomaly scan'}, 'S8'),
                         'field_invalid')
        self.assertEqual(self.no(key, 'measure', {'weight_kg': 60.0}), 'field_invalid')
        self.call("select public.pro_tool_add(%s, 'S8', 'measure', %s, now())", key, js({'weight_kg': 9.8}))
        self.call("select public.pro_tool_add(%s, 'S8', 'child', %s, now())", key,
                  js({'born_on': day(-400), 'chart': 'girls'}))
        self.assertEqual(len(self.call("select public.pro_tool_entries(%s, 'S8')", key)), 2, 'S8 as before')

    def test_pg_05_another_specialty_adds_it_first_and_only_her_own_patients(self):
        doc, d = self.doctor()
        self.speciality(doc, 'General medicine')
        self.sneha(d)
        key = self.key_of(doc, 'Sneha Desai')
        self.as_user(doc)
        stop = {'week': 20, 'kind': 'scan', 'what': 'Anomaly scan'}
        self.assertEqual(self.no(key, 'stop', stop), 'tool_off')
        self.call("select public.pro_tool_set('S9', true)")
        self.put(key, 'stop', stop)
        other, _ = self.doctor('Bela Iyer', practice=(400, 'Iyer Clinic', '7 Lake Road', 'Ahmedabad', '380015', None,
                                                       ['Hindi'], 15))
        self.speciality(other, 'Obstetrics and Gynaecology')
        self.as_user(other)
        self.assertEqual(self.no(key, 'stop', stop), 'not_your_patient')
        self.assertEqual(self.error("select public.pro_tool_entries(%s, 'S9')", key)[0], 'not_your_patient')

    def test_pg_06_a_note_from_s9_goes_to_her_conversation_once_in_three_days(self):
        doc, d = self.obgyn()
        sneha = self.sneha(d)
        key = self.key_of(doc, 'Sneha Desai')
        self.as_user(doc)
        text = 'Namaste Sneha, your visit at week 24 is due. Please book a time with me in the app.'
        when = self.call("select public.pro_tool_note(%s, 'S9', %s)", key, text)
        self.assertEqual(self.call("select public.pro_tool_last_note(%s, 'S9')", key), when)
        self.assertEqual(self.error("select public.pro_tool_note(%s, 'S9', 'Again')", key)[0], 'too_soon')
        self.call("select public.pro_tool_set('S9', false)")
        self.assertEqual(self.error("select public.pro_tool_note(%s, 'S9', 'Hi')", key)[0], 'tool_off')
        self.as_user(sneha)
        thread = self.call('select public.msg_thread(%s, %s)', d, None)
        self.assertEqual([(m['from_doctor'], m['text']) for m in thread['messages']], [(True, text)],
                         'in her own conversation with the doctor')

    def test_pg_07_everything_goes_with_her_account(self):
        doc, d = self.obgyn()
        sneha = self.sneha(d)
        key = self.key_of(doc, 'Sneha Desai')
        self.as_user(doc)
        self.put(key, 'stop', {'week': 20, 'kind': 'scan', 'what': 'Anomaly scan'})
        self.call("select public.pro_tool_note(%s, 'S9', 'Please book the anomaly scan.')", key)
        self.as_owner()
        self.q('delete from auth.users where id = %s', sneha)
        self.assertEqual(self.one('select count(*) from public.pro_tool_entries'), 0)
        self.assertEqual(self.one('select count(*) from public.pro_tool_notes'), 0)


if __name__ == '__main__':
    unittest.main()
