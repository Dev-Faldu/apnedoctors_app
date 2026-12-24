"""Imaging end to end (deep 14: I1, I2, I3; deep 06: a scan booked from the doctor's prescription; IM-01 … IM-10): a
scan centre's own rooms and studies in its own words; a patient books the scan their doctor wrote at the one centre
they choose, in a free slot; an ultrasound in pregnancy needs her declaration and fills Form F ahead; the radiologist (a
verified doctor in the team) signs Form F and the report; the baby's sex is never recorded; images stay at the centre,
the report carries its viewer link; the patient sees the report with the doctor's note or after 24 hours; Form F stays
with the centre when her account goes.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json

from test_partners import ist_today
from test_lab_orders import LabOrders

CENTRE = {'centre_name': 'Clear Scan Centre', 'city': 'Ahmedabad', 'pcpndt_registration': 'GJ/PNDT/1188',
          'aerb_licence': 'AERB-55'}
EVERY_DAY = [1, 2, 3, 4, 5, 6, 7]
USG = {'kind': 'ultrasound', 'name': 'Ultrasound abdomen', 'also': ['USG abdomen'], 'minutes': 20,
       'price_paise': 90000, 'prep': 'Come with a full bladder. Nothing to eat for 6 hours.'}
OBS = {'kind': 'ultrasound', 'name': 'Obstetric ultrasound', 'also': ['USG obstetric', 'Pregnancy scan'],
       'minutes': 30, 'price_paise': 120000}
CXR = {'kind': 'xray', 'name': 'Chest X-ray', 'also': ['X-ray chest', 'CXR'], 'minutes': 10, 'price_paise': 50000}


def day_after(n=1):
    return ist_today() + datetime.timedelta(days=n)


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(Imaging):
        if name.startswith('test_im_'):
            suite.addTest(Imaging(name))
    return suite


class Imaging(LabOrders):
    # ---- helpers -------------------------------------------------------------------------------
    def centre(self, name='Clear Scan Centre', studies=(USG, OBS, CXR), radiologist=True):
        owner = self.apply('imaging', {**CENTRE, 'centre_name': name})
        o = self.org(owner)
        for room in ({'kind': 'ultrasound', 'name': 'USG 1', 'days': EVERY_DAY, 'opens': '08:00', 'closes': '20:00'},
                     {'kind': 'xray', 'name': 'X-ray 1', 'days': EVERY_DAY, 'opens': '08:00', 'closes': '20:00'}):
            self.as_user(owner)
            self.call('select public.imaging_room_save(%s, null, %s)', o, json.dumps(room))
        for s in studies:
            self.as_user(owner)
            self.call('select public.imaging_study_save(%s, null, %s)', o, json.dumps(s))
        self.rad = None
        if radiologist:
            self.rad, _ = self.doctor('Kavya Desai', practice=None, hours=None)
            self.as_owner()
            self.q('update auth.users set phone = %s where id = %s', self.phone(), self.rad)
            self.join(self.rad, self.invite(owner, o, self.phone_of(self.rad)[2:], 'Kavya Desai', 'radiologist')['code'])
        return owner, o

    def study(self, u, o, name):
        self.as_user(u)
        return next(s['id'] for s in self.call('select public.imaging_setup(%s)', o)['studies'] if s['name'] == name)

    def slots(self, p, study, day=None):
        self.as_user(p)
        return self.call('select public.imaging_slots(%s, %s)', study, (day or day_after()).isoformat())

    def book(self, p, rx, written, study, slot=None, pregnant=None, declared=False):
        slot = slot or self.slots(p, study)[0]
        self.as_user(p)
        return self.call('select public.imaging_book(%s, %s, %s, %s, %s, %s, %s)', rx, written, study,
                         slot['room_id'], slot['starts_at'], pregnant, declared)['id']

    def book_word(self, p, rx, written, study, slot=None, pregnant=None, declared=False):
        slot = slot or self.slots(p, study)[0]
        self.as_user(p)
        return self.err('select public.imaging_book(%s, %s, %s, %s, %s, %s, %s)', rx, written, study, slot['room_id'],
                        slot['starts_at'], pregnant, declared)

    def mine(self, p):
        self.as_user(p)
        return self.call('select public.my_imaging()')

    def booking(self, u, b):
        self.as_user(u)
        return self.call('select public.imaging_booking(%s)', b)

    def step(self, u, b, step):
        self.as_user(u)
        return self.err('select public.imaging_step(%s, %s)', b, step)

    def report(self, u, b, findings='Liver, gall bladder and kidneys normal in size and echotexture.',
               impression='No abnormality seen.', url='https://pacs.clearscan.in/view/1.2.840.1', uid='1.2.840.1'):
        self.as_user(u)
        return self.err('select public.imaging_report_save(%s, %s, %s, %s, %s)', b, findings, impression, url, uid)

    def sign(self, u, b):
        self.as_user(u)
        return self.err('select public.imaging_sign(%s)', b)

    def scanned(self, owner, b):
        self.assertIsNone(self.step(owner, b, 'arrived'))
        self.assertIsNone(self.step(owner, b, 'scanned'))

    # ---- IM-01 · centres for a prescription -----------------------------------------------------
    def test_im_01_centres_by_how_many_scans_in_their_own_words_never_by_who_pays(self):
        self.centre()
        self.centre('Sunrise Imaging', studies=({**CXR, 'price_paise': 30000, 'also': []},))
        p, rx = self.rx_with_tests(('USG abdomen', 'X-ray chest'))
        self.as_user(p)
        centres = self.call('select public.imaging_centres(%s)', rx)
        # Clear Scan does both in its own words; Sunrise only knows "Chest X-ray", so it isn't listed
        self.assertEqual([(c['name'], c['pcpndt'], [s['name'] for s in c['scans']]) for c in centres],
                         [('Clear Scan Centre', 'GJ/PNDT/1188', ['Ultrasound abdomen', 'Chest X-ray'])])
        stranger = self.patient()
        self.as_user(stranger)
        self.assertEqual(self.err('select public.imaging_centres(%s)', rx), 'not_found')
        self.as_role('anon')
        self.assertTrue(self.denied('select public.imaging_centres(%s)', rx))

    # ---- IM-02 · slots ---------------------------------------------------------------------------
    def test_im_02_free_slots_in_rooms_of_its_kind_and_two_can_t_take_one(self):
        owner, o = self.centre()
        cxr = self.study(owner, o, 'Chest X-ray')
        p, rx = self.rx_with_tests(('X-ray chest',))
        free = self.slots(p, cxr)
        # 08:00 to 20:00 in 10-minute steps: 72 a day, all in X-ray 1
        self.assertEqual(len(free), 72)
        self.assertEqual({s['room'] for s in free}, {'X-ray 1'})
        first = free[0]
        self.assertEqual(datetime.datetime.fromisoformat(first['starts_at']).astimezone(
            datetime.timezone(datetime.timedelta(hours=5, minutes=30))).strftime('%H:%M'), '08:00')
        b = self.book(p, rx, 'X-ray chest', cxr, first)
        self.assertNotIn(first['starts_at'], [s['starts_at'] for s in self.slots(p, cxr)])
        other, rx2 = self.rx_with_tests(('X-ray chest',))
        self.assertEqual(self.book_word(other, rx2, 'X-ray chest', cxr, first), 'slot_taken')
        self.as_user(p)
        self.assertEqual(self.err('select public.imaging_slots(%s, %s)', cxr, day_after(15).isoformat()),
                         'field_invalid')
        self.assertEqual(self.mine(p)[0]['id'], b)

    # ---- IM-03 · the rules for booking ------------------------------------------------------------
    def test_im_03_only_what_the_doctor_wrote_once_after_care_and_a_teen_s_parent(self):
        owner, o = self.centre()
        usg = self.study(owner, o, 'Ultrasound abdomen')
        cxr = self.study(owner, o, 'Chest X-ray')
        p, rx = self.rx_with_tests(('USG abdomen', 'X-ray chest'))
        self.assertEqual(self.book_word(p, rx, 'MRI brain', cxr), 'not_on_prescription')
        self.assertEqual(self.book_word(p, rx, 'USG abdomen', usg), 'pregnant_asked')
        self.book(p, rx, 'USG abdomen', usg, pregnant=False)
        self.assertEqual(self.book_word(p, rx, 'USG abdomen', usg, pregnant=False), 'already_booked')
        # an X-ray never asks; what's sent for it is ignored
        b = self.book(p, rx, 'X-ray chest', cxr, pregnant=True)
        self.as_owner()
        self.assertIsNone(self.one('select pregnant from public.imaging_bookings where id = %s', b))
        t = self.teen('919811113333')
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted' where id = %s", t)
        self.agreed(t, gender=None)
        _, rx_t = self.rx_with_tests(('X-ray chest',), patient=t)
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'expired' where id = %s", t)
        self.assertEqual(self.book_word(t, rx_t, 'X-ray chest', cxr), 'parent_needed')
        self.as_owner()
        self.q("update public.consents set withdrawn_at = now() where user_id = %s", p)
        self.assertEqual(self.book_word(p, rx, 'X-ray chest', cxr), 'consent_needed')

    # ---- IM-04 · Form F ---------------------------------------------------------------------------
    def test_im_04_form_f_filled_ahead_signed_by_the_radiologist_before_the_report(self):
        owner, o = self.centre()
        tech = self.member(owner, o, 'technician', 'Sunita')
        counter = self.member(owner, o, 'counter', 'Meena')
        obs = self.study(owner, o, 'Obstetric ultrasound')
        p, rx = self.rx_with_tests(('Pregnancy scan',))
        self.assertEqual(self.book_word(p, rx, 'Pregnancy scan', obs, pregnant=True), 'declaration_needed')
        b = self.book(p, rx, 'Pregnancy scan', obs, pregnant=True, declared=True)
        self.as_user(counter)
        f = self.call('select public.imaging_form_f(%s)', b)
        self.assertEqual((f['woman'], f['referrer'], f['indication'], f['signed_at']),
                         ('Kamla Sharma', 'Asha Rao', 'Pregnancy scan', None))
        self.assertTrue(f['referrer_registration'].startswith('Gujarat Medical Council G-'))
        self.assertIsNotNone(f['declared_at'])
        # signing waits for the scan, every field and a radiologist
        self.as_user(self.rad)
        self.assertEqual(self.err('select public.imaging_form_f_sign(%s)', b), 'not_scanned')
        self.scanned(tech, b)
        self.as_user(self.rad)
        self.assertEqual(self.err('select public.imaging_form_f_sign(%s)', b), 'form_f_incomplete')
        self.as_user(tech)
        self.call('select public.imaging_form_f_save(%s, %s)', b,
                  json.dumps({'indication': 'Dating and viability', 'weeks': 12, 'age': 27,
                              'result': 'Single live intrauterine pregnancy.'}))
        self.as_user(tech)
        self.assertEqual(self.err('select public.imaging_form_f_sign(%s)', b), 'not_your_part')
        self.assertIsNone(self.report(self.rad, b, 'Single live intrauterine pregnancy of 12 weeks.', None, None, None))
        self.assertEqual(self.sign(self.rad, b), 'form_f_first')
        self.as_user(self.rad)
        self.call('select public.imaging_form_f_sign(%s)', b)
        self.as_user(tech)
        self.assertEqual(self.err('select public.imaging_form_f_save(%s, %s)', b,
                                  json.dumps({'indication': 'x y', 'weeks': 12})), 'already_signed')
        self.as_user(counter)
        self.assertEqual(self.err('select public.imaging_form_f_filed(%s, %s)', b, ' '), 'field_invalid')
        self.as_user(counter)
        self.call('select public.imaging_form_f_filed(%s, %s)', b, 'GJ-FF-2026-118842')
        self.as_user(counter)
        f = self.call('select public.imaging_form_f(%s)', b)
        self.assertEqual((f['signer'], f['filed_ref'], f['weeks']), ('Kavya Desai', 'GJ-FF-2026-118842', 12))
        self.assertIsNone(self.sign(self.rad, b))
        self.assertEqual(self.mine(p)[0]['status'], 'signed')

    # ---- IM-05 · the baby's sex, never --------------------------------------------------------------
    def test_im_05_the_baby_s_sex_has_no_field_and_words_that_tell_it_are_refused(self):
        self.as_owner()
        cols = self.q("select table_name, column_name from information_schema.columns where table_schema = 'public' "
                      "and table_name like 'imaging%%' and (column_name ~ 'sex|gender')")
        self.assertEqual(cols, [])
        owner, o = self.centre()
        obs = self.study(owner, o, 'Obstetric ultrasound')
        p, rx = self.rx_with_tests(('Pregnancy scan',))
        b = self.book(p, rx, 'Pregnancy scan', obs, pregnant=True, declared=True)
        self.scanned(owner, b)
        for words in ('Single live foetus, male.', 'It looks like a girl', 'Sex of the foetus: F', 'Ladka hai'):
            self.assertEqual(self.report(self.rad, b, words, None, None, None), 'sex_words', words)
        self.as_user(self.rad)
        self.assertEqual(self.err('select public.imaging_form_f_save(%s, %s)', b,
                                  json.dumps({'indication': 'Dating', 'weeks': 20, 'result': 'Female foetus'})),
                         'sex_words')
        # a scan that isn't in pregnancy is never checked for it
        cxr = self.study(owner, o, 'Chest X-ray')
        q, rx2 = self.rx_with_tests(('CXR',))
        b2 = self.book(q, rx2, 'CXR', cxr)
        self.scanned(owner, b2)
        self.assertIsNone(self.report(self.rad, b2, 'Adult male. Lungs clear.', None, None, None))

    # ---- IM-06 · each role its own part -------------------------------------------------------------
    def test_im_06_each_role_its_own_part_and_the_day_room_by_room(self):
        owner, o = self.centre()
        tech = self.member(owner, o, 'technician', 'Sunita')
        counter = self.member(owner, o, 'counter', 'Meena')
        usg = self.study(owner, o, 'Ultrasound abdomen')
        p, rx = self.rx_with_tests(('USG abdomen',))
        b = self.book(p, rx, 'USG abdomen', usg, pregnant=False)
        self.as_user(counter)
        day = self.call('select public.org_imaging_day(%s, %s)', o, day_after().isoformat())
        self.assertEqual(day['radiologists'], ['Kavya Desai'])
        rooms = {r['name']: r['bookings'] for r in day['rooms']}
        self.assertEqual([(x['for'], x['name'], x['status']) for x in rooms['USG 1']],
                         [('Kamla Sharma', 'Ultrasound abdomen', 'booked')])
        self.assertEqual(rooms['X-ray 1'], [])
        self.assertIsNone(self.step(counter, b, 'arrived'))
        self.assertEqual(self.step(counter, b, 'scanned'), 'not_your_part')
        self.assertIsNone(self.step(tech, b, 'scanned'))
        self.assertEqual(self.report(tech, b), 'not_your_part')
        self.assertIsNone(self.report(self.rad, b))
        self.assertIsNone(self.booking(counter, b)['findings'])
        self.assertEqual(self.booking(self.rad, b)['findings'][:5], 'Liver')
        self.assertTrue(self.booking(self.rad, b)['may_sign'])
        self.assertFalse(self.booking(owner, b)['may_sign'])     # the owner isn't a doctor here
        self.assertEqual(self.sign(owner, b), 'not_your_part')
        self.as_user(counter)
        self.assertEqual(self.err('select public.imaging_study_save(%s, null, %s)', o, json.dumps(CXR)),
                         'not_your_part')
        lab_owner, lab = self.lab()
        self.as_user(lab_owner)
        self.assertEqual(self.err('select public.org_imaging_day(%s, null)', lab), 'not_your_part')
        stranger = self.patient()
        self.as_user(stranger)
        self.assertEqual(self.err('select public.org_imaging_day(%s, null)', o), 'not_in_org')
        for t in ('imaging_rooms', 'imaging_studies', 'imaging_bookings', 'imaging_form_f'):
            self.as_role('authenticated')
            self.assertTrue(self.denied(f'select * from public.{t}'), t)

    # ---- IM-07 · the release rule ---------------------------------------------------------------------
    def test_im_07_the_report_reaches_the_patient_with_the_doctor_s_note_or_after_24_hours(self):
        owner, o = self.centre()
        usg = self.study(owner, o, 'Ultrasound abdomen')
        p, rx = self.rx_with_tests(('USG abdomen',))
        b = self.book(p, rx, 'USG abdomen', usg, pregnant=False)
        self.scanned(owner, b)
        self.assertEqual(self.sign(self.rad, b), 'report_missing')
        self.assertIsNone(self.report(self.rad, b))
        self.assertIsNone(self.sign(self.rad, b))
        mine = self.mine(p)[0]
        self.assertEqual((mine['status'], mine['released'], mine['findings'], mine['signer']),
                         ('signed', False, None, 'Kavya Desai'))
        self.as_user(self.doc_user)
        reports = self.call('select public.my_imaging_reports()')
        self.assertEqual([(r['name'], r['waits_for_note']) for r in reports], [('Ultrasound abdomen', True)])
        other_doc, _ = self.doctor('Neha Shah')
        self.as_user(other_doc)
        self.assertEqual(self.call('select public.my_imaging_reports()'), [])
        self.as_user(other_doc)
        self.assertEqual(self.err('select public.imaging_note(%s, %s)', b, 'All fine.'), 'not_your_part')
        self.as_user(self.doc_user)
        self.call('select public.imaging_note(%s, %s)', b, 'All normal. No need to come back for this.')
        mine = self.mine(p)[0]
        self.assertEqual((mine['released'], mine['note'], mine['viewer_url']),
                         (True, 'All normal. No need to come back for this.', 'https://pacs.clearscan.in/view/1.2.840.1'))
        # without a note, 24 hours after signing
        q, rx2 = self.rx_with_tests(('USG abdomen',))
        b2 = self.book(q, rx2, 'USG abdomen', usg, pregnant=False)
        self.scanned(owner, b2)
        self.report(self.rad, b2)
        self.sign(self.rad, b2)
        self.assertFalse(self.mine(q)[0]['released'])
        self.as_owner()
        self.q("update public.imaging_bookings set signed_at = now() - interval '25 hours' where id = %s", b2)
        self.assertTrue(self.mine(q)[0]['released'])

    # ---- IM-08 · cancel before it starts ---------------------------------------------------------------
    def test_im_08_cancel_before_it_starts_and_an_unsigned_form_f_goes_with_it(self):
        owner, o = self.centre()
        obs = self.study(owner, o, 'Obstetric ultrasound')
        p, rx = self.rx_with_tests(('Pregnancy scan',))
        b = self.book(p, rx, 'Pregnancy scan', obs, pregnant=True, declared=True)
        self.as_user(p)
        self.call('select public.imaging_cancel(%s)', b)
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.imaging_form_f'), 0)
        b = self.book(p, rx, 'Pregnancy scan', obs, pregnant=True, declared=True)
        self.step(owner, b, 'arrived')
        self.as_user(p)
        self.assertEqual(self.err('select public.imaging_cancel(%s)', b), 'too_late')

    # ---- IM-09 · didn't come ---------------------------------------------------------------------------
    def test_im_09_didn_t_come_only_once_its_time_has_come(self):
        owner, o = self.centre()
        cxr = self.study(owner, o, 'Chest X-ray')
        p, rx = self.rx_with_tests(('CXR',))
        b = self.book(p, rx, 'CXR', cxr)
        self.assertEqual(self.step(owner, b, 'missed'), 'too_early')
        self.as_owner()
        self.q("update public.imaging_bookings set starts_at = now() - interval '1 hour', "
               "ends_at = now() - interval '50 minutes' where id = %s", b)
        self.assertIsNone(self.step(owner, b, 'missed'))
        self.assertEqual(self.mine(p)[0]['status'], 'missed')
        # the slot is free again only for a booking that's live; a missed one doesn't hold it
        self.assertEqual(self.step(owner, b, 'arrived'), 'too_late')

    # ---- IM-10 · erasure ----------------------------------------------------------------------------------
    def test_im_10_her_bookings_go_with_her_account_and_a_signed_form_f_stays_with_the_centre(self):
        owner, o = self.centre()
        obs = self.study(owner, o, 'Obstetric ultrasound')
        p, rx = self.rx_with_tests(('Pregnancy scan',))
        b = self.book(p, rx, 'Pregnancy scan', obs, pregnant=True, declared=True)
        self.scanned(owner, b)
        self.as_user(self.rad)
        self.call('select public.imaging_form_f_save(%s, %s)', b,
                  json.dumps({'indication': 'Dating', 'weeks': 12, 'age': 27, 'result': 'Single live pregnancy.'}))
        self.as_user(self.rad)
        self.call('select public.imaging_form_f_sign(%s)', b)
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.imaging_bookings'), 0)
        self.assertEqual(self.q('select woman_name, booking_id from public.imaging_form_f'), [('Kamla Sharma', None)])
        self.q('delete from auth.users where id = %s', owner)
        self.assertEqual(self.one('select count(*) from public.imaging_form_f'), 0)
        self.assertEqual(self.one('select count(*) from public.imaging_rooms'), 0)
