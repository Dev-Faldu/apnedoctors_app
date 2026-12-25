"""ApneDoctors OS's daily work on the server (deep 15; HOS-14 … HOS-27): departments and rate plans; the doctor's order
as written, each dose ticked by a nurse; fluids; the signed handover; the OT day approved by the OT manager; samples,
critical values and studies; indents and the NDPS register; the bill, the insurer's share and the claim; stores and
reorders the admin approves; the ER; staff, roster and cover; complaints on the hospital's clock; written estimates;
and the day as each role may see it.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json

from test_hospital_os import HospitalOs
from test_partners import ist_today


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(HospitalWork):
        if name.startswith('test_hw_'):
            suite.addTest(HospitalWork(name))
    return suite


class HospitalWork(HospitalOs):
    def work(self, u, o):
        self.as_user(u)
        return self.call('select public.hos_work(%s)', o)

    def staffed(self):
        owner, o = self.hospital()
        team = {r: self.member(owner, o, r, n) for r, n in [
            ('doctor', 'Dr Asha Rao'), ('nurse', 'Sunita'), ('reception', 'Pooja'), ('lab', 'Imran'),
            ('radiology', 'Dr Kapoor'), ('pharmacy', 'Mahesh'), ('billing', 'Kiran'), ('insurance', 'Bhavna'),
            ('ot', 'Sister Mary'), ('er', 'Dr Aamir')]}
        _, bed = self.ward_bed(owner, o)
        return owner, o, team, bed

    # ---- HOS-14 · departments and rate plans ----------------------------------------------------------
    def test_hw_14_the_admin_sets_departments_and_rate_plans_the_desk_reads_them(self):
        owner, o, t, _ = self.staffed()
        self.as_user(owner)
        self.call('select public.hos_dept_save(%s, %s)', o, 'Medicine')
        self.assertEqual(self.err('select public.hos_dept_save(%s, %s)', o, 'medicine'), 'dept_exists')
        self.call('select public.hos_rate_save(%s, %s, %s, %s, %s, %s)', o, 'General ward bed, a day', 250000, 300000,
                  280000, 180000)
        # the same name again changes the prices, never a second row
        self.call('select public.hos_rate_save(%s, %s, %s, %s, %s, %s)', o, 'general ward bed, a day', 260000, 300000,
                  280000, 180000)
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_rate_save(%s, %s, %s, %s, %s, %s)', o, 'X-ray', 1, 1, 1, 1),
                         'not_your_part')
        self.assertEqual(self.work(t['nurse'], o)['rates'], [], 'the ward sees no prices')
        w = self.work(t['billing'], o)
        self.assertEqual([(r['name'], r['cash']) for r in w['rates']], [('general ward bed, a day', 260000)])
        self.assertEqual(w['departments'], ['Medicine'])

    # ---- HOS-15 · doses ---------------------------------------------------------------------------------
    def test_hw_15_the_doctor_writes_the_order_a_nurse_ticks_it_given_once_never_an_hour_early(self):
        owner, o, t, bed = self.staffed()
        a = self.admit(t['reception'], bed)
        now = datetime.datetime.now(datetime.timezone.utc)
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_dose_add(%s, %s, %s)', a, 'Paracetamol 500 mg by mouth', now),
                         'not_your_part', 'a nurse never writes the order')
        self.as_user(t['doctor'])
        d = self.call('select public.hos_dose_add(%s, %s, %s)', a, 'Paracetamol 500 mg by mouth, as I wrote', now)
        later = self.call('select public.hos_dose_add(%s, %s, %s)', a, 'Paracetamol 500 mg by mouth, as I wrote',
                          now + datetime.timedelta(hours=6))
        self.as_user(t['nurse'])
        self.call('select public.hos_dose_give(%s)', d)
        self.assertEqual(self.err('select public.hos_dose_give(%s)', d), 'already_given')
        self.assertEqual(self.err('select public.hos_dose_give(%s)', later), 'too_early')
        doses = self.work(t['nurse'], o)['doses']
        self.assertEqual([(x['order'], x['given_by'] is not None) for x in doses],
                         [('Paracetamol 500 mg by mouth, as I wrote', True),
                          ('Paracetamol 500 mg by mouth, as I wrote', False)])
        self.assertEqual(doses[0]['given_by'], 'Sunita')
        self.assertEqual(self.work(t['billing'], o)['doses'], [], 'billing sees no medicines')

    # ---- HOS-16 · fluids and the handover --------------------------------------------------------------
    def test_hw_16_fluids_as_measured_the_handover_signed_in_the_nurses_words_and_kept(self):
        owner, o, t, bed = self.staffed()
        a = self.admit(t['reception'], bed)
        self.as_user(t['nurse'])
        self.call('select public.hos_fluid_add(%s, %s, %s)', a, 500, 200)
        self.call('select public.hos_fluid_add(%s, %s, %s)', a, 250, 0)
        self.assertEqual(self.err('select public.hos_fluid_add(%s, %s, %s)', a, 0, 0), 'field_invalid')
        self.assertEqual(self.err('select public.hos_handover_sign(%s, %s)', a, ' '), 'field_invalid')
        self.call('select public.hos_handover_sign(%s, %s)', a, 'Watch her pressure; next dose at 2 pm')
        w = self.work(t['nurse'], o)
        self.assertEqual((w['fluids'][0]['in'], w['fluids'][0]['out']), (750, 200))
        self.assertEqual((w['handovers'][0]['recommendation'], w['handovers'][0]['by']),
                         ('Watch her pressure; next dose at 2 pm', 'Sunita'))
        self.as_owner()
        self.assertEqual(self.err('update public.hos_handovers set recommendation = %s', 'changed'), 'record_kept')
        self.as_user(t['pharmacy'])
        self.assertEqual(self.err('select public.hos_handover_sign(%s, %s)', a, 'x y'), 'not_your_part')

    # ---- HOS-17 · the OT day ----------------------------------------------------------------------------
    def test_hw_17_the_ot_day_from_each_surgeons_own_times_approved_again_after_a_change(self):
        owner, o, t, _ = self.staffed()
        today = ist_today()
        self.as_user(t['doctor'])
        c1 = self.call('select public.hos_ot_case_add(%s, %s, %s, %s, %s, %s)', o, today, 'OT 1', 'Dr Asha Rao',
                       'Knee replacement', 'Mohan Lal')
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_ot_approve(%s, %s)', o, today), 'not_your_part')
        self.as_user(t['ot'])
        self.assertEqual(self.err('select public.hos_ot_approve(%s, %s)', o, today + datetime.timedelta(days=1)),
                         'nothing_planned')
        self.call('select public.hos_ot_approve(%s, %s)', o, today)
        self.assertEqual(len(self.work(t['ot'], o)['ot_approved']), 1)
        self.assertEqual(self.err('select public.hos_ot_case_state(%s, %s)', c1, 'done'), 'case_state')
        self.call('select public.hos_ot_case_state(%s, %s)', c1, 'in_theatre')
        self.as_owner()
        self.q("update public.hos_ot_cases set started_at = now() - interval '95 minutes' where id = %s", c1)
        self.as_user(t['ot'])
        self.call('select public.hos_ot_case_state(%s, %s)', c1, 'done')
        # a second case for the same surgeon and procedure carries her own past time; the day asks for approval again
        self.as_user(t['doctor'])
        self.call('select public.hos_ot_case_add(%s, %s, %s, %s, %s, %s)', o, today, 'OT 1', 'dr asha rao',
                  'knee replacement', 'Kamla Devi')
        w = self.work(t['ot'], o)
        self.assertEqual(w['ot_approved'], [])
        planned = [c for c in w['ot'] if c['state'] == 'planned'][0]
        self.assertEqual(planned['past'], [95])
        self.assertEqual(self.work(t['billing'], o)['ot'], [])

    # ---- HOS-18 · samples, critical values, studies -------------------------------------------------------
    def test_hw_18_samples_in_order_a_critical_value_as_printed_until_a_doctor_sees_it_studies_reported(self):
        owner, o, t, bed = self.staffed()
        a = self.admit(t['reception'], bed)
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_sample_add(%s, %s)', a, 'Potassium'), 'not_your_part')
        self.as_user(t['doctor'])
        s = self.call('select public.hos_sample_add(%s, %s)', a, 'Serum potassium')
        st = self.call('select public.hos_study_add(%s, %s, %s)', a, 'Chest X-ray', 'urgent')
        self.as_user(t['lab'])
        self.assertEqual(self.err('select public.hos_sample_state(%s, %s)', s, 'received'), 'sample_state')
        self.as_user(t['nurse'])
        self.call('select public.hos_sample_state(%s, %s)', s, 'collected')
        self.as_user(t['lab'])
        self.assertEqual(self.err('select public.hos_sample_critical(%s, %s)', s, 'K 6.9'), 'sample_state')
        self.call('select public.hos_sample_state(%s, %s)', s, 'received')
        self.call('select public.hos_sample_critical(%s, %s)', s, 'K+ 6.9 mmol/L (3.5–5.1) H')
        seen = self.work(t['nurse'], o)['samples'][0]
        self.assertEqual((seen['critical'], seen['state']), ('K+ 6.9 mmol/L (3.5–5.1) H', 'resulted'))
        self.as_user(t['lab'])
        self.assertEqual(self.err('select public.hos_sample_seen(%s)', s), 'not_your_part')
        self.as_user(t['doctor'])
        self.call('select public.hos_sample_seen(%s)', s)
        self.assertEqual(self.err('select public.hos_sample_seen(%s)', s), 'already_seen')
        after = self.work(t['doctor'], o)['samples'][0]
        self.assertEqual((after['critical'], after['seen_by']), (None, 'Dr Asha Rao'))
        self.as_user(t['radiology'])
        self.call('select public.hos_study_report(%s)', st)
        self.assertEqual(self.err('select public.hos_study_report(%s)', st), 'already_reported')
        self.assertEqual(self.work(t['radiology'], o)['studies'][0]['reported_by'], 'Dr Kapoor')
        self.assertEqual(self.work(t['radiology'], o)['samples'], [], 'radiology sees no samples')

    # ---- HOS-19 · indents and the NDPS register -----------------------------------------------------------
    def test_hw_19_indents_issued_once_the_ndps_register_never_changed_and_never_below_nothing(self):
        owner, o, t, _ = self.staffed()
        self.as_user(t['nurse'])
        i = self.call('select public.hos_indent_add(%s, %s, %s)', o, 'Ward 2', ['Gloves, 2 boxes', ' ', 'Saline 500 ml, 6'])
        self.as_user(t['pharmacy'])
        self.call('select public.hos_indent_issue(%s)', i)
        self.assertEqual(self.err('select public.hos_indent_issue(%s)', i), 'already_issued')
        ind = self.work(t['nurse'], o)['indents'][0]
        self.assertEqual((ind['items'], ind['issued_by']), (['Gloves, 2 boxes', 'Saline 500 ml, 6'], 'Mahesh'))
        self.as_user(t['pharmacy'])
        self.call('select public.hos_ndps_move(%s, %s, %s, %s, %s)', o, 'Morphine 10 mg ampoule', 'opening', 10, None)
        self.assertEqual(self.err('select public.hos_ndps_move(%s, %s, %s, %s, %s)', o, 'morphine 10 mg ampoule',
                                  'opening', 5, None), 'already_opened')
        self.assertEqual(self.err('select public.hos_ndps_move(%s, %s, %s, %s, %s)', o, 'Morphine 10 mg ampoule',
                                  'given', 1, None), 'field_invalid', 'given names who it went to')
        self.call('select public.hos_ndps_move(%s, %s, %s, %s, %s)', o, 'Morphine 10 mg ampoule', 'given', 2,
                  'Kamla Devi')
        self.assertEqual(self.err('select public.hos_ndps_move(%s, %s, %s, %s, %s)', o, 'Morphine 10 mg ampoule',
                                  'given', 9, 'Kamla Devi'), 'ndps_short')
        n = self.work(t['pharmacy'], o)['ndps'][0]
        self.assertEqual((n['opening'], n['received'], n['given']), (10, None, 2))
        self.as_owner()
        self.assertEqual(self.err('delete from public.hos_ndps'), 'record_kept')
        self.assertEqual(self.work(t['nurse'], o)['ndps'], [], 'only the pharmacy and the admin read the register')

    # ---- HOS-20 · the bill --------------------------------------------------------------------------------
    def test_hw_20_lines_and_deposits_by_billing_the_insurers_share_finalised_once_and_it_stops_holding(self):
        owner, o, t, bed = self.staffed()
        a = self.admit(t['reception'], bed, payer='Star Health')
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_bill_line_add(%s, %s, %s)', a, 'Bed', 100), 'not_your_part')
        self.as_user(t['billing'])
        self.assertEqual(self.err('select public.hos_bill_finalise(%s)', a), 'bill_empty')
        l1 = self.call('select public.hos_bill_line_add(%s, %s, %s)', a, 'General ward bed, 2 days', 520000)
        wrong = self.call('select public.hos_bill_line_add(%s, %s, %s)', a, 'Typed twice', 100)
        self.call('select public.hos_bill_line_remove(%s)', wrong)
        self.call('select public.hos_deposit_add(%s, %s)', a, 200000)
        self.assertEqual(self.err('select public.hos_bill_insurer(%s, %s)', a, 300000), 'not_your_part')
        self.as_user(t['insurance'])
        self.call('select public.hos_bill_insurer(%s, %s)', a, 300000)
        b = self.work(t['billing'], o)['bills'][0]
        self.assertEqual(([x['name'] for x in b['lines']], b['deposit'], b['insurer']),
                         (['General ward bed, 2 days'], 200000, 300000))
        self.as_user(t['billing'])
        self.call('select public.hos_bill_finalise(%s)', a)
        self.assertEqual(self.err('select public.hos_bill_line_add(%s, %s, %s)', a, 'Late', 100), 'bill_final')
        self.assertEqual(self.err('select public.hos_bill_line_remove(%s)', l1), 'bill_final')
        held = [x['blocker'] for x in self.board(owner, o)['admissions'][0]['blockers'] if x['cleared_at'] is None]
        self.assertNotIn('bill', held)
        # someone paying themselves has no insurer's share
        _, bed2 = self.ward_bed(owner, o, 'Ward 3', '3-01')
        a2 = self.admit(t['reception'], bed2, name='Mohan Lal')
        self.as_user(t['insurance'])
        self.assertEqual(self.err('select public.hos_bill_insurer(%s, %s)', a2, 1), 'not_insured')
        self.assertEqual(self.work(t['nurse'], o)['bills'], [])

    # ---- HOS-21 · the claim -------------------------------------------------------------------------------
    def test_hw_21_the_claims_details_and_papers_marked_sent_only_once_the_bill_is_final(self):
        owner, o, t, bed = self.staffed()
        a = self.admit(t['reception'], bed, payer='Star Health')
        today = ist_today()
        self.as_user(t['insurance'])
        c = self.call('select public.hos_claim_save(%s, %s, %s, %s, %s, %s, %s, %s)', a, today - datetime.timedelta(days=12),
                      450000, 300000, 50000000, False, 10, 'Company policy')
        self.call('select public.hos_claim_paper(%s, %s, %s)', c, 'Itemised bill', True)
        self.call('select public.hos_claim_paper(%s, %s, %s)', c, 'Admission note', True)
        self.call('select public.hos_claim_paper(%s, %s, %s)', c, 'Admission note', True)
        self.assertEqual(self.err('select public.hos_claim_paper(%s, %s, %s)', c, 'A selfie', True), 'paper_unknown')
        self.assertEqual(self.err('select public.hos_claim_send(%s)', c), 'bill_not_final')
        self.as_user(t['billing'])
        self.call('select public.hos_bill_line_add(%s, %s, %s)', a, 'Knee replacement package', 18000000)
        self.call('select public.hos_bill_finalise(%s)', a)
        self.as_user(t['insurance'])
        self.call('select public.hos_claim_send(%s)', c)
        self.assertEqual(self.err('select public.hos_claim_send(%s)', c), 'already_sent')
        self.assertEqual(self.err('select public.hos_claim_paper(%s, %s, %s)', c, 'Discharge summary', True),
                         'already_sent')
        k = self.work(t['billing'], o)['claims'][0]
        self.assertEqual((k['papers'], k['amount'], k['copay'], k['second'], k['insurer'], k['sent_by']),
                         (['Admission note', 'Itemised bill'], 18000000, 10, 'Company policy', 'Star Health', 'Bhavna'))
        _, bed2 = self.ward_bed(owner, o, 'Ward 3', '3-01')
        a2 = self.admit(t['reception'], bed2, name='Mohan Lal')
        self.as_user(t['insurance'])
        self.assertEqual(self.err('select public.hos_claim_save(%s, %s, %s, %s, %s, %s, %s, %s)', a2, today, 1, 1, 1,
                                  False, 0, None), 'not_insured')

    # ---- HOS-22 · stores --------------------------------------------------------------------------------
    def test_hw_22_stores_counted_used_never_below_nothing_reorders_approved_by_the_admin_only(self):
        owner, o, t, _ = self.staffed()
        self.as_user(t['ot'])
        i = self.call('select public.hos_store_item_add(%s, %s, %s, %s)', o, 'Knee implant, size 3', 'piece', 4)
        self.assertEqual(self.err('select public.hos_store_item_add(%s, %s, %s, %s)', o, 'knee implant, size 3', 'piece',
                                  1), 'item_exists')
        self.call('select public.hos_store_move(%s, %s, %s)', i, 'used', 3)
        self.assertEqual(self.err('select public.hos_store_move(%s, %s, %s)', i, 'used', 2), 'not_enough')
        self.call('select public.hos_store_move(%s, %s, %s)', i, 'received', 5)
        self.assertEqual(self.err('select public.hos_reorder_approve(%s, %s)', i, 10), 'not_your_part')
        self.as_user(owner)
        self.call('select public.hos_reorder_approve(%s, %s)', i, 10)
        x = self.work(t['ot'], o)['stock'][0]
        self.assertEqual((x['stock'], x['approved']['qty']), (6, 10))
        self.assertEqual(x['per_day'], 0, 'the middle day over four weeks: most days nothing was used')
        self.assertEqual(self.work(t['nurse'], o)['stock'], [])

    # ---- HOS-23 · the ER --------------------------------------------------------------------------------
    def test_hw_23_er_arrivals_by_triage_level_moved_to_a_free_bed_with_why_as_the_doctor_writes_it(self):
        owner, o, t, bed = self.staffed()
        self.as_user(t['reception'])
        e1 = self.call('select public.hos_er_add(%s, %s, %s, %s, %s)', o, 'Ramesh Patel', 58, 3, 'Fell off a scooter')
        e2 = self.call('select public.hos_er_add(%s, %s, %s, %s, %s)', o, 'Geeta Ben', 71, 1, 'Chest pain, says the crew')
        self.assertEqual([x['name'] for x in self.work(t['er'], o)['er']], ['Geeta Ben', 'Ramesh Patel'])
        self.assertIsNone(self.work(t['reception'], o)['er'][0]['words'], 'the desk sees who, not why')
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_er_to_bed(%s, %s, %s, %s, %s, %s)', e2, bed, 'Dr Aamir',
                                  'Chest pain', None, None), 'not_your_part')
        self.as_user(t['er'])
        a = self.call('select public.hos_er_to_bed(%s, %s, %s, %s, %s, %s)', e2, bed, 'Dr Aamir Sheikh',
                      'Watch after chest pain, as I wrote', 'Medicine', None)
        self.assertEqual(self.err('select public.hos_er_to_bed(%s, %s, %s, %s, %s, %s)', e1, bed, 'Dr Aamir',
                                  'Fall', None, None), 'bed_taken')
        self.call('select public.hos_er_left(%s)', e1)
        self.assertEqual(self.err('select public.hos_er_left(%s)', e1), 'already_moved')
        self.assertEqual(self.work(t['er'], o)['er'], [])
        adm = self.board(owner, o)['admissions'][0]
        self.assertEqual((adm['id'], adm['name'], adm['reason']), (str(a), 'Geeta Ben', 'Watch after chest pain, as I wrote'))

    # ---- HOS-24 · staff, roster, cover ---------------------------------------------------------------------
    def test_hw_24_the_admin_keeps_units_registrations_the_roster_and_the_cover_rule(self):
        owner, o, t, bed = self.staffed()
        self.admit(t['reception'], bed)
        self.as_owner()
        ward = self.one('select ward_id from public.hos_beds where id = %s', bed)
        self.as_user(owner)
        self.call('select public.hos_staff_save(%s, %s, %s, %s, %s, %s)', o, t['nurse'], 'Ward 2',
                  'Gujarat Nursing Council', 'GNC-55120', ist_today() + datetime.timedelta(days=40))
        self.assertEqual(self.err('select public.hos_staff_save(%s, %s, %s, %s, %s, %s)', o, t['nurse'], 'Ward 2',
                                  'Gujarat Nursing Council', None, None), 'field_invalid')
        self.call('select public.hos_roster_set(%s, %s, %s, %s)', o, t['nurse'], ist_today(), 'morning')
        self.call('select public.hos_cover_set(%s, %s)', ward, 4)
        stranger = self.person('Ravi')
        self.as_user(owner)
        self.assertEqual(self.err('select public.hos_roster_set(%s, %s, %s, %s)', o, stranger, ist_today(), 'night'),
                         'not_member')
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_cover_set(%s, %s)', ward, 2), 'not_your_part')
        w = self.work(owner, o)
        sunita = [x for x in w['staff'] if x['name'] == 'Sunita'][0]
        self.assertEqual((sunita['unit'], sunita['registration'], sunita['shift']), ('Ward 2', 'GNC-55120', 'morning'))
        self.assertEqual((w['cover'][0]['unit'], w['cover'][0]['per_nurse'], w['cover'][0]['patients']),
                         ('Ward 2', 4, 1))
        self.assertEqual(self.work(t['nurse'], o)['staff'], [])
        self.assertEqual(self.work(t['nurse'], o)['my_unit'], 'Ward 2', 'a nurse’s own unit, for her own list')

    # ---- HOS-25 · complaints ------------------------------------------------------------------------------
    def test_hw_25_complaints_on_the_hospitals_own_clock_acknowledged_then_answered_in_words(self):
        owner, o, t, _ = self.staffed()
        self.as_user(t['reception'])
        c = self.call('select public.hos_complaint_add(%s, %s, %s)', o, 'Mohan Lal', 'Waited three hours at billing')
        self.call('select public.hos_complaint_ack(%s)', c)
        self.assertEqual(self.err('select public.hos_complaint_ack(%s)', c), 'already_acknowledged')
        self.assertEqual(self.err('select public.hos_complaint_answer(%s, %s)', c, 'ok'), 'field_invalid')
        self.call('select public.hos_complaint_answer(%s, %s)', c, 'We added a second billing counter from Monday.')
        self.assertEqual(self.err('select public.hos_complaint_answer(%s, %s)', c, 'Again, in words.'), 'already_answered')
        w = self.work(t['reception'], o)
        self.assertEqual((w['complaints'][0]['answer'], w['complaint_days']),
                         ('We added a second billing counter from Monday.', 7))
        self.assertEqual(self.work(t['billing'], o)['complaints'], [])

    # ---- HOS-26 · estimates -------------------------------------------------------------------------------
    def test_hw_26_an_estimate_from_the_hospitals_lines_given_once_never_changed_the_yes_only_after(self):
        owner, o, t, _ = self.staffed()
        lines = json.dumps([{'name': 'Knee replacement package', 'paise': 18000000},
                            {'name': 'Implant, size 3', 'paise': 6500000}])
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_estimate_save(%s, %s, %s, %s, %s::jsonb, %s, %s)', o, 'Mohan Lal',
                                  'Knee replacement', 'cash', lines, 3, 5), 'not_your_part')
        self.as_user(t['billing'])
        self.assertEqual(self.err('select public.hos_estimate_save(%s, %s, %s, %s, %s::jsonb, %s, %s)', o, 'Mohan Lal',
                                  'Knee replacement', 'cash', json.dumps([{'name': 'X', 'paise': 'lots'}]), 3, 5),
                         'field_invalid')
        e = self.call('select public.hos_estimate_save(%s, %s, %s, %s, %s::jsonb, %s, %s)', o, 'Mohan Lal',
                      'Knee replacement', 'insurer', lines, 3, 5)
        self.assertEqual(self.err('select public.hos_estimate_yes(%s)', e), 'not_given')
        self.call('select public.hos_estimate_give(%s)', e)
        self.assertEqual(self.err('select public.hos_estimate_give(%s)', e), 'already_given')
        self.call('select public.hos_estimate_yes(%s)', e)
        self.assertEqual(self.err('select public.hos_estimate_yes(%s)', e), 'already_yes')
        x = self.work(t['reception'], o)['estimates'][0]
        self.assertEqual((x['payer'], sum(l['paise'] for l in x['lines']), x['yes_at'] is not None),
                         ('insurer', 24500000, True))
        self.as_owner()
        self.assertEqual(self.one('select total_paise from public.hos_estimates where id = %s', e), 24500000)

    # ---- HOS-27 · the day as each role may see it -----------------------------------------------------------
    def test_hw_27_the_days_parts_only_for_their_roles_history_counts_only_and_strangers_refused(self):
        owner, o, t, bed = self.staffed()
        self.admit(t['reception'], bed)
        w = self.work(owner, o)
        self.assertEqual(len(w['history']), 7)
        self.assertTrue(all(len(d) == 8 for d in w['history']), 'the last eight of each weekday')
        self.assertEqual(sum(sum(d) for d in w['history']), 0, 'today’s admission is not history yet')
        lab = self.work(t['lab'], o)
        for part in ('doses', 'fluids', 'handovers', 'bills', 'claims', 'stock', 'staff', 'complaints', 'estimates',
                     'rates', 'ndps', 'ot', 'er'):
            self.assertEqual(lab[part], [], part)
        stranger = self.person('Ravi')
        self.as_user(stranger)
        self.assertEqual(self.err('select public.hos_work(%s)', o), 'not_in_org')
        ph = self.apply()
        self.as_user(ph)
        self.assertEqual(self.err('select public.hos_work(%s)', self.org(ph)), 'not_your_part')
        self.as_anon()
        self.assertIn('permission denied', self.err('select public.hos_work(%s)', o))
