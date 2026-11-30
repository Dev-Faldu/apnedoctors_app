"""In the room and after, and the doctor's pad (docs/product/specs/consult.md: SH, RM, PL, PD, CI, FB).

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest

from test_book import BookHelpers, at, soon

PARA = {'name': 'Paracetamol 650 mg tablet', 'amount': 1, 'unit': 'tablet', 'schedule': 'needed',
        'when_needed': 'temperature above 100°F', 'max_per_day': 3, 'gap_hours': 6, 'food': 'after', 'days': 3,
        'purpose': 'for fever'}
ORS = {'name': 'ORS sachet', 'amount': 1, 'unit': 'sachet', 'schedule': 'fixed', 'morning': True, 'afternoon': True,
       'night': True, 'food': 'any', 'days': 3}


class Consult(BookHelpers):
    def card(self, u, allergies=('penicillin',), conditions=('asthma',)):
        self.as_owner()
        self.q("insert into public.emergency_cards (person_id, allergies, conditions) values (%s, %s, %s) "
               "on conflict (person_id) do update set allergies = excluded.allergies, conditions = excluded.conditions",
               u, list(allergies), list(conditions))

    def in_room(self, doc_user, d, patient, token=3):
        v = self.today_visit(patient, d, token, status='booked', minutes_ago=5)
        self.as_user(doc_user)
        self.call("select public.advance_visit(%s, 'called')", v)
        self.as_user(doc_user)
        self.call("select public.advance_visit(%s, 'in_room')", v)
        return v

    def pad(self, doc_user, v):
        self.as_user(doc_user)
        return self.call('select public.pad_open(%s)', v)

    def add(self, doc_user, rx, item, item_id=None):
        self.as_user(doc_user)
        return self.call('select public.pad_save_item(%s, %s, %s)', rx, json.dumps(item), item_id)

    def add_error(self, doc_user, rx, item):
        self.as_user(doc_user)
        return self.error('select public.pad_save_item(%s, %s)', rx, json.dumps(item))

    def sign(self, doc_user, rx):
        self.as_user(doc_user)
        return self.call('select public.pad_sign(%s)', rx)

    # ---- SH · sharing for today ----------------------------------------------------------------
    def test_sh_01_share_my_card_with_todays_doctor_only(self):
        doc, d = self.doctor()
        me = self.patient()
        self.card(me)
        v = self.today_visit(me, d, 3)
        self.as_user(me)
        got = self.call('select public.share_for_visit(%s, true)', v)
        self.assertEqual((got['shared'], got['allergies']), (True, ['penicillin']))
        self.as_user(doc)
        brief = self.call('select public.visit_brief(%s)', v)
        self.assertEqual(brief['card'], {'allergies': ['penicillin'], 'conditions': ['asthma']})
        # another doctor never sees it
        other, _ = self.doctor('Bela Iyer', practice=(400, 'Iyer Clinic', '7 Lake Road', 'Ahmedabad', '380015', None,
                                                      ['Hindi'], 15))
        self.as_user(other)
        self.assertEqual(self.error('select public.visit_brief(%s)', v)[0], 'visit_not_open')
        # and the patient's own visit says it was shared
        self.as_user(me)
        self.assertTrue(self.call('select public.visit_live(%s)', v)['shared'])

    def test_sh_02_not_this_time_or_nothing_to_share(self):
        _, d = self.doctor()
        me = self.patient()
        v = self.today_visit(me, d, 3)
        self.as_user(me)
        self.assertEqual(self.call('select public.share_for_visit(%s, true)', v),
                         {'shared': False, 'why': 'nothing_to_share'})
        self.as_user(me)
        self.assertEqual(self.call('select public.share_for_visit(%s, false)', v), {'shared': False})
        self.as_user(me)
        got = self.call('select public.visit_live(%s)', v)
        self.assertEqual((got['shared'], got['share_declined'], got['status']), (False, True, 'booked'))

    def test_sh_03_only_my_own_visit_on_its_day(self):
        _, d = self.doctor()
        me = self.patient()
        self.card(me)
        later = self.book(me, d, at(soon(2), 9))
        self.as_user(me)
        self.assertEqual(self.error('select public.share_for_visit(%s, true)', later['id'])[0], 'not_today')
        v = self.today_visit(me, d, 3)
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error('select public.share_for_visit(%s, true)', v)[0], 'visit_not_open')
        # Ba's visit: my card isn't hers
        ba = self.person(me)
        self.as_owner()
        self.q('update public.visits set person_id = %s, for_self = false where id = %s', ba['id'], v)
        self.as_user(me)
        self.assertEqual(self.call('select public.share_for_visit(%s, true)', v)['shared'], False)

    # ---- RM · in the room ----------------------------------------------------------------------
    def test_rm_01_the_consult_start_is_kept(self):
        doc, d = self.doctor()
        me = self.patient()
        v = self.in_room(doc, d, me)
        self.as_user(me)
        got = self.call('select public.visit_live(%s)', v)
        self.assertIsNotNone(got['in_room_at'])
        self.assertIsNone(got['plan'])

    # ---- PD · the pad --------------------------------------------------------------------------
    def test_pd_01_only_the_visits_own_doctor_once_called(self):
        doc, d = self.doctor()
        me = self.patient()
        waiting = self.today_visit(me, d, 3)
        self.as_user(doc)
        self.assertEqual(self.error('select public.pad_open(%s)', waiting)[0], 'visit_not_open')
        v = self.in_room(doc, d, self.patient(), token=4)
        rx = self.pad(doc, v)
        self.assertEqual((rx['items'], rx['signed_at'], rx['patient']['token']), ([], None, 4))
        self.assertEqual(self.pad(doc, v)['id'], rx['id'])  # opened again, the same one
        other, _ = self.doctor('Bela Iyer', practice=(400, 'Iyer Clinic', '7 Lake Road', 'Ahmedabad', '380015', None,
                                                      ['Hindi'], 15))
        self.as_user(other)
        self.assertEqual(self.error('select public.pad_open(%s)', v)[0], 'visit_not_open')
        self.as_user(me)
        self.assertEqual(self.error('select public.pad_open(%s)', v)[0], 'not_a_verified_doctor')
        self.as_user(me)
        self.assertIsNotNone(self.denied('select * from public.prescriptions'))

    def test_pd_02_every_field_of_a_line_is_checked(self):
        doc, d = self.doctor()
        rx = self.pad(doc, self.in_room(doc, d, self.patient()))['id']
        cases = [
            ({**PARA, 'name': 'P'}, 'name'),
            ({**PARA, 'amount': 0}, 'amount'),
            ({**PARA, 'amount': 'two'}, 'amount'),
            ({**PARA, 'unit': 'spoon'}, 'unit'),
            ({**PARA, 'schedule': 'sometimes'}, 'schedule'),
            ({**ORS, 'morning': False, 'afternoon': False, 'night': False}, 'times'),
            ({**PARA, 'when_needed': ''}, 'when_needed'),
            ({**PARA, 'max_per_day': 20}, 'max_per_day'),
            ({**PARA, 'gap_hours': 30}, 'gap_hours'),
            ({**PARA, 'food': 'with tea'}, 'food'),
            ({**PARA, 'days': 120}, 'days'),
            ({**PARA, 'purpose': 'x'}, 'purpose'),
        ]
        for item, field in cases:
            self.assertEqual(self.add_error(doc, rx, item), ('field_invalid', field), field)
        got = self.add(doc, rx, PARA)
        line = got['items'][0]
        self.assertEqual((line['name'], line['schedule'], line['morning'], line['max_per_day'], line['checked']),
                         ('Paracetamol 650 mg tablet', 'needed', False, 3, True))
        got = self.add(doc, rx, {**ORS, 'days': None})
        self.assertIsNone(got['items'][1]['days'])  # until the doctor says stop
        # change a line, then remove it
        got = self.add(doc, rx, {**PARA, 'amount': 0.5}, got['items'][0]['id'])
        self.assertEqual(float(got['items'][0]['amount']), 0.5)
        self.as_user(doc)
        got = self.call('select public.pad_remove_item(%s)', got['items'][1]['id'])
        self.assertEqual(len(got['items']), 1)

    def test_pl_01_the_patient_sees_the_plan_arrive_and_nobody_else_does(self):
        doc, d = self.doctor()
        me = self.patient()
        v = self.in_room(doc, d, me)
        rx = self.pad(doc, v)['id']
        self.add(doc, rx, PARA)
        self.as_user(me)
        plan = self.call('select public.visit_plan(%s)', v)
        self.assertEqual(([i['name'] for i in plan['items']], plan['signed_at']), (['Paracetamol 650 mg tablet'], None))
        self.as_user(me)
        self.assertEqual(self.call('select public.visit_live(%s)', v)['plan'], 'writing')
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error('select public.visit_plan(%s)', v)[0], 'not_found')

    def test_pd_03_repeat_last_and_templates_copy_the_doctors_own_lines_unchecked(self):
        doc, d = self.doctor()
        me = self.patient()
        first = self.pad(doc, self.in_room(doc, d, me, token=1))['id']
        self.add(doc, first, PARA)
        self.add(doc, first, ORS)
        self.as_user(doc)
        self.call("select public.pad_save_rest(%s, %s, %s, 2, %s, 'Rest well.')", first, ['Rest', 'Plenty of fluids'],
                  ['CBC'], ['Bleeding gums'])
        self.sign(doc, first)
        self.as_user(doc)
        self.call("select public.save_template(%s, 'Fever, 3 days')", first)
        self.as_owner()
        self.q("update public.visits set status = 'done' where id = (select visit_id from public.prescriptions where id = %s)",
               first)
        second = self.pad(doc, self.in_room(doc, d, me, token=5))['id']
        self.as_user(doc)
        got = self.call('select public.pad_repeat_last(%s)', second)
        self.assertEqual([(i['name'], i['checked']) for i in got['items']],
                         [('Paracetamol 650 mg tablet', False), ('ORS sachet', False)])
        self.as_user(doc)
        self.assertEqual(self.error('select public.pad_sign(%s)', second)[0], 'lines_unchecked')
        for i in got['items']:
            self.as_user(doc)
            self.call('select public.pad_check_item(%s)', i['id'])
        self.assertIsNotNone(self.sign(doc, second)['signed_at'])
        # a template on a fresh pad
        third = self.pad(doc, self.in_room(doc, d, self.patient(), token=6))['id']
        self.as_user(doc)
        tpl = self.call('select public.my_templates()')[0]
        self.assertEqual((tpl['name'], tpl['medicines'], tpl['tests']), ('Fever, 3 days', 2, 1))
        self.as_user(doc)
        got = self.call('select public.use_template(%s, %s)', third, tpl['id'])
        self.assertEqual((len(got['items']), got['tests'], got['review_days'], got['items'][0]['checked']),
                         (2, ['CBC'], 2, False))
        # nothing to repeat for a new patient
        self.as_user(doc)
        self.assertEqual(self.error('select public.pad_repeat_last(%s)', third)[0], 'nothing_to_repeat')

    def test_pd_04_an_allergy_kept_is_noted(self):
        doc, d = self.doctor()
        me = self.patient()
        self.card(me)
        v = self.in_room(doc, d, me)
        self.as_user(me)
        self.call('select public.share_for_visit(%s, true)', v)
        rx = self.pad(doc, v)
        self.assertEqual(rx['patient']['card']['allergies'], ['penicillin'])
        self.as_user(doc)
        got = self.call("select public.pad_keep_allergy(%s, 'Penicillin V 250 mg tablet')", rx['id'])
        self.assertEqual(got['allergy_kept'], ['Penicillin V 250 mg tablet'])

    def test_pd_05_sign_needs_something_and_locks_it(self):
        doc, d = self.doctor()
        me = self.patient()
        v = self.in_room(doc, d, me)
        rx = self.pad(doc, v)['id']
        self.as_user(doc)
        self.assertEqual(self.error('select public.pad_sign(%s)', rx)[0], 'nothing_to_sign')
        self.as_user(doc)
        self.call("select public.pad_save_rest(%s, %s, '{}', null, '{}', null)", rx, ['Rest'])
        signed = self.sign(doc, rx)
        self.assertIsNotNone(signed['signed_at'])
        self.assertEqual(self.add_error(doc, rx, PARA)[0], 'already_signed')
        self.as_user(doc)
        self.assertEqual(self.error('select public.pad_sign(%s)', rx)[0], 'already_signed')
        self.as_user(doc)
        self.assertEqual(self.error("select public.pad_save_rest(%s, '{}', '{}', null, '{}', null)", rx)[0],
                         'already_signed')

    def test_pd_02_lists_are_tidied_and_limited(self):
        doc, d = self.doctor()
        rx = self.pad(doc, self.in_room(doc, d, self.patient()))['id']
        self.as_user(doc)
        got = self.call("select public.pad_save_rest(%s, %s, %s, 7, %s, '  See me with the report.  ')", rx,
                        ['  Rest ', 'Rest', ''], ['CBC'], ['Feeling faint'])
        self.assertEqual((got['advice'], got['review_days'], got['note']), (['Rest'], 7, 'See me with the report.'))
        self.as_user(doc)
        self.assertEqual(self.error("select public.pad_save_rest(%s, %s, '{}', null, '{}', null)", rx,
                                    ['x' * 200])[0:2], ('field_invalid', 'advice'))
        self.as_user(doc)
        self.assertEqual(self.error("select public.pad_save_rest(%s, '{}', '{}', 120, '{}', null)", rx),
                         ('field_invalid', 'review_days'))

    # ---- PL · the plan -------------------------------------------------------------------------
    def test_pl_02_pl_03_the_signed_plan_and_its_first_open(self):
        doc, d = self.doctor()
        me = self.patient()
        v = self.in_room(doc, d, me)
        rx = self.pad(doc, v)['id']
        self.add(doc, rx, PARA)
        self.as_user(doc)
        self.call("select public.pad_save_rest(%s, %s, %s, 2, %s, 'Rest and fluids.')", rx, ['Rest'], ['CBC'],
                  ['Bleeding gums'])
        self.sign(doc, rx)
        self.as_user(doc)
        self.call("select public.advance_visit(%s, 'done')", v)
        self.as_user(doc)
        self.assertFalse(self.call('select public.my_prescriptions()')[0]['opened'])
        self.as_user(me)
        plan = self.call('select public.visit_plan(%s)', v)
        self.assertEqual((plan['doctor']['council'], plan['tests'], plan['review_days'], plan['come_back_if'],
                          plan['note'], plan['place']['name']),
                         ('Gujarat Medical Council', ['CBC'], 2, ['Bleeding gums'], 'Rest and fluids.', 'Rao Clinic'))
        self.assertIsNotNone(plan['signed_at'])
        self.as_user(doc)
        history = self.call('select public.my_prescriptions()')
        self.assertEqual((history[0]['opened'], history[0]['medicines'], history[0]['visitor_name']),
                         (True, 1, 'Kamla Sharma'))
        self.as_user(me)
        self.assertEqual(self.call('select public.visit_live(%s)', v)['plan'], 'signed')
        # running medicines show as a plan on Today
        self.as_user(me)
        plans = self.call('select public.my_plans()')
        self.assertEqual([i['name'] for i in plans[0]['items']], ['Paracetamol 650 mg tablet'])

    def test_pl_01_an_unsigned_draft_after_the_visit_is_not_a_plan(self):
        doc, d = self.doctor()
        me = self.patient()
        v = self.in_room(doc, d, me)
        rx = self.pad(doc, v)['id']
        self.add(doc, rx, PARA)
        self.as_user(doc)
        self.call("select public.advance_visit(%s, 'done')", v)
        self.as_user(me)
        self.assertIsNone(self.call('select public.visit_plan(%s)', v))

    def test_pd_words_are_the_doctors_own(self):
        doc, d = self.doctor()
        rx = self.pad(doc, self.in_room(doc, d, self.patient()))['id']
        self.add(doc, rx, PARA)
        self.as_user(doc)
        self.call("select public.pad_save_rest(%s, %s, %s, null, %s, null)", rx, ['Rest'], ['CBC'], ['Feeling faint'])
        self.sign(doc, rx)
        self.as_user(doc)
        self.assertEqual(self.call('select public.my_words()'),
                         {'medicines': ['Paracetamol 650 mg tablet'], 'tests': ['CBC'], 'advice': ['Rest'],
                          'come_back_if': ['Feeling faint']})
        other, _ = self.doctor('Bela Iyer', practice=(400, 'Iyer Clinic', '7 Lake Road', 'Ahmedabad', '380015', None,
                                                      ['Hindi'], 15))
        self.as_user(other)
        self.assertEqual(self.call('select public.my_words()')['medicines'], [])

    # ---- CI · the next morning -----------------------------------------------------------------
    def test_ci_01_ci_02_the_check_in_the_day_after_and_worse_for_the_doctor(self):
        doc, d = self.doctor()
        me = self.patient()
        v = self.in_room(doc, d, me)
        rx = self.pad(doc, v)['id']
        self.add(doc, rx, PARA)
        self.sign(doc, rx)
        self.as_user(me)
        self.assertEqual(self.call('select public.my_checkins()'), [])  # due tomorrow
        self.as_owner()
        self.q("update public.visit_checkins set due_on = (now() at time zone 'Asia/Kolkata')::date where visit_id = %s",
               v)
        self.as_user(me)
        due = self.call('select public.my_checkins()')
        self.assertEqual((due[0]['visit_id'], due[0]['doctor']), (str(v), 'Asha Rao'))
        self.as_user(me)
        self.assertEqual(self.error("select public.answer_checkin(%s, 'meh')", v), ('field_invalid', 'answer'))
        self.as_user(me)
        self.assertEqual(self.call("select public.answer_checkin(%s, 'worse')", v)['answer'], 'worse')
        self.as_user(me)
        self.assertEqual(self.error("select public.answer_checkin(%s, 'better')", v)[0], 'already_answered')
        self.as_user(me)
        self.assertEqual(self.call('select public.my_checkins()'), [])
        self.as_user(doc)
        answers = self.call('select public.my_checkin_answers()')
        self.assertEqual((answers[0]['visitor_name'], answers[0]['answer']), ('Kamla Sharma', 'worse'))
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error("select public.answer_checkin(%s, 'better')", v)[0], 'not_found')

    # ---- FB · did you feel heard ---------------------------------------------------------------
    def test_fb_01_heard_once_after_a_seen_visit_private(self):
        doc, d = self.doctor()
        me = self.patient()
        v = self.in_room(doc, d, me)
        self.as_user(me)
        self.assertEqual(self.error("select public.visit_heard(%s, 'yes')", v)[0], 'not_found')
        self.as_user(doc)
        self.call("select public.advance_visit(%s, 'done')", v)
        self.as_user(me)
        self.assertIsNone(self.error("select public.visit_heard(%s, 'somewhat')", v))
        self.as_user(me)
        self.assertEqual(self.error("select public.visit_heard(%s, 'yes')", v)[0], 'already_answered')
        self.as_user(me)
        self.assertIsNotNone(self.denied('select * from public.visit_feedback'))


if __name__ == '__main__':
    unittest.main()
