"""Home care end to end (deep 14: HC1 shifts, HC2 the visit note; HC-01 … HC-10): an agency's own services and its
nurses (what each does, her registration as printed, roughly where she starts); a patient asks the one agency they
choose for a service in a window at their address, a woman nurse if they want one, with what their doctor wrote if
they say so; the rules propose a nurse (her service, a woman when asked, free then, nearest, fewest visits) and the
coordinator confirms; a nurse sees only her own visits; the patient's code at the door; her note in her words, signed
with her registration, then seen by the patient; the counter never reads a note; everything goes with the account.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json

from test_partners import ist_today
from test_lab_orders import LabOrders
from test_pharmacy_orders import ORS

AGENCY = {'agency_name': 'CareNest Home Nursing', 'city': 'Ahmedabad', 'establishment_registration': 'GJ/CE/2291'}
NURSING = {'name': 'Nursing visit', 'also': ['Nurse at home'], 'minutes': 60, 'price_paise': 80000}
DRESSING = {'name': 'Wound dressing', 'also': ['Dressing'], 'minutes': 30, 'price_paise': 50000}
HOME = {'address': '12, Shanti Kunj, Satellite Road, Ahmedabad', 'pincode': '380015'}
# Satellite, Ahmedabad; and two starting points about 2 km and 12 km away
NEAR = (23.03, 72.53)
CLOSE = (23.04, 72.55)
FAR = (23.12, 72.58)


def day_after(n=1):
    return (ist_today() + datetime.timedelta(days=n)).isoformat()


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(HomeCare):
        if name.startswith('test_hc_'):
            suite.addTest(HomeCare(name))
    return suite


class HomeCare(LabOrders):
    # ---- helpers -------------------------------------------------------------------------------
    def agency(self, name='CareNest Home Nursing', services=(NURSING, DRESSING), owner=None):
        owner = self.apply('homecare', {**AGENCY, 'agency_name': name}, owner=owner)
        o = self.org(owner)
        for s in services:
            self.as_user(owner)
            self.call('select public.homecare_service_save(%s, null, %s)', o, json.dumps(s))
        return owner, o

    def service(self, u, o, name):
        self.as_user(u)
        return next(s['id'] for s in self.call('select public.homecare_setup(%s)', o)['services'] if s['name'] == name)

    def nurse(self, owner, o, first, woman=True, base=None, services=('Nursing visit', 'Wound dressing'),
              registration='GNC 55120'):
        u = self.new_user(self.phone())
        self.basics(u, *self.years_ago(30), first=first, gender='woman' if woman else 'man')
        self.join(u, self.invite(owner, o, self.phone_of(u)[2:], f'{first} Patel', 'nurse')['code'])
        staff = {'services': [self.service(owner, o, s) for s in services], 'registration': registration}
        if base:
            staff['base_lat'], staff['base_lng'] = base
        self.as_user(owner)
        self.call('select public.homecare_staff_save(%s, %s, %s)', o, u, json.dumps(staff))
        return u

    def ask(self, p, service, day=None, slot='09-11', woman=False, words=None, rx=None, area=NEAR, home=HOME):
        self.as_user(p)
        return self.call('select public.homecare_request(%s, %s, %s, %s, %s, %s::numeric, %s::numeric, %s, %s, %s)', service,
                         day or day_after(), slot, home['address'], home['pincode'],
                         area[0] if area else None, area[1] if area else None, woman, words, rx)['id']

    def ask_word(self, p, service, day=None, slot='09-11', woman=False, words=None, rx=None, area=NEAR, home=HOME):
        self.as_user(p)
        return self.err('select public.homecare_request(%s, %s, %s, %s, %s, %s::numeric, %s::numeric, %s, %s, %s)', service,
                        day or day_after(), slot, home['address'], home['pincode'],
                        area[0] if area else None, area[1] if area else None, woman, words, rx)

    def day(self, u, o, d=None):
        self.as_user(u)
        return self.call('select public.org_homecare_day(%s, %s)', o, d or day_after())

    def visit(self, u, v):
        self.as_user(u)
        return self.call('select public.homecare_visit(%s)', v)

    def assign(self, u, v, nurse):
        self.as_user(u)
        return self.err('select public.homecare_assign(%s, %s)', v, nurse)

    def step(self, u, v, step, code=None):
        self.as_user(u)
        return self.call('select public.homecare_step(%s, %s, %s)', v, step, code)

    def note(self, u, v, note):
        self.as_user(u)
        return self.err('select public.homecare_note_save(%s, %s)', v, json.dumps(note))

    def mine(self, p):
        self.as_user(p)
        return self.call('select public.my_homecare()')

    def rx_with_advice(self, advice=('Dress the wound daily', 'Keep it dry'), patient=None):
        doc_user, d = self.doctor()
        p = patient or self.patient()
        v = self.today_visit(p, d, 3, status='booked', minutes_ago=5)
        for to in ('called', 'in_room'):
            self.as_user(doc_user)
            self.call('select public.advance_visit(%s, %s)', v, to)
        self.as_user(doc_user)
        rx = self.call('select public.pad_open(%s)', v)['id']
        self.as_user(doc_user)
        self.call('select public.pad_save_item(%s, %s)', rx, json.dumps(ORS))
        self.as_user(doc_user)
        self.call('select public.pad_save_rest(%s, %s, %s, null, %s, null)', rx, list(advice), [], [])
        self.as_user(doc_user)
        self.call('select public.pad_sign(%s)', rx)
        return p, rx

    def placed(self, owner, o, nurse, p=None, **kw):
        """A visit asked for and confirmed with `nurse`; returns (patient, visit, code)."""
        p = p or self.patient()
        v = self.ask(p, self.service(owner, o, 'Nursing visit'), **kw)
        self.assertIsNone(self.assign(owner, v, nurse))
        return p, v, self.mine(p)[0]['code']

    # ---- HC-01 · agencies ------------------------------------------------------------------------
    def test_hc_01_agencies_by_name_with_their_services_never_by_who_pays(self):
        owner, o = self.agency()
        self.nurse(owner, o, 'Meena')
        self.agency('Arogya Care at Home', services=({**NURSING, 'price_paise': 60000},))
        self.agency('Empty Agency', services=())
        p = self.patient()
        self.as_user(p)
        got = self.call('select public.homecare_agencies(null)')
        self.assertEqual([(a['name'], a['woman_nurse'], [s['name'] for s in a['services']]) for a in got],
                         [('Arogya Care at Home', False, ['Nursing visit']),
                          ('CareNest Home Nursing', True, ['Nursing visit', 'Wound dressing'])])
        self.as_user(p)
        self.assertEqual([a['name'] for a in self.call('select public.homecare_agencies(%s)', 'dressing')],
                         ['CareNest Home Nursing'])
        self.as_role('anon')
        self.assertTrue(self.denied('select public.homecare_agencies(null)'))

    # ---- HC-02 · asking for a visit --------------------------------------------------------------
    def test_hc_02_a_visit_is_asked_for_in_a_window_at_an_address_with_the_doctor_s_words_only_if_chosen(self):
        owner, o = self.agency()
        dressing = self.service(owner, o, 'Wound dressing')
        p, rx = self.rx_with_advice()
        v = self.ask(p, dressing, words='The dressing on my knee', rx=rx, area=(23.0349, 72.5291))
        got = self.mine(p)[0]
        self.assertEqual((got['id'], got['agency'], got['name'], got['status'], got['words'], got['rx_lines'],
                          got['price_paise'], got['code']),
                         (v, 'CareNest Home Nursing', 'Wound dressing', 'requested', 'The dressing on my knee',
                          ['Dress the wound daily', 'Keep it dry'], 50000, None))
        self.as_owner()
        self.assertEqual(self.one('select (lat, lng)::text from public.homecare_visits where id = %s', v),
                         '(23.03,72.53)')   # about 1 km, never the exact spot
        self.assertEqual(self.ask_word(p, dressing, rx=rx), 'already_requested')
        self.assertEqual(self.ask_word(p, dressing, slot='11-12'), 'field_invalid')
        self.assertEqual(self.ask_word(p, dressing, day=day_after(15)), 'field_invalid')
        self.assertEqual(self.ask_word(p, dressing, day=day_after(-1)), 'slot_past')
        self.assertEqual(self.ask_word(p, dressing, slot='11-13', home={'address': 'Here', 'pincode': '380015'}),
                         'field_invalid')
        self.assertEqual(self.ask_word(p, dressing, slot='11-13', home={**HOME, 'pincode': '080015'}), 'field_invalid')
        self.assertEqual(self.ask_word(p, dressing, slot='11-13', area=(51.5, -0.1)), 'field_invalid')
        stranger = self.patient()
        self.assertEqual(self.ask_word(stranger, dressing, rx=rx), 'not_found')
        no_yes = self.adult()
        self.assertEqual(self.ask_word(no_yes, dressing), 'consent_needed')
        self.as_user(owner)
        self.call('select public.homecare_service_save(%s, %s, %s)', o, dressing, json.dumps({**DRESSING, 'active': False}))
        self.assertEqual(self.ask_word(stranger, dressing), 'agency_unavailable')

    # ---- HC-03 · the proposal --------------------------------------------------------------------
    def test_hc_03_the_rules_propose_her_service_a_woman_when_asked_free_then_and_nearest(self):
        owner, o = self.agency()
        far = self.nurse(owner, o, 'Kavita', base=FAR)
        close_man = self.nurse(owner, o, 'Rohit', woman=False, base=CLOSE)
        dressing_only = self.nurse(owner, o, 'Sunita', base=NEAR, services=('Wound dressing',))
        nursing = self.service(owner, o, 'Nursing visit')
        p = self.patient()
        v1 = self.ask(p, nursing)
        v2 = self.ask(self.patient(), nursing, woman=True)
        rows = {r['id']: r for r in self.day(owner, o)['visits']}
        # nearest who does a nursing visit is Rohit; asked for a woman, it's Kavita, further away
        self.assertEqual((rows[v1]['proposal']['name'], rows[v1]['proposal']['km']), ('Rohit Patel', 2.3))
        self.assertEqual((rows[v2]['proposal']['name'], rows[v2]['proposal']['woman']), ('Kavita Patel', True))
        self.assertNotIn(dressing_only, [c['user_id'] for c in self.visit(owner, v1)['candidates']])
        # once Kavita is placed in that window, a woman is asked for and nobody's free: no proposal, said plainly
        self.assertIsNone(self.assign(owner, v2, far))
        v3 = self.ask(self.patient(), nursing, woman=True)
        self.assertIsNone({r['id']: r for r in self.day(owner, o)['visits']}[v3]['proposal'])
        self.assertEqual(self.visit(owner, v3)['candidates'], [])
        # the counter coordinates too, and sees the same
        counter = self.member(owner, o, 'counter', 'Meena')
        self.assertEqual({r['id']: r for r in self.day(counter, o)['visits']}[v1]['proposal']['user_id'], str(close_man))
        # a nurse sees only her own visits, and can't open anyone else's
        self.assertEqual([r['id'] for r in self.day(far, o)['visits']], [v2])
        self.assertEqual(self.day(far, o)['nurses'], [])
        self.as_user(far)
        self.assertEqual(self.err('select public.homecare_visit(%s)', v1), 'not_your_part')
        self.as_user(p)
        self.assertEqual(self.err('select public.org_homecare_day(%s, %s)', o, day_after()), 'not_in_org')

    # ---- HC-04 · placing a visit -----------------------------------------------------------------
    def test_hc_04_the_coordinator_places_a_visit_only_with_someone_who_can_take_it(self):
        owner, o = self.agency()
        meena = self.nurse(owner, o, 'Meena', base=CLOSE)
        rohit = self.nurse(owner, o, 'Rohit', woman=False, base=NEAR)
        dressing_only = self.nurse(owner, o, 'Sunita', services=('Wound dressing',))
        nursing = self.service(owner, o, 'Nursing visit')
        p = self.patient()
        v = self.ask(p, nursing, woman=True)
        self.assertEqual(self.assign(owner, v, rohit), 'woman_asked')
        self.assertEqual(self.assign(owner, v, dressing_only), 'not_her_service')
        self.assertEqual(self.assign(meena, v, meena), 'not_your_part')
        self.assertIsNone(self.assign(owner, v, meena))
        got = self.mine(p)[0]
        self.assertEqual((got['status'], got['nurse']), ('confirmed', 'Meena'))
        self.assertRegex(got['code'], r'^[A-HJ-NP-Z2-9]{6}$')
        other = self.ask(self.patient(), nursing)
        self.assertEqual(self.assign(owner, other, meena), 'nurse_busy')
        # given to someone else, the old code goes with her
        first = got['code']
        v2 = self.ask(self.patient(), nursing, slot='11-13')
        self.assertIsNone(self.assign(owner, v2, rohit))
        self.as_owner()
        before = self.one('select code from public.homecare_visits where id = %s', v2)
        self.assertIsNone(self.assign(owner, v2, meena))
        self.as_owner()
        self.assertNotEqual(self.one('select code from public.homecare_visits where id = %s', v2), before)
        self.assertEqual(self.mine(p)[0]['code'], first)

    # ---- HC-05 · the code at the door ------------------------------------------------------------
    def test_hc_05_the_nurse_types_the_patient_s_code_at_the_door_and_five_wrong_tries_lock_it(self):
        owner, o = self.agency()
        meena = self.nurse(owner, o, 'Meena')
        rohit = self.nurse(owner, o, 'Rohit', woman=False)
        p, v, code = self.placed(owner, o, meena)
        self.as_user(rohit)
        self.assertEqual(self.err('select public.homecare_step(%s, %s, %s)', v, 'on_way', None), 'not_your_part')
        self.assertEqual(self.step(meena, v, 'on_way')['status'], 'on_way')
        self.assertEqual(self.mine(p)[0]['status'], 'on_way')
        for left in (4, 3, 2, 1, 0):
            self.assertEqual(self.step(meena, v, 'arrived', 'WRONG1'), {'id': str(v), 'arrived': False,
                                                                         'tries_left': left})
        self.as_user(meena)
        self.assertEqual(self.err('select public.homecare_step(%s, %s, %s)', v, 'arrived', code), 'code_locked')
        self.assertTrue(self.mine(p)[0]['code_locked'])
        self.as_user(p)
        fresh = self.call('select public.homecare_new_code(%s)', v)['code']
        self.assertEqual(self.step(meena, v, 'arrived', fresh.lower()[:3] + '-' + fresh.lower()[3:])['status'],
                         'arrived')
        got = self.mine(p)[0]
        self.assertEqual((got['status'], got['code']), ('arrived', None))
        self.as_user(meena)
        self.assertEqual(self.err('select public.homecare_step(%s, %s, %s)', v, 'missed', None), 'too_late')

    # ---- HC-06 · the visit note --------------------------------------------------------------------
    def test_hc_06_her_note_in_her_words_signed_with_her_registration_then_the_patient_sees_it(self):
        owner, o = self.agency()
        meena = self.nurse(owner, o, 'Meena')
        unregistered = self.nurse(owner, o, 'Asha', registration=None)
        p, v, code = self.placed(owner, o, meena)
        good = {'bp_sys': 128, 'bp_dia': 82, 'pulse': 76, 'temp_c': 37.0, 'spo2': 97, 'sugar': 142,
                'sugar_when': 'after_food', 'care': 'Dressing changed on the left knee. Clean and dry.',
                'notes': 'She walked to the door herself.'}
        self.assertEqual(self.note(meena, v, good), 'not_arrived')
        self.step(meena, v, 'arrived', code)
        self.assertEqual(self.note(meena, v, {**good, 'bp_dia': None}), 'field_invalid')
        self.assertEqual(self.note(meena, v, {**good, 'bp_dia': 140}), 'field_invalid')
        self.assertEqual(self.note(meena, v, {**good, 'sugar_when': None}), 'field_invalid')
        self.assertEqual(self.note(meena, v, {**good, 'spo2': 140}), 'field_invalid')
        self.assertEqual(self.note(meena, v, {**good, 'care': None}), None)
        self.as_user(meena)
        self.assertEqual(self.err('select public.homecare_note_sign(%s)', v), 'care_needed')
        self.assertIsNone(self.note(meena, v, good))
        # the patient sees nothing until she signs
        self.assertIsNone(self.mine(p)[0]['note'])
        self.as_user(meena)
        self.call('select public.homecare_note_sign(%s)', v)
        got = self.mine(p)[0]
        self.assertEqual(got['status'], 'done')
        self.assertEqual({k: got['note'][k] for k in ('bp_sys', 'bp_dia', 'pulse', 'spo2', 'sugar', 'sugar_when',
                                                      'care', 'signer', 'signer_registration')},
                         {'bp_sys': 128, 'bp_dia': 82, 'pulse': 76, 'spo2': 97, 'sugar': 142,
                          'sugar_when': 'after_food', 'care': 'Dressing changed on the left knee. Clean and dry.',
                          'signer': 'Meena Patel', 'signer_registration': 'GNC 55120'})
        self.assertEqual(self.note(meena, v, good), 'not_arrived')
        # a nurse with no registration on file can't sign
        p2, v2, code2 = self.placed(owner, o, unregistered, slot='11-13')
        self.step(unregistered, v2, 'arrived', code2)
        self.assertIsNone(self.note(unregistered, v2, good))
        self.as_user(unregistered)
        self.assertEqual(self.err('select public.homecare_note_sign(%s)', v2), 'registration_needed')
        self.assertFalse(self.visit(unregistered, v2)['may_sign'])

    # ---- HC-07 · each role sees only its part --------------------------------------------------------
    def test_hc_07_the_counter_never_reads_a_note_or_the_doctor_s_lines(self):
        owner, o = self.agency()
        meena = self.nurse(owner, o, 'Meena')
        counter = self.member(owner, o, 'counter', 'Ravi')
        p, rx = self.rx_with_advice()
        v = self.ask(p, self.service(owner, o, 'Nursing visit'), rx=rx)
        seen = self.visit(counter, v)
        self.assertEqual((seen['rx_lines'], seen['rx_doctor']), ([], None))
        self.assertEqual(self.visit(owner, v)['rx_lines'], ['Dress the wound daily', 'Keep it dry'])
        self.assertIsNone(self.assign(counter, v, meena))
        code = self.mine(p)[0]['code']
        self.step(meena, v, 'arrived', code)
        self.note(meena, v, {'pulse': 80, 'care': 'Checked her pulse and dressing.'})
        self.assertEqual(self.visit(meena, v)['note']['care'], 'Checked her pulse and dressing.')
        self.assertIsNone(self.visit(owner, v)['note'])      # not signed yet
        self.as_user(meena)
        self.call('select public.homecare_note_sign(%s)', v)
        self.assertEqual(self.visit(owner, v)['note']['pulse'], 80)
        self.assertIsNone(self.visit(counter, v)['note'])
        self.as_role('anon')
        self.assertTrue(self.denied('select * from public.homecare_notes'))
        self.as_user(p)
        self.assertTrue(self.denied('select * from public.homecare_visits'))

    # ---- HC-08 · declined, cancelled, didn't happen -------------------------------------------------
    def test_hc_08_declined_with_a_reason_cancelled_before_she_leaves_and_missed_only_once_the_window_begins(self):
        owner, o = self.agency()
        meena = self.nurse(owner, o, 'Meena')
        nursing = self.service(owner, o, 'Nursing visit')
        p = self.patient()
        v = self.ask(p, nursing)
        self.as_user(owner)
        self.assertEqual(self.err('select public.homecare_decline(%s, %s)', v, ' '), 'reason_needed')
        self.as_user(owner)
        self.call('select public.homecare_decline(%s, %s)', v, 'We don\'t reach Satellite on Sundays.')
        got = self.mine(p)[0]
        self.assertEqual((got['status'], got['declined_reason']), ('declined', 'We don\'t reach Satellite on Sundays.'))
        p2, v2, _ = self.placed(owner, o, meena, slot='11-13')
        self.as_user(owner)
        self.assertEqual(self.err('select public.homecare_step(%s, %s, %s)', v2, 'missed', None), 'too_early')
        self.as_user(p2)
        self.assertEqual(self.call('select public.homecare_cancel(%s)', v2)['status'], 'cancelled')
        self.assertEqual(self.day(owner, o)['visits'][0]['id'], str(v))   # cancelled ones leave the day
        p3, v3, _ = self.placed(owner, o, meena, slot='13-15')
        self.step(meena, v3, 'on_way')
        self.as_user(p3)
        self.assertEqual(self.err('select public.homecare_cancel(%s)', v3), 'too_late')

    # ---- HC-09 · a nurse leaves ----------------------------------------------------------------------
    def test_hc_09_a_nurse_who_leaves_gives_back_the_visits_she_hadn_t_started(self):
        owner, o = self.agency()
        meena = self.nurse(owner, o, 'Meena')
        p, v, _ = self.placed(owner, o, meena)
        self.as_owner()
        self.q('delete from public.org_members where org_id = %s and user_id = %s', o, meena)
        got = self.mine(p)[0]
        self.assertEqual((got['status'], got['nurse'], got['code']), ('requested', None, None))

    # ---- HC-10 · it goes with the account ------------------------------------------------------------
    def test_hc_10_visits_and_notes_go_with_the_patient_s_account_and_the_agency_with_its_owner_s(self):
        owner, o = self.agency()
        meena = self.nurse(owner, o, 'Meena')
        p, v, code = self.placed(owner, o, meena)
        self.step(meena, v, 'arrived', code)
        self.note(meena, v, {'pulse': 80, 'care': 'Checked her pulse.'})
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.assertEqual(self.one('select count(*) from public.homecare_visits where id = %s', v), 0)
        self.assertEqual(self.one('select count(*) from public.homecare_notes where visit_id = %s', v), 0)
        self.q('delete from auth.users where id = %s', owner)
        self.assertEqual(self.one('select count(*) from public.homecare_services where org_id = %s', o), 0)
        self.assertEqual(self.one('select count(*) from public.homecare_staff where org_id = %s', o), 0)
