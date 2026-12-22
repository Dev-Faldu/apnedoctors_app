"""Pro, the doctors' app, in depth (founder, 2026-12-22): a clinician's profession and degrees, the degree as its own
document, the selfie erased once a person decides, the real review time, how she practises, her patients by need, a
patient's page as shared (every look kept), the watchlist, asking someone to come back sooner, the morning brief.

Migration 20261209090000_pro_in_depth. Runs every migration on Supabase's own Postgres image as the real roles (see
test_database.py). Case IDs: PRO-01–PRO-14 (docs/product/specs/pro.md).
"""
import datetime
import json
import unittest

from test_book import BookHelpers
from test_getting_in import DOCTOR, GettingIn, Pro, today
from test_partner_review import PartnerReview

CLINICIAN = {**DOCTOR, 'profession': 'doctor', 'qualifications': 'MBBS, MD (Medicine)'}


def ago(n):
    return today() - datetime.timedelta(days=n)


class ProSignUp(GettingIn):
    # the partner sign-up and review helpers, without running their tests again
    upload = Pro.upload
    draft = Pro.draft
    with_documents = Pro.with_documents
    reviewer = PartnerReview.reviewer
    sent = PartnerReview.sent

    def test_pro_01_profession_and_degrees_are_kept_and_checked(self):
        u = self.adult()
        app = self.draft(u, details=CLINICIAN)
        self.as_owner()
        self.assertEqual(self.one('select details from public.pro_applications where id = %s', app)['qualifications'],
                         'MBBS, MD (Medicine)')
        self.as_user(u)
        self.assertEqual(self.error("select public.save_pro_application('doctor', '{\"profession\": \"vet\"}')"),
                         ('field_invalid', 'profession'))
        self.as_user(u)
        self.assertEqual(self.error("select public.save_pro_application('doctor', '{\"qualifications\": \"M\"}')"),
                         ('field_invalid', 'qualifications'))
        for p in ('dentist', 'ayurveda', 'homoeopathy', 'physiotherapist', 'psychologist', 'optometrist'):
            self.as_user(u)
            self.call('select public.save_pro_application(%s, %s)', 'doctor', json.dumps({'profession': p}))

    def test_pro_02_a_clinician_sends_their_degree_too_a_pharmacy_never(self):
        u = self.adult()
        app = self.draft(u, details=CLINICIAN)
        for kind in ('certificate', 'government_id', 'selfie'):
            path = self.upload(u, f'{u}/{kind}.pdf')
            self.as_user(u)
            self.q('select public.attach_pro_document(%s, %s, %s)', app, kind, path)
        self.as_user(u)
        self.assertEqual(self.error('select public.submit_pro_application(%s)', app), ('document_missing', 'degree'))
        path = self.upload(u, f'{u}/degree.pdf')
        self.as_user(u)
        self.q("select public.attach_pro_document(%s, 'degree', %s)", app, path)
        self.as_user(u)
        self.assertEqual(self.call('select public.submit_pro_application(%s)', app)['status'], 'submitted')

        shop = self.adult()
        papp = self.draft(shop, kind='pharmacy', details={
            'store_name': 'Shah Medical', 'drug_licence_20': 'GJ-20-1', 'drug_licence_21': 'GJ-21-1',
            'gstin': '24ABCDE1234F1Z5', 'pharmacist_registration': 'PH-9'})
        path = self.upload(shop, f'{shop}/degree.pdf')
        self.as_user(shop)
        self.assertEqual(self.error("select public.attach_pro_document(%s, 'degree', %s)", papp, path)[0],
                         'document_kind_unknown')
        self.with_documents(shop, papp)
        self.as_user(shop)
        self.assertEqual(self.call('select public.submit_pro_application(%s)', papp)['status'], 'submitted')

    def test_pro_03_approval_puts_profession_and_degrees_on_her_verified_entry(self):
        u, app = self.sent(details=CLINICIAN)
        r = self.reviewer()
        self.as_user(r)
        self.call("select public.decide_application(%s, 'approved')", app)
        self.as_user(u)
        me = self.call('select public.my_doctor()')
        self.assertEqual((me['profession'], me['qualifications'], me['registration_year'], me['setup']),
                         ('doctor', 'MBBS, MD (Medicine)', '2012', None))
        self.assertIsNotNone(me['id'])
        # an application from before profession was asked: a doctor, with no degrees named
        u2, app2 = self.sent(details={**DOCTOR, 'registration_number': 'G-99999'})
        self.as_user(r)
        self.call("select public.decide_application(%s, 'approved')", app2)
        self.as_user(u2)
        self.assertEqual(self.call('select public.my_doctor()')['profession'], 'doctor')

    def test_pro_03_the_degree_can_be_asked_for_again(self):
        u, app = self.sent(details=CLINICIAN)
        r = self.reviewer()
        self.as_user(r)
        self.call("select public.decide_application(%s, 'needs_changes', 'Your degree is cut off.', %s)", app,
                  ['degree'])
        self.as_user(u)
        path = self.upload(u, f'{u}/degree-2.pdf')
        self.as_user(u)
        self.q("select public.attach_pro_document(%s, 'degree', %s)", app, path)
        self.as_user(u)
        self.assertEqual(self.error("select public.attach_pro_document(%s, 'selfie', %s)", app, path),
                         ('field_locked', 'selfie'))

    def test_pro_04_the_selfie_is_queued_once_a_person_decides_and_marked_once_gone(self):
        r = self.reviewer()
        u, app = self.sent(details=CLINICIAN)
        self.as_user(r)
        self.call("select public.decide_application(%s, 'needs_changes', 'Your name differs.', %s)", app,
                  ['full_name'])
        self.as_owner()
        self.assertEqual(self.q('select count(*) from private.files_to_erase')[0][0], 0, 'still needed while fixing')
        self.as_user(u)
        self.call('select public.submit_pro_application(%s)', app)
        self.as_user(r)
        self.call("select public.decide_application(%s, 'approved')", app)
        self.as_role('service_role')
        due = self.call('select public.files_due_for_erasing()')
        self.assertEqual(due, [{'bucket': 'pro-docs', 'path': f'{u}/selfie.pdf'}])
        self.as_role('service_role')
        self.q("select public.file_erased('pro-docs', %s)", f'{u}/selfie.pdf')
        self.as_owner()
        self.assertIsNotNone(self.one("select erased_at from public.pro_documents where kind = 'selfie' and "
                                      "application_id = %s", app))
        self.as_role('service_role')
        self.assertEqual(self.call('select public.files_due_for_erasing()'), [])
        # a no is queued too
        u2, app2 = self.sent(details={**CLINICIAN, 'registration_number': 'G-77777'})
        self.as_user(r)
        self.call("select public.decide_application(%s, 'rejected', 'Not found in the register.')", app2)
        self.as_role('service_role')
        self.assertEqual(len(self.call('select public.files_due_for_erasing()')), 1)
        # nobody else reads or empties the queue
        for who in (u, r):
            self.as_user(who)
            self.assertIsNotNone(self.denied('select public.files_due_for_erasing()'))
            self.as_user(who)
            self.assertIsNotNone(self.denied("select public.file_erased('pro-docs', 'x')"))

    def test_pro_05_the_review_time_is_real_or_nothing(self):
        r = self.reviewer()
        u = self.adult()
        self.as_user(u)
        self.assertEqual(self.call('select public.pro_review_time()'), {'decisions': 0, 'median_hours': None})
        for i in range(5):
            _, app = self.sent(details={**DOCTOR, 'registration_number': f'G-1000{i}'})
            self.as_owner()
            self.q("update public.pro_applications set submitted_at = now() - make_interval(hours => %s) "
                   "where id = %s", 10 + i, app)
            self.as_user(r)
            self.call("select public.decide_application(%s, 'approved')", app)
        self.as_user(u)
        self.assertEqual(self.call('select public.pro_review_time()'), {'decisions': 5, 'median_hours': 12})


class ProDay(BookHelpers):
    def done_visit(self, patient, d, days_ago, token=1, person=None, name='Kamla Sharma', status='done'):
        place = self.place_of(d)
        self.as_owner()
        return self.one(
            "insert into public.visits (patient_id, person_id, for_self, doctor_id, place_id, day, token, starts_at, "
            "ends_at, visitor_name, visitor_age, fee_rupees, status, seen_at) values (%s, %s, %s, %s, %s, %s, %s, "
            "now() - make_interval(days => %s), now() - make_interval(days => %s) + interval '15 minutes', %s, 52, "
            "500, %s, case when %s = 'done' then now() - make_interval(days => %s) end) returning id",
            patient, person, person is None, d, place, ago(days_ago), token, days_ago, days_ago, name, status, status,
            days_ago)

    def signed(self, v, d, review_days=None, days_ago=0, opened=False):
        self.as_owner()
        return self.one(
            "insert into public.prescriptions (visit_id, doctor_id, review_days, signed_at, opened_at) values "
            "(%s, %s, %s, now() - make_interval(days => %s), case when %s then now() end) returning id",
            v, d, review_days, days_ago, opened)

    def said(self, v, answer, days_ago=1):
        self.as_owner()
        self.q("insert into public.visit_checkins (visit_id, due_on, answer, answered_at) values (%s, %s, %s, "
               "case when %s::text is null then null else now() - make_interval(days => %s) end)",
               v, ago(days_ago), answer, answer, days_ago)

    # ---- S2/S3 ---------------------------------------------------------------------------------
    def test_pro_06_how_she_practises_tools_off_and_her_brief_time(self):
        doc, d = self.doctor()
        self.as_user(doc)
        got = self.call("select public.save_pro_setup(array['video', 'opd', 'opd'], array['vaccines'], '08:30')")
        self.assertEqual(got, {'practises': ['opd', 'video'], 'tools_off': ['vaccines'], 'brief_at': '08:30:00'})
        self.as_user(doc)
        setup = self.call('select public.my_doctor()')['setup']
        self.assertEqual((setup['practises'], setup['brief_at']), (['opd', 'video'], '08:30'))
        for sql, word in (("select public.save_pro_setup(array[]::text[])", 'practise_needed'),
                          ("select public.save_pro_setup(array['surgery'])", 'practise_unknown'),
                          ("select public.save_pro_setup(array['opd'], array['Drop table'])", 'tool_unknown'),
                          ("select public.save_pro_setup(array['opd'], '{}', '23:00')", 'brief_time')):
            self.as_user(doc)
            self.assertEqual(self.error(sql)[0], word, sql)
        me = self.patient()
        self.as_user(me)
        self.assertEqual(self.error("select public.save_pro_setup(array['opd'])")[0], 'not_a_verified_doctor')

    # ---- PLIST ---------------------------------------------------------------------------------
    def test_pro_07_her_patients_from_her_own_visits_one_row_each(self):
        doc, d = self.doctor()
        other_doc, od = self.doctor('Kiran Desai')
        me = self.patient()
        ba = self.person(me)['id']
        self.done_visit(me, d, 30, name='Priya Sharma')
        self.done_visit(me, d, 3, token=2, name='Priya S. Sharma')
        self.done_visit(me, d, 5, person=ba, name='Savitaben Shah')
        self.done_visit(me, d, 2, token=3, name='Cancelled Person', status='cancelled', person=None)
        stranger = self.patient()
        self.done_visit(stranger, od, 1, name='Not Hers')
        self.as_user(doc)
        rows = self.call('select public.my_patients()')
        self.assertEqual([(r['name'], r['visits'], r['for_self']) for r in rows],
                         [('Priya S. Sharma', 2, True), ('Savitaben Shah', 1, False)])
        self.assertEqual(rows[0]['last_day'], str(ago(3)))
        self.as_user(other_doc)
        self.assertEqual([r['name'] for r in self.call('select public.my_patients()')], ['Not Hers'])
        self.as_user(me)
        self.assertEqual(self.error('select public.my_patients()')[0], 'not_a_verified_doctor')

    def test_pro_08_worse_the_day_after_and_a_review_past_its_day_come_first(self):
        doc, d = self.doctor()
        quiet = self.patient()
        self.done_visit(quiet, d, 1, token=5, name='Quiet One')
        me = self.patient()
        v = self.done_visit(me, d, 4, name='Worse One')
        self.said(v, 'worse', days_ago=3)
        late = self.patient()
        lv = self.done_visit(late, d, 20, name='Late Review')
        self.signed(lv, d, review_days=7, days_ago=20)
        self.as_user(doc)
        rows = self.call('select public.my_patients()')
        self.assertEqual([r['name'] for r in rows], ['Worse One', 'Late Review', 'Quiet One'])
        self.assertEqual([n['kind'] for n in rows[0]['needs']], ['worse'])
        self.assertEqual(rows[1]['needs'][0]['due'], str(ago(13)))
        # seen again since they said worse: no longer needs her; booked for the review: no longer due
        self.done_visit(me, d, 1, token=2, name='Worse One')
        self.as_owner()
        self.q("insert into public.visits (patient_id, doctor_id, place_id, day, token, starts_at, ends_at, "
               "visitor_name, fee_rupees) values (%s, %s, %s, %s, 9, now() + interval '2 days', "
               "now() + interval '2 days 15 minutes', 'Late Review', 500)", late, d, self.place_of(d),
               today() + datetime.timedelta(days=2))
        self.as_user(doc)
        rows = self.call('select public.my_patients()')
        self.assertTrue(all(r['needs'] == [] for r in rows), rows)
        self.assertEqual([r['next'] is not None for r in rows if r['name'] == 'Late Review'], [True])

    def test_pro_09_search_by_name_and_a_wildcard_widens_nothing(self):
        doc, d = self.doctor()
        for i, name in enumerate(('Kamla Sharma', 'Ravi Patel')):
            self.done_visit(self.patient(), d, 2, token=i + 1, name=name)
        self.as_user(doc)
        self.assertEqual([r['name'] for r in self.call("select public.my_patients('sharm')")], ['Kamla Sharma'])
        self.as_user(doc)
        self.assertEqual(self.call('select public.my_patients(%s)', '%'), [])
        self.as_user(doc)
        self.assertEqual(self.call('select public.my_patients(%s)', '_a_'), [])
        self.as_user(doc)
        self.assertEqual(self.error('select public.my_patients(%s)', 'x' * 61)[0], 'search_too_long')

    # ---- PPAGE ---------------------------------------------------------------------------------
    def test_pro_10_a_patients_page_is_hers_only_as_shared_and_every_look_is_kept(self):
        doc, d = self.doctor()
        other_doc, _ = self.doctor('Kiran Desai')
        me = self.patient()
        old = self.done_visit(me, d, 10, name='Priya Sharma')
        self.signed(old, d, review_days=5, days_ago=10, opened=True)
        self.as_owner()
        rx = self.one('select id from public.prescriptions where visit_id = %s', old)
        self.q("insert into public.prescription_items (prescription_id, position, name, amount, unit, schedule, "
               "morning, night, food, days) values (%s, 1, 'ORS sachet', 1, 'sachet', 'fixed', true, true, 'any', 3)",
               rx)
        draft = self.done_visit(me, d, 2, token=2, name='Priya Sharma')
        self.as_owner()
        self.q('insert into public.prescriptions (visit_id, doctor_id) values (%s, %s)', draft, d)
        self.as_user(doc)
        page = self.call('select public.patient_page(%s)', draft)
        self.assertEqual([h['day'] for h in page['history']], [str(ago(2)), str(ago(10))])
        self.assertIsNone(page['history'][0]['plan'], 'a draft is never shown as a plan')
        self.assertEqual(page['history'][1]['plan']['medicines'][0]['name'], 'ORS sachet')
        self.assertIsNone(page['card'], 'nothing shared today')
        self.as_user(doc)
        self.call('select public.patient_page(%s)', old)  # again within the hour: one line kept
        self.as_user(me)
        looks = self.call('select public.my_patient_looks()')
        self.assertEqual([(lk['doctor'], lk['for']) for lk in looks], [('Asha Rao', None)])
        self.as_user(other_doc)
        self.assertEqual(self.error('select public.patient_page(%s)', old)[0], 'visit_not_open')
        self.as_user(me)
        self.assertEqual(self.error('select public.patient_page(%s)', old)[0], 'not_a_verified_doctor')

    def test_pro_10_the_card_shows_only_when_shared_for_today(self):
        doc, d = self.doctor()
        me = self.patient()
        self.as_owner()
        self.q("insert into public.emergency_cards (person_id, allergies, conditions) values (%s, %s, %s)", me,
               ['penicillin'], ['asthma'])
        v = self.today_visit(me, d, 3)
        self.as_user(doc)
        self.assertIsNone(self.call('select public.patient_page(%s)', v)['card'])
        self.as_user(me)
        self.call('select public.share_for_visit(%s, true)', v)
        self.as_user(doc)
        self.assertEqual(self.call('select public.patient_page(%s)', v)['card'],
                         {'allergies': ['penicillin'], 'conditions': ['asthma']})

    # ---- WATCH and asking back ------------------------------------------------------------------
    def test_pro_11_the_watchlist_worse_first_then_not_answered_only_hers(self):
        doc, d = self.doctor()
        other_doc, od = self.doctor('Kiran Desai')
        rows = []
        for i, (name, answer) in enumerate((('Better One', 'better'), ('Silent One', None), ('Worse One', 'worse'),
                                            ('Same One', 'same'))):
            v = self.done_visit(self.patient(), d, 3, token=i + 1, name=name)
            self.said(v, answer, days_ago=2)
            rows.append(v)
        old = self.done_visit(self.patient(), d, 30, name='Long Ago')
        self.said(old, 'worse', days_ago=29)
        self.said(self.done_visit(self.patient(), od, 3, name='Not Hers'), 'worse', days_ago=2)
        self.as_user(doc)
        self.assertEqual([w['name'] for w in self.call('select public.my_watchlist()')],
                         ['Worse One', 'Silent One', 'Same One', 'Better One'])

    def test_pro_12_ask_back_leaves_one_note_with_a_way_to_book_never_a_booking(self):
        doc, d = self.doctor()
        me = self.patient()
        v = self.done_visit(me, d, 3, name='Priya Sharma')
        self.said(v, 'worse', days_ago=2)
        self.as_user(doc)
        self.assertEqual(self.error("select public.ask_back(%s, 'x')", v)[0], 'note_length')
        self.as_user(doc)
        self.call("select public.ask_back(%s, 'Please come in this week so I can look again.')", v)
        self.as_owner()
        note = self.q("select kind, title, body, data from public.moments where user_id = %s", me)
        self.assertEqual(len(note), 1)
        kind, title, body, data = note[0]
        self.assertEqual((kind, title, body), ('doctor_asks', 'Asha Rao asked you to come back sooner',
                                               'Please come in this week so I can look again.'))
        self.assertEqual(data['doctor_id'], str(d))
        self.assertEqual(self.q('select count(*) from public.visits where patient_id = %s', me)[0][0], 1,
                         'nothing booked for them')
        self.as_user(doc)
        self.assertEqual(self.error('select public.ask_back(%s)', v)[0], 'asked_already')
        self.as_user(doc)
        self.assertIsNotNone(self.call('select public.my_watchlist()')[0]['asked_back_at'])
        upcoming = self.today_visit(self.patient(), d, 4)
        self.as_user(doc)
        self.assertEqual(self.error('select public.ask_back(%s)', upcoming)[0], 'visit_not_seen')
        other_doc, _ = self.doctor('Kiran Desai')
        self.as_user(other_doc)
        self.assertEqual(self.error('select public.ask_back(%s)', v)[0], 'visit_not_open')

    # ---- MBRIEF --------------------------------------------------------------------------------
    def test_pro_13_the_morning_brief_from_her_records_only(self):
        doc, d = self.doctor()
        me = self.patient()
        last = self.done_visit(me, d, 6, name='Priya Sharma')
        self.signed(last, d, days_ago=6, opened=False)
        self.said(last, 'worse', days_ago=2)
        self.today_visit(me, d, 4)
        new = self.patient()
        self.today_visit(new, d, 2)
        self.as_user(doc)
        brief = self.call('select public.morning_brief()')
        self.assertEqual([p['token'] for p in brief['patients']], [2, 4])
        first, seen = brief['patients']
        self.assertEqual((first['last_day'], first['worse']), (None, None))
        self.assertEqual((seen['last_day'], seen['worse'], seen['unopened']), (str(ago(6)), True, True))
        self.assertEqual([w['name'] for w in brief['worse']], ['Priya Sharma'])
        self.as_user(me)
        self.assertEqual(self.error('select public.morning_brief()')[0], 'not_a_verified_doctor')

    # ---- nobody else ---------------------------------------------------------------------------
    def test_pro_14_closed_to_the_public_and_to_everyone_but_her(self):
        self.as_anon()
        for sql in ('select public.my_patients()', 'select public.my_watchlist()', 'select public.morning_brief()',
                    'select public.pro_review_time()', "select public.save_pro_setup(array['opd'])",
                    'select public.my_patient_looks()'):
            self.as_anon()
            self.assertIsNotNone(self.denied(sql), sql)
        u = self.patient()
        for table in ('public.doctor_setup', 'private.patient_looks', 'private.files_to_erase'):
            self.as_user(u)
            self.assertIsNotNone(self.denied(f'select * from {table}'), table)


if __name__ == '__main__':
    unittest.main()
