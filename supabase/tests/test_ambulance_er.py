"""An ambulance tells the ER it's coming (deep 14 A2 "the hospital alerted", deep 15 OS15; AE-01 … AE-10): the crew picks
a hospital on ApneDoctors OS (the service's own city first, then by name; never by who pays) and writes a short note in
their own words; that hospital's ER sees them coming (the note and the medical ID only for its clinical roles), says it's
ready, and puts them on its board when they arrive, which closes the crew's job; a hospital typed by name tells nobody.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
from test_ambulance import Ambulance
from test_hospital_os import HOSPITAL, HospitalOs

NOTE = 'Man, about 50, fell from a scooter, awake, cut on the forehead'


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(AmbulanceEr):
        if name.startswith('test_ae_'):
            suite.addTest(AmbulanceEr(name))
    return suite


class AmbulanceEr(Ambulance, HospitalOs):
    # ---- helpers -------------------------------------------------------------------------------
    def er_team(self, name='Sabarmati Care Hospital', city='Ahmedabad'):
        """A hospital on ApneDoctors OS and its people: (org, {role: user})."""
        owner = self.apply('hospital', {**HOSPITAL, 'name': name, 'city': city})
        o = self.org(owner)
        t = {'admin': owner}
        for role, first in [('er', 'Imran'), ('doctor', 'Dr Asha Rao'), ('nurse', 'Sunita'),
                            ('reception', 'Pooja'), ('lab', 'Ravi')]:
            t[role] = self.member(owner, o, role, first)
        return o, t

    def with_them(self, card=False):
        """A request taken and the crew with the person: (patient, request, service org, vehicle, driver)."""
        owner, so, v, d = self.on_duty()
        p = self.patient()
        if card:
            self.as_user(p)
            self.call("select public.save_emergency_card('B+', array['Penicillin'], '{}')")
        r = self.ask(p, card=card)
        self.assertIsNone(self.accept(d, r, v))
        self.assertIsNone(self.step(d, r, 'arrived'))
        return p, r, so, v, d

    def to_er(self, u, r, h, note=NOTE, age=50, minutes=12):
        self.as_user(u)
        return self.err('select public.ambulance_to_er(%s, %s, %s, %s, %s)', r, h, note, age, minutes)

    def ahead(self, u, h):
        self.as_user(u)
        return self.call('select public.hos_er_ahead(%s)', h)

    def ready(self, u, r):
        self.as_user(u)
        return self.err('select public.hos_er_ready(%s)', r)

    def receive(self, u, r, level=2, name=None, age=None):
        self.as_user(u)
        return self.err('select public.hos_er_receive(%s, %s, %s, %s)', r, level, name, age)

    def job(self, u, r):
        self.as_user(u)
        return self.call('select public.ambulance_job(%s)', r)

    def er_board(self, u, h):
        self.as_user(u)
        return self.call('select public.hos_work(%s)', h)['er']

    # ---- AE-01 · the hospitals a crew can pick --------------------------------------------------------------------
    def test_ae_01_hospitals_on_apnedoctors_os_the_services_own_city_first_then_by_name(self):
        narmada, _ = self.er_team('Narmada City Hospital', 'Ahmedabad')
        riverside, _ = self.er_team('Riverside Care Hospital', 'Vadodara')
        sabarmati, _ = self.er_team('Sabarmati Care Hospital', 'Ahmedabad')
        owner, so, v, d = self.on_duty()
        self.as_user(d)
        got = self.call('select public.ambulance_hospitals(%s)', so)
        self.assertEqual([(x['name'], x['city']) for x in got],
                         [('Narmada City Hospital', 'Ahmedabad'), ('Sabarmati Care Hospital', 'Ahmedabad'),
                          ('Riverside Care Hospital', 'Vadodara')])
        self.assertEqual([x['id'] for x in got], [str(narmada), str(sabarmati), str(riverside)])
        self.assertEqual(set(got[0]), {'id', 'name', 'city'}, 'a hospital by name, nothing about who pays')
        # only an ambulance service's own people
        ph = self.apply()
        self.as_user(ph)
        self.assertEqual(self.err('select public.ambulance_hospitals(%s)', self.org(ph)), 'not_your_part')
        stranger = self.patient()
        self.as_user(stranger)
        self.assertEqual(self.err('select public.ambulance_hospitals(%s)', so), 'not_in_org')

    # ---- AE-02 · the crew leaves for a hospital on ApneDoctors OS -------------------------------------------------
    def test_ae_02_with_them_the_crew_names_the_hospital_their_note_how_old_and_their_own_minutes(self):
        h, t = self.er_team()
        owner, so, v, d = self.on_duty()
        p = self.patient()
        r = self.ask(p)
        self.assertIsNone(self.accept(d, r, v))
        self.assertEqual(self.to_er(d, r, h), 'not_arrived', 'only once they are with the person')
        self.assertIsNone(self.step(d, r, 'arrived'))
        self.assertEqual(self.to_er(d, r, self.org(self.apply())), 'hospital_unknown', 'a pharmacy is not a hospital')
        self.assertEqual(self.to_er(d, r, h, note=' '), 'field_invalid')
        self.assertEqual(self.to_er(d, r, h, minutes=None), 'field_invalid')
        self.assertEqual(self.to_er(d, r, h, minutes=181), 'field_invalid')
        self.assertEqual(self.to_er(d, r, h, age=130), 'field_invalid')
        # another service's crew can't
        o2, so2, v2, d2 = self.on_duty('Seva Ambulance', reg='GJ 01 XY 9')
        self.assertEqual(self.to_er(d2, r, h), 'not_found')
        self.as_user(d)
        self.assertEqual(self.call('select public.ambulance_to_er(%s, %s, %s, %s, %s)', r, h,
                                   '  Man,  about 50,  fell from a scooter ', None, 12), 'Sabarmati Care Hospital')
        j = self.job(d, r)
        self.assertEqual(j['status'], 'to_hospital')
        self.assertEqual(j['hospital'], 'Sabarmati Care Hospital')
        self.assertTrue(j['er_told'])
        self.assertEqual(j['er_note'], 'Man, about 50, fell from a scooter', 'their words, spaces tidied')
        self.assertIsNone(j['er_age'], 'how old is optional')
        self.assertEqual(j['er_minutes'], 12)
        self.assertEqual(self.to_er(d, r, h), 'not_arrived', 'once')
        self.assertEqual(self.mine(p)['er_told'], True)

    # ---- AE-03 · the ER sees them coming ---------------------------------------------------------------------------
    def test_ae_03_the_er_sees_them_coming_the_note_and_medical_id_only_for_its_clinical_people(self):
        h, t = self.er_team()
        other, t2 = self.er_team('Narmada City Hospital')
        p, r, so, v, d = self.with_them(card=True)
        self.assertIsNone(self.to_er(d, r, h))
        a = self.ahead(t['er'], h)
        self.assertEqual(len(a), 1)
        x = a[0]
        self.assertEqual((x['service'], x['vehicle_reg'], x['vehicle_kind'], x['crew_name'], x['name'], x['age'],
                          x['note'], x['minutes'], x['status']),
                         ('Jeevan Ambulance', 'GJ 01 AB 1234', 'bls', 'Ramesh', 'Priya Sharma', 50, NOTE, 12,
                          'to_hospital'))
        self.assertEqual(x['card'], {'blood_group': 'B+', 'allergies': ['Penicillin'], 'conditions': []})
        self.assertIsNotNone(x['due_at'])
        self.assertNotIn('phone', x, 'never their number')
        self.assertNotIn('lat', x, 'never their exact spot')
        for role in ('admin', 'doctor', 'nurse'):
            self.assertEqual(self.ahead(t[role], h)[0]['note'], NOTE, role)
        desk = self.ahead(t['reception'], h)[0]
        self.assertIsNone(desk['note'], 'the desk sees who and when, not why')
        self.assertIsNone(desk['card'])
        self.assertTrue(desk['card_shared'])
        self.as_user(t['lab'])
        self.assertEqual(self.err('select public.hos_er_ahead(%s)', h), 'not_your_part')
        self.assertEqual(self.ahead(t2['er'], other), [], 'another hospital sees nothing')
        self.as_user(t2['er'])
        self.assertEqual(self.err('select public.hos_er_ahead(%s)', h), 'not_in_org')
        self.as_user(d)
        self.assertEqual(self.err('select public.hos_er_ahead(%s)', h), 'not_in_org', 'the crew reads no hospital')

    def test_ae_03_without_the_medical_id_none_goes_and_a_hospital_typed_by_name_tells_nobody(self):
        h, t = self.er_team()
        p, r, so, v, d = self.with_them()
        self.assertIsNone(self.to_er(d, r, h))
        x = self.ahead(t['er'], h)[0]
        self.assertIsNone(x['card'])
        self.assertFalse(x['card_shared'])
        # typed by name (not on ApneDoctors OS): nobody is told, even a hospital of the same name
        q = self.patient()
        o2, so2, v2, d2 = self.on_duty('Seva Ambulance', reg='GJ 01 XY 9')
        r2 = self.ask(q)
        self.assertIsNone(self.accept(d2, r2, v2))
        self.assertIsNone(self.step(d2, r2, 'arrived'))
        self.assertIsNone(self.step(d2, r2, 'to_hospital', 'Sabarmati Care Hospital'))
        self.assertEqual([y['id'] for y in self.ahead(t['er'], h)], [str(r)])
        self.assertFalse(self.mine(q)['er_told'])
        self.assertFalse(self.job(d2, r2)['er_told'])

    # ---- AE-04 · ready --------------------------------------------------------------------------------------------
    def test_ae_04_the_er_says_its_ready_once_and_the_crew_and_the_person_see_when(self):
        h, t = self.er_team()
        p, r, so, v, d = self.with_them()
        self.assertIsNone(self.to_er(d, r, h))
        self.assertEqual(self.ready(t['reception'], r), 'not_your_part', 'ready is the clinical team’s')
        self.assertEqual(self.ready(t['lab'], r), 'not_your_part')
        self.as_user(t['nurse'])
        first = self.call('select public.hos_er_ready(%s)', r)
        self.as_user(t['doctor'])
        self.assertEqual(self.call('select public.hos_er_ready(%s)', r), first, 'the first time stays')
        x = self.ahead(t['er'], h)[0]
        self.assertEqual(x['seen_by'], 'Sunita')
        self.assertIsNotNone(self.job(d, r)['er_seen_at'])
        self.assertIsNotNone(self.mine(p)['er_seen_at'])
        # someone in another hospital can't
        other, t2 = self.er_team('Narmada City Hospital')
        self.assertEqual(self.ready(t2['er'], r), 'not_in_org')

    # ---- AE-05 · on the board --------------------------------------------------------------------------------------
    def test_ae_05_on_arrival_the_er_puts_them_on_its_board_and_the_crews_job_closes(self):
        h, t = self.er_team()
        p, r, so, v, d = self.with_them()
        self.assertIsNone(self.to_er(d, r, h))
        self.assertEqual(self.receive(t['lab'], r), 'not_your_part')
        self.assertEqual(self.receive(t['er'], r, level=9), 'field_invalid')
        self.as_user(t['reception'])
        e = self.call('select public.hos_er_receive(%s, %s, %s, %s)', r, 2, None, None)
        board = self.er_board(t['er'], h)
        self.assertEqual([(x['id'], x['name'], x['age'], x['level'], x['words'], x['by']) for x in board],
                         [(str(e), 'Priya Sharma', 50, 2, NOTE, 'Pooja')])
        self.assertEqual(self.ahead(t['er'], h), [], 'off the list once on the board')
        self.assertEqual(self.receive(t['er'], r), 'already_received')
        self.assertEqual(self.ready(t['er'], r), 'already_received')
        j = self.job(d, r)
        self.assertEqual(j['status'], 'handed_over')
        self.assertIsNotNone(j['er_received_at'])
        self.assertEqual(self.mine(p)['status'], 'handed_over')
        # the vehicle is free for the next request
        q = self.patient()
        r2 = self.ask(q)
        self.assertIsNone(self.accept(d, r2, v))

    def test_ae_05_no_age_from_the_crew_the_er_types_it_and_may_correct_the_name(self):
        h, t = self.er_team()
        p, r, so, v, d = self.with_them()
        self.assertIsNone(self.to_er(d, r, h, age=None))
        self.assertEqual(self.receive(t['er'], r, level=3), 'field_invalid', 'an age is needed for the board')
        self.as_user(t['er'])
        e = self.call('select public.hos_er_receive(%s, %s, %s, %s)', r, 3, ' Priya  S. Sharma ', 24)
        self.assertEqual([(x['id'], x['name'], x['age'], x['level']) for x in self.er_board(t['er'], h)],
                         [(str(e), 'Priya S. Sharma', 24, 3)])

    # ---- AE-06 · the crew hands over first ---------------------------------------------------------------------------
    def test_ae_06_handed_over_by_the_crew_first_it_waits_for_the_board_and_keeps_their_time(self):
        h, t = self.er_team()
        p, r, so, v, d = self.with_them()
        self.assertIsNone(self.to_er(d, r, h))
        self.assertIsNone(self.step(d, r, 'handed_over'))
        handed = self.job(d, r)['closed_at']
        x = self.ahead(t['er'], h)
        self.assertEqual([(y['status'], y['handed_at']) for y in x], [('handed_over', handed)])
        self.assertIsNone(self.receive(t['er'], r))
        self.assertEqual(self.job(d, r)['closed_at'], handed, 'the crew’s own time stays')

    # ---- AE-07 · only what's coming ----------------------------------------------------------------------------------
    def test_ae_07_a_job_that_ended_another_way_is_never_on_the_list(self):
        h, t = self.er_team()
        p, r, so, v, d = self.with_them()
        self.assertIsNone(self.step(d, r, 'no_transport'))
        self.assertEqual(self.to_er(d, r, h), 'not_arrived')
        self.assertEqual(self.ahead(t['er'], h), [])
        # a request still being asked for has never been near this ER
        q = self.patient()
        r2 = self.ask(q)
        self.assertEqual(self.ready(t['er'], r2), 'not_found')
        self.assertEqual(self.receive(t['er'], r2), 'not_found')

    # ---- AE-08 · six hours -------------------------------------------------------------------------------------------
    def test_ae_08_after_six_hours_it_leaves_the_list(self):
        h, t = self.er_team()
        p, r, so, v, d = self.with_them()
        self.assertIsNone(self.to_er(d, r, h))
        self.as_owner()
        self.q("update public.ambulance_requests set left_at = now() - interval '6 hours 1 minute' where id = %s", r)
        self.assertEqual(self.ahead(t['er'], h), [])

    # ---- AE-09 · nothing open to the public --------------------------------------------------------------------------
    def test_ae_09_the_public_runs_nothing_and_nobody_reads_the_request_table(self):
        h, t = self.er_team()
        p, r, so, v, d = self.with_them()
        self.assertIsNone(self.to_er(d, r, h))
        self.as_anon()
        for sql, args in [('select public.hos_er_ahead(%s)', (h,)), ('select public.hos_er_ready(%s)', (r,)),
                          ('select public.hos_er_receive(%s, %s, %s, %s)', (r, 2, None, None)),
                          ('select public.ambulance_hospitals(%s)', (so,)),
                          ('select public.ambulance_to_er(%s, %s, %s, %s, %s)', (r, h, NOTE, 50, 12))]:
            self.assertIsNotNone(self.error(sql, *args))
        for u in (t['er'], d, p):
            self.as_user(u)
            self.assertIsNotNone(self.error('select er_note from public.ambulance_requests'))

    # ---- AE-10 · what goes with an account ---------------------------------------------------------------------------
    def test_ae_10_a_deleted_account_leaves_the_list_the_board_keeps_its_row_a_closed_hospital_keeps_its_name(self):
        h, t = self.er_team()
        p, r, so, v, d = self.with_them()
        self.assertIsNone(self.to_er(d, r, h))
        q = self.patient()
        o2, so2, v2, d2 = self.on_duty('Seva Ambulance', reg='GJ 01 XY 9')
        r2 = self.ask(q)
        self.assertIsNone(self.accept(d2, r2, v2))
        self.assertIsNone(self.step(d2, r2, 'arrived'))
        self.assertIsNone(self.to_er(d2, r2, h))
        e = self.receive(t['er'], r2)
        self.assertIsNone(e)
        self.as_owner()
        self.q('delete from auth.users where id in (%s, %s)', p, q)
        self.assertEqual(self.ahead(t['er'], h), [])
        self.assertEqual([x['name'] for x in self.er_board(t['er'], h)], ['Priya Sharma'], 'the hospital’s own record')
        # a hospital that goes keeps its name on a crew's finished job
        z, tz = self.er_team('Narmada City Hospital')
        s = self.patient()
        o3, so3, v3, d3 = self.on_duty('Rath Ambulance', reg='GJ 01 ZZ 7')
        r3 = self.ask(s)
        self.assertIsNone(self.accept(d3, r3, v3))
        self.assertIsNone(self.step(d3, r3, 'arrived'))
        self.assertIsNone(self.to_er(d3, r3, z))
        self.as_owner()
        self.q('delete from auth.users where id = %s', tz['admin'])
        j = self.job(d3, r3)
        self.assertEqual((j['hospital'], j['er_told']), ('Narmada City Hospital', False))
