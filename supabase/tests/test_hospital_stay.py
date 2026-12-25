"""A patient's own hospital stay on the server (deep 07 Y7, Y8a, Y8b, HOME; deep 15 OS12, OS16, OS22, OS26; HST-01 …
HST-13): the desk's one-time code, the patient's yes and what they choose to see, the summary as signed, home medicines
as written, consent forms signed on the phone, referrals to another hospital only with the patient's yes, theatre
steps, who looked, and fam's "In hospital".

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime

from test_hospital_os import HospitalOs
from test_partners import ist_today


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(HospitalStay):
        if name.startswith('test_hst_'):
            suite.addTest(HospitalStay(name))
    return suite


class HospitalStay(HospitalOs):
    def staffed(self):
        owner, o = self.hospital()
        team = {r: self.member(owner, o, r, n) for r, n in [
            ('doctor', 'Dr Asha Rao'), ('nurse', 'Sunita'), ('reception', 'Pooja'), ('billing', 'Kiran'),
            ('ot', 'Sister Mary')]}
        _, bed = self.ward_bed(owner, o)
        a = self.admit(team['reception'], bed)
        return owner, o, team, a

    def stay_code(self, u, a):
        self.as_user(u)
        return self.call('select public.hos_stay_code(%s)', a)['code']

    def stay_link(self, p, code, shares=('steps', 'bill', 'summary', 'medicines'), person=None):
        self.as_user(p)
        return self.call('select public.stay_join(%s, %s, %s::text[])', code, person, list(shares))

    def stays(self, p):
        self.as_user(p)
        return self.call('select public.my_stays()')

    def linked(self, shares=('steps', 'bill', 'summary', 'medicines')):
        owner, o, t, a = self.staffed()
        p = self.patient()
        link = self.stay_link(p, self.stay_code(t['reception'], a), shares)
        return owner, o, t, a, p, link

    def stay_work(self, u, o):
        self.as_user(u)
        return self.call('select public.hos_stay_work(%s)', o)

    # ---- HST-01 · the desk's code --------------------------------------------------------------------------------
    def test_hst_01_the_desk_makes_a_one_time_code_a_new_one_replaces_it_never_for_a_linked_stay(self):
        owner, o, t, a = self.staffed()
        c1 = self.stay_code(t['reception'], a)
        self.assertRegex(c1, r'^[A-HJ-NP-Z2-9]{8}$')
        c2 = self.stay_code(t['nurse'], a)
        self.assertNotEqual(c1, c2)
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.hos_stay_links where admission_id = %s', a), 1)
        p = self.patient()
        self.as_user(p)
        self.assertEqual(self.err('select public.stay_preview(%s)', c1), 'code_wrong', 'the old code is gone')
        self.stay_link(p, c2)
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_stay_code(%s)', a), 'already_linked')
        self.as_user(t['ot'])
        self.assertEqual(self.err('select public.hos_stay_code(%s)', a), 'not_your_part')
        w = self.stay_work(t['reception'], o)
        self.assertEqual([(x['status'], x['code']) for x in w['links']], [('linked', None)])

    # ---- HST-02 · who asks, before any yes -----------------------------------------------------------------------
    def test_hst_02_the_patient_sees_who_asks_typed_any_way_with_care_consent_a_teen_with_a_parent(self):
        owner, o, t, a = self.staffed()
        c = self.stay_code(t['reception'], a)
        p = self.patient()
        self.as_user(p)
        typed = c[:4].lower() + '-' + c[4:].lower()
        got = self.call('select public.stay_preview(%s)', typed)
        self.assertEqual((got['hospital'], got['city'], got['name'], got['status']),
                         ('Sabarmati Care Hospital', 'Ahmedabad', 'Kamla Devi', 'admitted'))
        self.assertEqual(self.err('select public.stay_preview(%s)', 'ZZZZZZZZ'), 'code_wrong')
        stranger = self.new_user()
        self.basics(stranger, *self.years_ago(30), first='Ravi', gender='man')
        self.as_user(stranger)
        self.assertEqual(self.err('select public.stay_preview(%s)', c), 'consent_needed')
        self.as_owner()
        self.q("update public.hos_stay_links set code_expires_at = now() - interval '1 minute' where code = %s", c)
        self.as_user(p)
        self.assertEqual(self.err('select public.stay_preview(%s)', c), 'code_expired')
        self.assertEqual(self.err('select public.stay_join(%s, null, %s::text[])', c, ['steps']), 'code_expired')

    # ---- HST-03 · yes, with what they choose -----------------------------------------------------------------------
    def test_hst_03_the_yes_links_once_for_themselves_or_someone_they_manage_only_what_they_chose(self):
        owner, o, t, a = self.staffed()
        c = self.stay_code(t['reception'], a)
        p = self.patient()
        self.as_user(p)
        ba = self.call('select public.save_person(%s, %s, %s)', 'Kamla Devi', 'grandmother', 1958)['id']
        self.assertEqual(self.err('select public.stay_join(%s, null, %s::text[])', c, ['steps', 'diagnosis']),
                         'field_invalid')
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.err('select public.stay_join(%s, %s, %s::text[])', c, ba, ['steps']), 'not_found',
                         'nobody links a stay for someone they don\'t manage')
        link = self.stay_link(p, c, ['steps'], person=ba)
        self.as_user(other)
        self.assertEqual(self.err('select public.stay_join(%s, null, %s::text[])', c, ['steps']), 'code_used')
        s = self.stays(p)
        self.assertEqual(len(s), 1)
        s = s[0]
        self.assertEqual((s['id'], s['person_name'], s['hospital'], s['ward'], s['bed'], s['doctor']),
                         (str(link), 'Kamla Devi', 'Sabarmati Care Hospital', 'Ward 2', '2-01', 'Dr Asha Rao'))
        self.assertEqual([b['blocker'] for b in s['steps']['blockers']], ['summary', 'medicines', 'bill', 'transport'])
        self.assertIsNone(s['bill'])
        self.assertIsNone(s['summary'])
        self.assertIsNone(s['medicines'])
        self.assertEqual(self.stays(other), [])

    # ---- HST-04 · change it or stop ---------------------------------------------------------------------------------
    def test_hst_04_what_they_see_changes_at_once_stopping_ends_it_for_good(self):
        owner, o, t, a, p, link = self.linked(['steps'])
        self.as_user(p)
        self.call('select public.stay_shares(%s, %s::text[])', link, ['steps', 'bill'])
        self.assertIsNotNone(self.stays(p)[0]['bill'])
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.stay_shares(%s, %s::text[])', link, ['bill']), 'not_found')
        self.as_user(p)
        self.call('select public.stay_end(%s)', link)
        self.assertEqual(self.stays(p), [])
        self.assertEqual(self.err('select public.stay_end(%s)', link), 'not_found')
        # the desk can make a new code once it ended
        self.assertRegex(self.stay_code(t['reception'], a), r'^[A-HJ-NP-Z2-9]{8}$')

    # ---- HST-05 · the summary as signed -------------------------------------------------------------------------------
    def test_hst_05_the_summary_exactly_as_the_doctor_signs_it_once_and_its_step_clears(self):
        owner, o, t, a, p, link = self.linked()
        words = 'Admitted after a fall. Watched for 2 days. X-ray showed no break. Walk with support for a week.'
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_summary_sign(%s, %s)', a, words), 'not_your_part')
        self.as_user(t['doctor'])
        self.assertEqual(self.err('select public.hos_summary_sign(%s, %s)', a, 'short'), 'field_invalid')
        self.call('select public.hos_summary_sign(%s, %s)', a, words)
        self.assertEqual(self.err('select public.hos_summary_sign(%s, %s)', a, words), 'already_signed')
        s = self.stays(p)[0]
        self.assertEqual((s['summary']['words'], s['summary']['by']), (words, 'Dr Asha Rao'))
        self.assertIsNotNone([b for b in s['steps']['blockers'] if b['blocker'] == 'summary'][0]['cleared_at'])
        self.assertEqual(self.stay_work(t['nurse'], o)['summaries'][0]['words'], words)
        self.assertIsNone(self.stay_work(t['billing'], o)['summaries'], 'billing reads no summary')

    # ---- HST-06 · home medicines as written ----------------------------------------------------------------------------
    def test_hst_06_home_medicines_as_written_looks_right_only_when_shared_off_only_before_seen(self):
        owner, o, t, a, p, link = self.linked(['steps'])
        self.as_user(t['doctor'])
        m1 = self.call('select public.hos_home_med_add(%s, %s)', a, 'Tab. Paracetamol 650 mg, when in pain, at most 3 a day')
        m2 = self.call('select public.hos_home_med_add(%s, %s)', a, 'Tab. Calcium 500 mg, once a day after lunch, 30 days')
        self.call('select public.hos_home_med_remove(%s)', m2)
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_home_med_add(%s, %s)', a, 'Tab. X'), 'not_your_part')
        self.as_user(p)
        self.assertEqual(self.err('select public.stay_meds_seen(%s)', link), 'not_shared')
        self.call('select public.stay_shares(%s, %s::text[])', link, ['steps', 'medicines'])
        self.call('select public.stay_meds_seen(%s)', link)
        meds = self.stays(p)[0]['medicines']
        self.assertEqual([(m['line'], m['by']) for m in meds],
                         [('Tab. Paracetamol 650 mg, when in pain, at most 3 a day', 'Dr Asha Rao')])
        self.assertIsNotNone(meds[0]['seen_at'])
        self.as_user(t['doctor'])
        self.assertEqual(self.err('select public.hos_home_med_remove(%s)', m1), 'already_seen')

    # ---- HST-07 · consent forms on the phone ---------------------------------------------------------------------------
    def test_hst_07_a_form_only_to_a_linked_stay_signed_with_the_typed_name_or_declined_kept_once(self):
        owner, o, t, a = self.staffed()
        words = 'I agree to an X-ray of my right hip. The risks were explained to me in a language I understand.'
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_form_send(%s, %s, %s)', a, 'X-ray consent', words), 'not_linked')
        p = self.patient()
        self.stay_link(p, self.stay_code(t['reception'], a), ['steps'])
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_form_send(%s, %s, %s)', a, 'X', 'too short'), 'field_invalid')
        f1 = self.call('select public.hos_form_send(%s, %s, %s)', a, 'X-ray consent', words)
        f2 = self.call('select public.hos_form_send(%s, %s, %s)', a, 'Photos for the record', words)
        forms = self.stays(p)[0]['forms']
        self.assertEqual([f['title'] for f in forms], ['Photos for the record', 'X-ray consent'])
        self.as_user(p)
        self.assertEqual(self.err('select public.stay_form_answer(%s, true, %s)', f1, 'K'), 'field_invalid:name')
        self.assertEqual(self.err('select public.stay_form_answer(%s, true, %s)', f1, 'Kamla 2'), 'field_invalid:name')
        self.call('select public.stay_form_answer(%s, true, %s)', f1, 'Kamla Devi')
        self.call('select public.stay_form_answer(%s, false, null)', f2)
        self.assertEqual(self.err('select public.stay_form_answer(%s, false, null)', f1), 'already_answered')
        stranger = self.patient()
        self.as_user(stranger)
        self.assertEqual(self.err('select public.stay_form_answer(%s, true, %s)', f2, 'Ravi'), 'not_found')
        w = {f['title']: f for f in self.stay_work(t['reception'], o)['forms']}
        self.assertEqual(w['X-ray consent']['signed_name'], 'Kamla Devi')
        self.assertIsNotNone(w['Photos for the record']['declined_at'])
        self.as_owner()
        with self.assertRaises(Exception):
            self.q("update public.hos_forms set words = 'changed later on, after signing it' where id = %s", f1)

    # ---- HST-08 · referrals with the patient's yes -----------------------------------------------------------------------
    def test_hst_08_a_referral_waits_for_the_patient_s_yes_then_the_other_hospital_sees_only_what_was_listed(self):
        owner, o, t, a, p, link = self.linked(['steps'])
        owner2 = self.apply('hospital', {'name': 'Narmada Heart Institute', 'city': 'Vadodara',
                                         'registration_number': 'GJ/VAD/CEA/2020/044'})
        o2 = self.org(owner2)
        self.as_user(t['doctor'])
        places = self.call('select public.hos_referral_places(%s)', o)
        self.assertEqual([(x['name'], x['city']) for x in places], [('Narmada Heart Institute', 'Vadodara')])
        self.call('select public.hos_summary_sign(%s, %s)', a, 'Admitted after a fall; watched two days; no break.')
        self.vitals(t['nurse'], a)
        self.as_user(t['doctor'])
        self.assertEqual(self.err('select public.hos_referral_add(%s, %s, %s, %s::text[])', a, o, 'Heart check',
                                  ['summary']), 'hospital_unavailable')
        self.assertEqual(self.err('select public.hos_referral_add(%s, %s, %s, %s::text[])', a, o2, 'Heart check',
                                  ['summary', 'bill']), 'field_invalid')
        r = self.call('select public.hos_referral_add(%s, %s, %s, %s::text[])', a, o2, 'Heart rhythm check',
                      ['summary'])
        self.assertEqual(self.err('select public.hos_referral_add(%s, %s, %s, %s::text[])', a, o2, 'Again',
                                  ['summary']), 'already_asked')
        self.assertEqual(self.stay_work(owner2, o2)['referrals_in'], [], 'nothing reaches them before the yes')
        self.as_user(owner2)
        self.assertEqual(self.err('select public.hos_referral_answer(%s, true, null)', r), 'referral_state')
        s = self.stays(p)[0]
        self.assertEqual([(x['to'], x['state'], x['shares']) for x in s['referrals']],
                         [('Narmada Heart Institute', 'asked', ['summary'])])
        self.as_user(p)
        self.call('select public.stay_referral_answer(%s, true)', r)
        self.assertEqual(self.err('select public.stay_referral_answer(%s, false)', r), 'already_answered')
        inn = self.stay_work(owner2, o2)['referrals_in'][0]
        self.assertEqual((inn['patient'], inn['from'], inn['why'], inn['summary'], inn['vitals']),
                         ('Kamla Devi', 'Sabarmati Care Hospital', 'Heart rhythm check',
                          'Admitted after a fall; watched two days; no break.', None))
        self.as_user(owner2)
        self.assertEqual(self.err('select public.hos_referral_answer(%s, false, null)', r), 'field_invalid:answer')
        self.call('select public.hos_referral_answer(%s, true, %s)', r, 'Come on Monday at 10')
        out = self.stay_work(t['doctor'], o)['referrals_out'][0]
        self.assertEqual((out['state'], out['answer']), ('accepted', 'Come on Monday at 10'))

    def test_hst_09_a_no_keeps_everything_where_it_is_and_nobody_outside_answers(self):
        owner, o, t, a, p, link = self.linked(['steps'])
        owner2 = self.apply('hospital', {'name': 'Narmada Heart Institute', 'city': 'Vadodara',
                                         'registration_number': 'GJ/VAD/CEA/2020/044'})
        o2 = self.org(owner2)
        self.as_user(t['doctor'])
        r = self.call('select public.hos_referral_add(%s, %s, %s, %s::text[])', a, o2, 'Heart check', ['vitals'])
        stranger = self.patient()
        self.as_user(stranger)
        self.assertEqual(self.err('select public.stay_referral_answer(%s, true)', r), 'not_found')
        self.as_user(p)
        self.call('select public.stay_referral_answer(%s, false)', r)
        self.assertEqual(self.stay_work(owner2, o2)['referrals_in'], [])
        self.as_user(t['doctor'])
        self.assertEqual(self.err('select public.hos_referral_withdraw(%s)', r), 'referral_state')

    # ---- HST-10 · theatre steps -------------------------------------------------------------------------------------
    def test_hst_10_an_ot_case_for_someone_in_a_bed_shows_as_their_theatre_step(self):
        owner, o, t, a, p, link = self.linked(['steps'])
        self.as_user(t['ot'])
        c = self.call('select public.hos_ot_book(%s, %s, %s, %s, %s)', a, ist_today(), 'OT 1', 'Dr Desai',
                      'Hip fixation')
        self.call('select public.hos_ot_case_state(%s, %s)', c, 'in_theatre')
        steps = self.stays(p)[0]['steps']
        self.assertEqual([x['state'] for x in steps['theatre']], ['in_theatre'])
        self.assertNotIn('procedure', steps['theatre'][0], 'the step, never the clinical detail')
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_ot_book(%s, %s, %s, %s, %s)', a, ist_today(), 'OT 1', 'Dr Desai',
                                  'Hip fixation'), 'not_your_part')

    # ---- HST-11 · who looked ----------------------------------------------------------------------------------------
    def test_hst_11_who_in_the_hospital_opened_the_stay_is_shown_to_its_patient(self):
        owner, o, t, a, p, link = self.linked(['steps'])
        self.as_user(t['doctor'])
        self.call('select public.hos_admission(%s)', a)
        looked = self.stays(p)[0]['looked']
        self.assertTrue(any(x['name'] == 'Dr Asha Rao' and x['role'] == 'doctor' for x in looked), looked)

    # ---- HST-12 · fam ----------------------------------------------------------------------------------------------
    def test_hst_12_fam_sees_the_steps_only_when_both_in_hospital_and_the_steps_are_shared(self):
        owner, o, t, a = self.staffed()
        priya = self.patient()
        self.as_user(priya)
        code = self.call('select public.fam_invite(%s, %s)', 'Mummy', 'mother')['code']
        mummy = self.patient()
        self.as_user(mummy)
        self.call('select public.fam_join(%s, %s::text[])', code, ['okay'])
        self.stay_link(mummy, self.stay_code(t['reception'], a), ['bill'])
        self.as_user(priya)
        link = self.call('select public.my_fam()')['i_look_out_for'][0]['id']
        self.assertIsNone(self.call('select public.fam_member(%s)', link)['hospital'], 'not shared')
        self.as_user(mummy)
        fam_link = self.call('select public.my_fam()')['look_out_for_me'][0]['id']
        self.call('select public.fam_set_shares(%s, %s::text[])', fam_link, ['okay', 'hospital'])
        self.as_user(priya)
        self.assertEqual(self.call('select public.fam_member(%s)', link)['hospital'], [],
                         'the stay shares no steps, so fam sees none')
        self.as_user(mummy)
        stay = self.stays(mummy)[0]['id']
        self.call('select public.stay_shares(%s, %s::text[])', stay, ['steps'])
        self.as_user(priya)
        h = self.call('select public.fam_member(%s)', link)['hospital']
        self.assertEqual((h[0]['hospital'], h[0]['status']), ('Sabarmati Care Hospital', 'admitted'))
        self.assertNotIn('bill', h[0])
        self.as_owner()
        self.assertEqual(self.one("select count(*) from public.access_log where what = 'hospital'"), 2)

    # ---- HST-13 · what goes with an account -------------------------------------------------------------------------
    def test_hst_13_the_link_goes_with_the_patient_s_account_the_hospital_keeps_its_record(self):
        owner, o, t, a, p, link = self.linked(['steps'])
        self.as_user(t['reception'])
        f = self.call('select public.hos_form_send(%s, %s, %s)', a, 'X-ray consent',
                      'I agree to an X-ray of my right hip, the risks explained to me.')
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.assertEqual(self.one('select count(*) from public.hos_stay_links where id = %s', link), 0)
        self.assertEqual(self.one('select count(*) from public.hos_forms where id = %s', f), 1)
        self.assertEqual(self.one('select count(*) from public.hos_admissions where id = %s', a), 1)

    def test_hst_14_signed_out_nothing_opens(self):
        owner, o, t, a = self.staffed()
        c = self.stay_code(t['reception'], a)
        self.as_anon()
        for sql, args in [('select public.stay_preview(%s)', (c,)), ('select public.my_stays()', ()),
                          ('select public.hos_stay_work(%s)', (o,))]:
            self.assertIn('permission denied', self.err(sql, *args))
