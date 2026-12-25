"""ApneDoctors OS's core on the server (deep 15; HOS-01 … HOS-12): a hospital's team by phone with one role each,
wards and beds, admissions with what holds each one going home (cleared only by whose it is), vitals with NEWS2 as
published, enquiries on the hospital's clock, attendance by the desk code, and who looked, kept for good.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime

from test_lab_orders import LabOrders
from test_partners import ist_today

HOSPITAL = {'name': 'Sabarmati Care Hospital', 'city': 'Ahmedabad', 'registration_number': 'GJ/AHD/CEA/2019/118',
            'contact_person': 'Nikhil Shah'}


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(HospitalOs):
        if name.startswith('test_hos_'):
            suite.addTest(HospitalOs(name))
    return suite


class HospitalOs(LabOrders):
    # ---- helpers -------------------------------------------------------------------------------
    def hospital(self):
        owner = self.apply('hospital', HOSPITAL)
        return owner, self.org(owner)

    def board(self, u, o):
        self.as_user(u)
        return self.call('select public.hos_board(%s)', o)

    def ward_bed(self, owner, o, ward='Ward 2', bed='2-01'):
        self.as_user(owner)
        w = self.call('select public.hos_ward_save(%s, %s)', o, ward)
        return w, self.call('select public.hos_bed_add(%s, %s)', w, bed)

    def admit(self, u, bed, payer='Self', days=0, name='Kamla Devi', age=67):
        self.as_user(u)
        return self.call('select public.hos_admit(%s, %s, %s, %s, %s, %s, %s, %s)', bed, name, age,
                         'Watch after a fall, as Dr Rao wrote', 'Dr Asha Rao', 'Medicine', payer,
                         ist_today() + datetime.timedelta(days=days))

    def vitals(self, u, a, resp=16, spo2=97, oxygen=False, sbp=124, pulse=78, temp=36.8, avpu='alert'):
        self.as_user(u)
        return self.call('select public.hos_vitals_add(%s, %s, %s, %s, %s, %s, %s::numeric, %s)', a, resp, spo2, oxygen, sbp,
                         pulse, temp, avpu)

    def clear(self, u, a, b):
        self.as_user(u)
        return self.err('select public.hos_blocker_clear(%s, %s)', a, b)

    # ---- HOS-01 · the team ---------------------------------------------------------------------------
    def test_hos_01_a_hospital_takes_its_roles_by_phone_and_the_owner_is_its_admin(self):
        owner, o = self.hospital()
        nurse = self.member(owner, o, 'nurse', 'Sunita')
        self.member(owner, o, 'reception', 'Pooja')
        self.as_user(owner)
        self.assertEqual(self.err('select public.org_invite(%s, %s, %s, %s)', o, '9876500011', 'X', 'pharmacist'),
                         'role_unknown')
        b = self.board(owner, o)
        self.assertEqual((b['role'], b['name']), ('admin', 'Sabarmati Care Hospital'))
        self.assertRegex(b['desk_code'], r'^[A-HJ-NP-Z2-9]{6}$')
        self.assertIsNone(self.board(nurse, o)['desk_code'], 'only the desk and the admin see the code')
        # another kind of partner has no hospital part
        ph = self.apply()
        self.as_user(ph)
        self.assertEqual(self.err('select public.hos_board(%s)', self.org(ph)), 'not_your_part')
        stranger = self.person('Ravi')
        self.as_user(stranger)
        self.assertEqual(self.err('select public.hos_board(%s)', o), 'not_in_org')

    # ---- HOS-02 · wards and beds ---------------------------------------------------------------------
    def test_hos_02_the_admin_adds_wards_and_beds_nobody_else(self):
        owner, o = self.hospital()
        nurse = self.member(owner, o, 'nurse', 'Sunita')
        w, b = self.ward_bed(owner, o)
        self.as_user(owner)
        self.assertEqual(self.err('select public.hos_ward_save(%s, %s)', o, 'ward 2'), 'ward_exists')
        self.assertEqual(self.err('select public.hos_bed_add(%s, %s)', w, '2-01'), 'bed_exists')
        self.as_user(nurse)
        self.assertEqual(self.err('select public.hos_ward_save(%s, %s)', o, 'ICU'), 'not_your_part')
        wards = self.board(nurse, o)['wards']
        self.assertEqual([(x['name'], [(y['label'], y['state']) for y in x['beds']]) for x in wards],
                         [('Ward 2', [('2-01', 'free')])])

    # ---- HOS-03 · admitting ---------------------------------------------------------------------------
    def test_hos_03_admitted_to_a_free_bed_by_the_desk_with_blockers_open(self):
        owner, o = self.hospital()
        desk = self.member(owner, o, 'reception', 'Pooja')
        lab = self.member(owner, o, 'lab', 'Imran')
        _, bed = self.ward_bed(owner, o)
        self.as_user(lab)
        self.assertEqual(self.err('select public.hos_admit(%s, %s, %s, %s, %s, %s, %s, %s)', bed, 'Kamla Devi', 67,
                                  'Fall', 'Dr Asha Rao', None, 'Self', ist_today()), 'not_your_part')
        a = self.admit(desk, bed)
        self.as_user(desk)
        self.assertEqual(self.err('select public.hos_admit(%s, %s, %s, %s, %s, %s, %s, %s)', bed, 'Ravi', 40, 'Fever',
                                  'Dr Asha Rao', None, 'Self', ist_today()), 'bed_taken')
        adm = self.board(owner, o)['admissions'][0]
        self.assertEqual([x['blocker'] for x in adm['blockers']], ['summary', 'medicines', 'bill', 'transport'],
                         'no insurer, so no insurer’s approval')
        self.assertEqual(adm['bed'], '2-01')
        # an insurer pays: its approval holds too
        _, bed2 = self.ward_bed(owner, o, 'Ward 3', '3-04')
        a2 = self.admit(desk, bed2, payer='Star Health', name='Mohan Lal')
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.hos_blockers where admission_id = %s', a2), 5)
        self.assertEqual(self.one('select state from public.hos_beds where id = %s', bed), 'occupied')
        self.assertIsNotNone(a)

    # ---- HOS-04 · each role its own part ----------------------------------------------------------------
    def test_hos_04_why_and_vitals_only_for_doctors_nurses_emergency_and_the_admin(self):
        owner, o = self.hospital()
        desk = self.member(owner, o, 'reception', 'Pooja')
        billing = self.member(owner, o, 'billing', 'Kiran')
        nurse = self.member(owner, o, 'nurse', 'Sunita')
        lab = self.member(owner, o, 'lab', 'Imran')
        _, bed = self.ward_bed(owner, o)
        a = self.admit(desk, bed)
        self.vitals(nurse, a)
        b = self.board(billing, o)['admissions'][0]
        self.assertEqual((b['reason'], b['news2']), (None, None))
        n = self.board(nurse, o)['admissions'][0]
        self.assertEqual(n['reason'], 'Watch after a fall, as Dr Rao wrote')
        self.assertEqual(n['news2']['score'], 0)
        # HOS-13: the latest vitals exactly as taken, beside their score
        self.assertEqual((n['news2']['resp'], n['news2']['spo2'], n['news2']['systolic'], n['news2']['pulse'],
                          float(n['news2']['temp']), n['news2']['avpu'], n['news2']['by']),
                         (16, 97, 124, 78, 36.8, 'alert', 'Sunita'))
        self.assertEqual(self.board(lab, o)['admissions'], [], 'the lab sees no ward list')
        self.as_user(lab)
        self.assertEqual(self.err('select public.hos_admission(%s)', a), 'not_your_part')

    # ---- HOS-05 · NEWS2 as published --------------------------------------------------------------------
    def test_hos_05_news2_as_published_the_score_never_decides(self):
        owner, o = self.hospital()
        desk = self.member(owner, o, 'reception', 'Pooja')
        nurse = self.member(owner, o, 'nurse', 'Sunita')
        _, bed = self.ward_bed(owner, o)
        a = self.admit(desk, bed)
        # RCP 2017, scale 1: resp 25 (3) + SpO2 92 (2) + oxygen (2) + SBP 100 (2) + pulse 112 (2) + alert + 38.5 (1)
        v = self.vitals(nurse, a, resp=25, spo2=92, oxygen=True, sbp=100, pulse=112, temp=38.5)
        self.assertEqual((v['score'], v['any_three'], v['band']), (12, True, 'high'))
        v = self.vitals(nurse, a, resp=18, spo2=96, sbp=130, pulse=80, temp=37, avpu='confused')
        self.assertEqual((v['score'], v['band']), (3, 'low_medium'), 'a 3 in one part')
        v = self.vitals(nurse, a, resp=21, spo2=95, sbp=105, pulse=95, temp=36.5)
        self.assertEqual((v['score'], v['band']), (5, 'medium'))
        self.as_user(nurse)
        self.assertEqual(self.err('select public.hos_vitals_add(%s, %s, %s, %s, %s, %s, %s::numeric, %s)', a, 16, 120, False,
                                  120, 80, 37, 'alert'), 'field_invalid', 'an SpO2 over 100 is refused')
        self.assertEqual(self.err('select public.hos_vitals_add(%s, %s, %s, %s, %s, %s, %s::numeric, %s)', a, 16, 97, False,
                                  120, 80, 37, 'sleepy'), 'field_invalid')
        alerts = [x for x in self.board(nurse, o)['alerts'] if x['kind'] == 'news2']
        self.assertEqual([(x['patient'], x['score'], x['band']) for x in alerts], [('Kamla Devi', 5, 'medium')],
                         'the latest reading, not the worst')
        self.assertEqual([x for x in self.board(desk, o)['alerts'] if x['kind'] == 'news2'], [])

    # ---- HOS-06 · whose a blocker is ---------------------------------------------------------------------
    def test_hos_06_each_blocker_cleared_only_by_whose_it_is_once(self):
        owner, o = self.hospital()
        desk = self.member(owner, o, 'reception', 'Pooja')
        doctor = self.member(owner, o, 'doctor', 'Asha')
        pharmacy = self.member(owner, o, 'pharmacy', 'Hetal')
        billing = self.member(owner, o, 'billing', 'Kiran')
        _, bed = self.ward_bed(owner, o)
        a = self.admit(desk, bed)
        self.assertEqual(self.clear(billing, a, 'summary'), 'not_your_part')
        self.assertIsNone(self.clear(doctor, a, 'summary'))
        self.assertEqual(self.clear(doctor, a, 'summary'), 'already_cleared')
        self.assertEqual(self.clear(billing, a, 'insurance'), 'not_your_part')
        self.assertEqual(self.clear(owner, a, 'insurance'), 'not_found', 'no insurer, no insurer’s approval')
        self.assertIsNone(self.clear(pharmacy, a, 'medicines'))
        adm = self.board(owner, o)['admissions'][0]
        self.assertEqual([(x['blocker'], x['cleared_by']) for x in adm['blockers']],
                         [('summary', 'Asha'), ('medicines', 'Hetal'), ('bill', None), ('transport', None)])

    # ---- HOS-07 · discharge ---------------------------------------------------------------------------------
    def test_hos_07_discharge_only_once_nothing_holds_it_then_the_bed_is_cleaned_before_anyone_else(self):
        owner, o = self.hospital()
        desk = self.member(owner, o, 'reception', 'Pooja')
        doctor = self.member(owner, o, 'doctor', 'Asha')
        nurse = self.member(owner, o, 'nurse', 'Sunita')
        _, bed = self.ward_bed(owner, o)
        a = self.admit(desk, bed)
        self.as_user(doctor)
        self.assertEqual(self.err('select public.hos_discharge(%s)', a), 'still_held')
        for blk in ('summary', 'medicines', 'bill', 'transport'):
            self.assertIsNone(self.clear(owner, a, blk))
        self.as_user(nurse)
        self.assertEqual(self.err('select public.hos_discharge(%s)', a), 'not_your_part')
        self.as_user(doctor)
        self.assertIsNone(self.err('select public.hos_discharge(%s)', a))
        self.as_owner()
        self.assertEqual(self.one('select state from public.hos_beds where id = %s', bed), 'cleaning')
        self.as_user(desk)
        self.assertEqual(self.err('select public.hos_admit(%s, %s, %s, %s, %s, %s, %s, %s)', bed, 'Ravi', 40, 'Fever',
                                  'Dr Asha Rao', None, 'Self', ist_today()), 'bed_taken')
        self.as_user(nurse)
        self.assertIsNone(self.err('select public.hos_bed_state(%s, %s)', bed, 'free'))
        self.assertEqual(self.err('select public.hos_bed_state(%s, %s)', bed, 'blocked'), 'not_your_part')
        self.assertEqual(self.board(owner, o)['admissions'], [])

    # ---- HOS-08 · held past noon -----------------------------------------------------------------------------
    def test_hos_08_going_home_yesterday_and_still_held_goes_to_each_blocker_s_owner(self):
        owner, o = self.hospital()
        desk = self.member(owner, o, 'reception', 'Pooja')
        billing = self.member(owner, o, 'billing', 'Kiran')
        _, bed = self.ward_bed(owner, o)
        a = self.admit(desk, bed, days=1)
        self.as_owner()
        self.q("update public.hos_admissions set expected_home = %s where id = %s",
               ist_today() - datetime.timedelta(days=1), a)
        held = [x['blocker'] for x in self.board(billing, o)['alerts'] if x['kind'] == 'held']
        self.assertEqual(held, ['bill'])
        held = sorted(x['blocker'] for x in self.board(owner, o)['alerts'] if x['kind'] == 'held')
        self.assertEqual(held, ['bill', 'medicines', 'summary', 'transport'])

    # ---- HOS-09 · who looked ------------------------------------------------------------------------------------
    def test_hos_09_every_open_is_kept_for_the_admin_and_never_changed(self):
        owner, o = self.hospital()
        desk = self.member(owner, o, 'reception', 'Pooja')
        nurse = self.member(owner, o, 'nurse', 'Sunita')
        _, bed = self.ward_bed(owner, o)
        a = self.admit(desk, bed)
        self.as_user(nurse)
        opened = self.call('select public.hos_admission(%s)', a)
        self.assertEqual(opened['name'], 'Kamla Devi')
        self.as_user(desk)
        self.call('select public.hos_admission(%s)', a)
        self.as_user(nurse)
        self.assertEqual(self.err('select public.hos_audit_list(%s)', o), 'not_your_part')
        self.as_user(owner)
        log = self.call('select public.hos_audit_list(%s)', o)
        self.assertEqual([(x['who'], x['role'], x['patient'], x['what']) for x in log],
                         [('Pooja', 'reception', 'Kamla Devi', 'opened'), ('Sunita', 'nurse', 'Kamla Devi', 'opened')])
        self.as_owner()
        self.assertTrue(self.denied('update public.hos_audit set what = %s', 'x'))
        self.assertTrue(self.denied('delete from public.hos_audit'))

    # ---- HOS-10 · enquiries --------------------------------------------------------------------------------------
    def test_hos_10_enquiries_oldest_first_on_the_hospital_s_clock(self):
        owner, o = self.hospital()
        desk = self.member(owner, o, 'reception', 'Pooja')
        nurse = self.member(owner, o, 'nurse', 'Sunita')
        self.as_user(desk)
        e1 = self.call('select public.hos_enquiry_add(%s, %s, %s, %s, %s)', o, 'Ritu', 'call',
                       'Is there a knee doctor on Saturday?', 'Orthopaedics')
        e2 = self.call('select public.hos_enquiry_add(%s, %s, %s, %s, %s)', o, 'Arjun', 'whatsapp',
                       'Cost of a scan?', None)
        self.assertEqual(self.err('select public.hos_enquiry_add(%s, %s, %s, %s, %s)', o, 'X', 'fax', 'Hello', None),
                         'field_invalid')
        self.as_user(nurse)
        self.assertEqual(self.err('select public.hos_enquiry_add(%s, %s, %s, %s, %s)', o, 'X', 'call', 'Hello', None),
                         'not_your_part')
        self.assertEqual(self.board(nurse, o)['enquiries'], [])
        self.as_owner()
        self.q("update public.hos_enquiries set asked_at = now() - interval '2 hours', due_at = now() - interval '90 minutes' where id = %s", e1)
        alerts = [x['name'] for x in self.board(desk, o)['alerts'] if x['kind'] == 'enquiry']
        self.assertEqual(alerts, ['Ritu'])
        self.as_user(desk)
        self.assertIsNone(self.err('select public.hos_enquiry_reply(%s, %s, %s)', e1, 'booked', None))
        self.assertEqual(self.err('select public.hos_enquiry_reply(%s, %s, %s)', e2, 'open', None), 'field_invalid')
        es = self.board(desk, o)['enquiries']
        self.assertEqual([(x['name'], x['state'], x['replied_by']) for x in es],
                         [('Arjun', 'open', None), ('Ritu', 'booked', 'Pooja')])

    # ---- HOS-11 · attendance --------------------------------------------------------------------------------------
    def test_hos_11_attendance_by_the_desk_code_typed_any_way_once_a_shift(self):
        owner, o = self.hospital()
        nurse = self.member(owner, o, 'nurse', 'Sunita')
        code = self.board(owner, o)['desk_code']
        self.as_user(nurse)
        typed = code[:3].lower() + '-' + code[3:]
        first = self.call('select public.hos_attend(%s)', typed)
        self.assertFalse(first['again'])
        self.assertTrue(self.call('select public.hos_attend(%s)', code)['again'])
        self.assertEqual(self.err('select public.hos_attend(%s)', 'ZZZZZZ'), 'code_wrong')
        stranger = self.person('Ravi')
        self.as_user(stranger)
        self.assertEqual(self.err('select public.hos_attend(%s)', code), 'not_in_org')
        self.assertEqual([(x['name'], x['role']) for x in self.board(nurse, o)['attendance']], [('Sunita', 'nurse')])
        self.assertEqual(len(self.board(owner, o)['attendance']), 1)

    # ---- HOS-12 · what goes with the account ------------------------------------------------------------------------
    def test_hos_12_everything_goes_with_the_hospital_when_its_owner_s_account_goes(self):
        owner, o = self.hospital()
        desk = self.member(owner, o, 'reception', 'Pooja')
        nurse = self.member(owner, o, 'nurse', 'Sunita')
        _, bed = self.ward_bed(owner, o)
        a = self.admit(desk, bed)
        self.vitals(nurse, a)
        self.as_user(nurse)
        self.call('select public.hos_admission(%s)', a)
        self.as_owner()
        self.q('delete from auth.users where id = %s', owner)
        for t in ('hos_settings', 'hos_wards', 'hos_beds', 'hos_admissions', 'hos_vitals', 'hos_audit',
                  'hos_blockers'):
            self.assertEqual(self.one(f'select count(*) from public.{t}'), 0, t)
