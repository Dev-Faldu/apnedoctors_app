"""S8, paediatrics' growth and vaccines (deep 12; GR-01 … GR-08): the tool's own fields, its schedule setting, and a
note from a tool to that person's conversation.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest

from test_getting_in import today
import test_pro_tools


def js(d):
    return json.dumps(d)


class Growth(test_pro_tools.ProTools):
    # ProTools' helpers only; its own tests run in test_pro_tools
    test_tl_01_her_specialty_starts_its_own_tools_and_nothing_else = None
    test_tl_02_her_own_switch_off_and_another_specialtys_tool_added = None
    test_tl_03_set_up_while_a_person_checks_is_kept_and_only_doctors_have_tools = None
    test_tl_04_no_tool_keeps_anything_it_does_not_name = None
    test_tl_05_only_her_own_patients_and_only_tools_that_are_on = None
    test_tl_06_a_booked_visit_alone_is_not_someone_seen = None
    test_tl_07_reviews_past_upcoming_and_closed_on_their_own = None
    test_tl_08_a_reminder_goes_to_their_conversation_once_in_three_days = None
    test_tl_08b_her_own_next_free_tokens_to_offer = None
    test_tl_09_a_review_closed_or_never_set_gets_no_reminder = None
    test_tl_10_only_a_verified_doctor_reads_reviews = None

    def paediatrician(self):
        doc, d = self.doctor()
        self.speciality(doc, 'Paediatrics')
        return doc, d

    def myra(self, d, status='done', day=None, token=1):
        """Myra, managed by her mother's account, seen by the doctor."""
        mother = self.patient()
        myra = self.managed(mother)
        self.visit(d, mother, day or today() - datetime.timedelta(days=2), token, status, name='Myra Joshi',
                   person=myra)
        return mother, myra

    def add(self, key, kind, data, at='now()'):
        return self.call(f"select public.pro_tool_add(%s, 'S8', %s, %s, {at})", key, kind, js(data))

    def refused(self, key, kind, data):
        return self.error("select public.pro_tool_add(%s, 'S8', %s, %s, now())", key, kind, js(data))[0]

    def test_gr_01_a_paediatrician_keeps_the_date_of_birth_measurements_and_doses(self):
        doc, d = self.paediatrician()
        self.myra(d)
        key = self.key_of(doc, 'Myra Joshi')
        self.as_user(doc)
        born = (today() - datetime.timedelta(days=548)).isoformat()
        self.add(key, 'child', {'born_on': born, 'chart': 'girls'})
        self.add(key, 'measure', {'weight_kg': 9.8, 'length_cm': 79.0, 'how': 'lying', 'head_cm': 45.2})
        self.add(key, 'measure', {'weight_kg': 9.2}, "now() - interval '90 days'")
        self.add(key, 'vaccine', {'name': 'MR, dose 1', 'from': 'card'}, "now() - interval '200 days'")
        self.add(key, 'vaccine', {'name': 'DPT, booster 1', 'from': 'here'})
        got = self.call("select public.pro_tool_entries(%s, 'S8')", key)
        self.assertEqual(sorted(e['kind'] for e in got), ['child', 'measure', 'measure', 'vaccine', 'vaccine'])
        child = next(e for e in got if e['kind'] == 'child')
        self.assertEqual(child['data'], {'born_on': born, 'chart': 'girls'})
        m = next(e for e in got if e['kind'] == 'measure' and 'head_cm' in e['data'])
        self.assertEqual(m['data'], {'weight_kg': 9.8, 'length_cm': 79.0, 'how': 'lying', 'head_cm': 45.2},
                         'kept as she typed it')

    def test_gr_02_nothing_kept_that_s8_does_not_name(self):
        doc, d = self.paediatrician()
        self.myra(d)
        key = self.key_of(doc, 'Myra Joshi')
        self.as_user(doc)
        born = (today() - datetime.timedelta(days=400)).isoformat()
        bad = [
            ('child', {'born_on': born}),
            ('child', {'born_on': born, 'chart': 'girl'}),
            ('child', {'born_on': born, 'chart': 'girls', 'sex': 'F'}),
            ('child', {'born_on': (today() + datetime.timedelta(days=1)).isoformat(), 'chart': 'boys'}),
            ('child', {'born_on': (today() - datetime.timedelta(days=365 * 20)).isoformat(), 'chart': 'boys'}),
            ('child', {'born_on': '2025-02-30', 'chart': 'boys'}),
            ('child', {'born_on': 20250101, 'chart': 'boys'}),
            ('measure', {}),
            ('measure', {'how': 'lying'}),
            ('measure', {'length_cm': 70.0}),
            ('measure', {'length_cm': 70.0, 'how': 'sitting'}),
            ('measure', {'weight_kg': '9.8'}),
            ('measure', {'weight_kg': 0.2}),
            ('measure', {'weight_kg': 151}),
            ('measure', {'length_cm': 29, 'how': 'lying'}),
            ('measure', {'head_cm': 71}),
            ('measure', {'weight_kg': 9.8, 'note': 'thin'}),
            ('vaccine', {'name': 'MR'}),
            ('vaccine', {'name': 'M', 'from': 'card'}),
            ('vaccine', {'name': 'x' * 81, 'from': 'card'}),
            ('vaccine', {'name': 'MR', 'from': 'shop'}),
            ('note', {'text': 'hello'}),
        ]
        for kind, data in bad:
            self.assertEqual(self.refused(key, kind, data), 'field_invalid', (kind, data))
        self.assertEqual(self.call("select public.pro_tool_entries(%s, 'S8')", key), [])
        self.assertEqual(self.error("select public.pro_tool_add(%s, 'S7', 'measure', %s, now())", key,
                                    js({'weight_kg': 9.8}))[0], 'tool_off', 'S7 is off for a paediatrician')
        self.call("select public.pro_tool_set('S7', true)")
        self.assertEqual(self.error("select public.pro_tool_add(%s, 'S7', 'measure', %s, now())", key,
                                    js({'weight_kg': 9.8}))[0], 'field_invalid', 'S8’s fields are S8’s alone')

    def test_gr_03_another_specialty_adds_it_first(self):
        doc, d = self.doctor()
        self.speciality(doc, 'General medicine')
        self.myra(d)
        key = self.key_of(doc, 'Myra Joshi')
        self.as_user(doc)
        self.assertEqual(self.error("select public.pro_tool_add(%s, 'S8', 'measure', %s, now())", key,
                                    js({'weight_kg': 9.8}))[0], 'tool_off')
        self.call("select public.pro_tool_set('S8', true)")
        self.add(key, 'measure', {'weight_kg': 9.8})
        self.assertEqual(len(self.call("select public.pro_tool_entries(%s, 'S8')", key)), 1)

    def test_gr_04_her_schedule_is_the_national_one_or_iaps(self):
        doc, _ = self.paediatrician()
        self.as_user(doc)
        self.call("""select public.pro_tool_prefs_set('S8', '{"schedule": "iap2023"}')""")
        _, t = self.tools(doc)
        self.assertEqual(t['S8']['prefs'], {'schedule': 'iap2023'})
        self.as_user(doc)
        self.call("""select public.pro_tool_prefs_set('S8', '{"schedule": "uip"}')""")
        for bad in ('{"schedule": "cdc"}', '{"schedule": "uip", "x": 1}', '{}', '[]'):
            self.assertEqual(self.error('select public.pro_tool_prefs_set(%s, %s)', 'S8', bad)[0], 'field_invalid',
                             bad)
        self.assertEqual(self.error("""select public.pro_tool_prefs_set('S7', '{"schedule": "uip"}')""")[0],
                         'field_invalid')

    def test_gr_05_a_note_goes_to_their_conversation_through_whoever_manages_them(self):
        doc, d = self.paediatrician()
        mother, myra = self.myra(d)
        key = self.key_of(doc, 'Myra Joshi')
        self.as_user(doc)
        self.assertIsNone(self.call("select public.pro_tool_last_note(%s, 'S8')", key))
        self.assertEqual(self.error("select public.pro_tool_note(%s, 'S8', '  ')", key)[0], 'field_invalid')
        when = self.call("select public.pro_tool_note(%s, 'S8', "
                         "'Namaste, please bring Myra’s vaccination card to the next visit.')", key)
        self.assertEqual(self.call("select public.pro_tool_last_note(%s, 'S8')", key), when)
        self.assertEqual(self.error("select public.pro_tool_note(%s, 'S8', 'Again')", key)[0], 'too_soon')
        self.as_user(mother)
        thread = self.call('select public.msg_thread(%s, %s)', d, myra)
        self.assertEqual([(m['from_doctor'], m['text']) for m in thread['messages']],
                         [(True, 'Namaste, please bring Myra’s vaccination card to the next visit.')],
                         'in Myra’s conversation, through her mother')
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.patient_threads where owner_id = %s and person_id '
                                  'is null', mother), 0, 'not in her mother’s own')

    def test_gr_06_a_note_only_for_someone_seen_from_a_tool_that_writes_and_is_on(self):
        doc, d = self.paediatrician()
        mother = self.patient()
        aarav = self.managed(mother)
        self.visit(d, mother, today() + datetime.timedelta(days=3), 1, 'booked', name='Aarav Joshi', person=aarav)
        key = self.key_of(doc, 'Aarav Joshi')
        self.as_user(doc)
        self.assertEqual(self.error("select public.pro_tool_note(%s, 'S8', 'Hi')", key)[0], 'not_seen',
                         'booked only')
        self.visit(d, mother, today() - datetime.timedelta(days=1), 2, 'done', name='Aarav Joshi', person=aarav)
        self.as_user(doc)
        self.assertEqual(self.error("select public.pro_tool_note(%s, 'S7', 'Hi')", key)[0], 'field_invalid',
                         'S7 writes through its own reminder')
        self.call("select public.pro_tool_set('S8', false)")
        self.assertEqual(self.error("select public.pro_tool_note(%s, 'S8', 'Hi')", key)[0], 'tool_off')
        self.call("select public.pro_tool_set('S8', true)")
        self.as_owner()
        self.q('delete from public.people_i_manage where id = %s', aarav)
        self.as_user(doc)
        self.assertEqual(self.error("select public.pro_tool_note(%s, 'S8', 'Hi')", key)[0], 'not_your_patient',
                         'no longer managed: no conversation to go to')

    def test_gr_07_only_her_own_patients_and_never_the_public(self):
        doc, d = self.paediatrician()
        other, _ = self.doctor('Bela Iyer', practice=(400, 'Iyer Clinic', '7 Lake Road', 'Ahmedabad', '380015', None,
                                                       ['Hindi'], 15))
        self.speciality(other, 'Paediatrics')
        self.myra(d)
        key = self.key_of(doc, 'Myra Joshi')
        self.as_user(other)
        self.assertEqual(self.error("select public.pro_tool_note(%s, 'S8', 'Hi')", key)[0], 'not_your_patient')
        self.assertEqual(self.error("select public.pro_tool_last_note(%s, 'S8')", key)[0], 'not_your_patient')
        self.as_anon()
        for sql in ("select public.pro_tool_note('x', 'S8', 'Hi')", "select public.pro_tool_last_note('x', 'S8')"):
            self.assertIsNotNone(self.denied(sql), sql)
        self.as_owner()
        self.assertEqual(self.one("select count(*) from information_schema.role_table_grants where table_name = "
                                  "'pro_tool_notes' and grantee in ('anon', 'authenticated')"), 0)

    def test_gr_08_everything_goes_with_their_account(self):
        doc, d = self.paediatrician()
        mother, _ = self.myra(d)
        key = self.key_of(doc, 'Myra Joshi')
        self.as_user(doc)
        self.add(key, 'measure', {'weight_kg': 9.8})
        self.call("select public.pro_tool_note(%s, 'S8', 'Please bring the card.')", key)
        self.as_owner()
        self.q('delete from auth.users where id = %s', mother)
        self.assertEqual(self.one('select count(*) from public.pro_tool_entries'), 0)
        self.assertEqual(self.one('select count(*) from public.pro_tool_notes'), 0)


if __name__ == '__main__':
    unittest.main()
