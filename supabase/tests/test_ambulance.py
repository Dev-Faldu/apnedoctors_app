"""Ambulances (deep 14: A1 a request from SOS, A2 on the way; AM-01 … AM-10): a service's own vehicles, a crew on
duty with one vehicle and where it is; a patient's request from SOS (never instead of 112 or 108) offered to on-duty
vehicles within 30 km, who see only how far and what's needed until one takes it; the first to accept takes it with
their own estimate; the crew's steps to a hospital; the patient's view; cancel; nobody in 10 minutes ends it;
everything goes with the account.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import json

from test_lab_orders import LabOrders

SERVICE = {'service_name': 'Jeevan Ambulance', 'city': 'Ahmedabad', 'vehicle_registration': 'GJ 01 AB 1234'}
# Satellite, Ahmedabad; a vehicle about 2 km away, one about 11 km away and one in Vadodara, about 100 km away
HOME = (23.03012, 72.53031)
CLOSE = (23.04, 72.55)
FAR = (23.12, 72.58)
VADODARA = (22.31, 73.18)


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(Ambulance):
        if name.startswith('test_am_'):
            suite.addTest(Ambulance(name))
    return suite


class Ambulance(LabOrders):
    # ---- helpers -------------------------------------------------------------------------------
    def service(self, name='Jeevan Ambulance', vehicles=(('GJ 01 AB 1234', 'bls'),), owner=None):
        owner = self.apply('ambulance', {**SERVICE, 'service_name': name}, owner=owner)
        o = self.org(owner)
        ids = []
        for reg, kind in vehicles:
            self.as_user(owner)
            ids.append(self.call('select public.ambulance_vehicle_save(%s, null, %s, %s)', o, reg, kind))
        return owner, o, ids

    def crew(self, owner, o, first='Ramesh', role='driver'):
        u = self.new_user(self.phone())
        self.basics(u, *self.years_ago(30), first=first, gender='man')
        self.join(u, self.invite(owner, o, self.phone_of(u)[2:], f'{first} Solanki', role)['code'])
        return u

    def duty(self, u, vehicle, where=CLOSE, on=True):
        self.as_user(u)
        return self.err('select public.ambulance_duty(%s, %s, %s::numeric, %s::numeric)', vehicle, on,
                        where[0] if where else None, where[1] if where else None)

    def on_duty(self, name='Jeevan Ambulance', where=CLOSE, kind='bls', reg='GJ 01 AB 1234'):
        """A service with one vehicle and its driver on duty `where`: (owner, org, vehicle, driver)."""
        owner, o, (v,) = self.service(name, vehicles=((reg, kind),))
        d = self.crew(owner, o)
        self.assertIsNone(self.duty(d, v, where))
        return owner, o, v, d

    def ask(self, p, where=HOME, landmark='Opposite the Satellite police station', wants='any', card=False):
        self.as_user(p)
        return self.call('select public.ambulance_request(%s::numeric, %s::numeric, %s, %s, %s)', where[0], where[1],
                         landmark, wants, card)['id']

    def ask_word(self, p, where=HOME, landmark=None, wants='any', card=False):
        self.as_user(p)
        return self.err('select public.ambulance_request(%s::numeric, %s::numeric, %s, %s, %s)', where[0], where[1],
                        landmark, wants, card)

    def board(self, u, o):
        self.as_user(u)
        return self.call('select public.ambulance_board(%s)', o)

    def accept(self, u, r, v, eta=12):
        self.as_user(u)
        return self.err('select public.ambulance_accept(%s, %s, %s)', r, v, eta)

    def step(self, u, r, step, hospital=None):
        self.as_user(u)
        return self.err('select public.ambulance_step(%s, %s, %s)', r, step, hospital)

    def mine(self, p):
        self.as_user(p)
        return self.call('select public.my_ambulance()')

    # ---- AM-01 · vehicles ------------------------------------------------------------------------
    def test_am_01_the_service_keeps_its_own_vehicles_as_registered_only_the_owner_changes_them(self):
        owner, o, (v,) = self.service()
        self.as_user(owner)
        s = self.call('select public.ambulance_setup(%s)', o)
        self.assertEqual(s['role'], 'owner')
        self.assertTrue(s['may_edit'])
        self.assertEqual([(x['registration'], x['kind']) for x in s['vehicles']], [('GJ 01 AB 1234', 'bls')])
        self.as_user(owner)
        # typed any way: dashes and lower case become the registration as printed
        self.assertEqual(self.err('select public.ambulance_vehicle_save(%s, null, %s, %s)', o, 'gj-01-ab-1234', 'als'),
                         'vehicle_exists')
        self.as_user(owner)
        self.assertEqual(self.err('select public.ambulance_vehicle_save(%s, null, %s, %s)', o, 'Ambulance 1', 'als'),
                         'field_invalid')
        self.as_user(owner)
        self.assertEqual(self.err('select public.ambulance_vehicle_save(%s, null, %s, %s)', o, 'GJ01CD77', 'drone'),
                         'field_invalid')
        self.as_user(owner)
        self.call('select public.ambulance_vehicle_save(%s, null, %s, %s)', o, 'gj01cd77', 'als')
        d = self.crew(owner, o)
        self.as_user(d)
        self.assertEqual(self.err('select public.ambulance_vehicle_save(%s, null, %s, %s)', o, 'GJ 01 EF 9', 'bls'),
                         'owner_only')
        self.as_user(d)
        regs = [x['registration'] for x in self.call('select public.ambulance_setup(%s)', o)['vehicles']]
        self.assertEqual(regs, ['GJ 01 AB 1234', 'GJ01CD77'])
        # another kind of partner has no ambulance part
        ph = self.apply()
        self.as_user(ph)
        self.assertEqual(self.err('select public.ambulance_setup(%s)', self.org(ph)), 'not_your_part')

    # ---- AM-02 · on duty -------------------------------------------------------------------------
    def test_am_02_one_person_one_vehicle_on_duty_with_where_it_is_off_only_without_a_job(self):
        owner, o, (v1, v2) = self.service(vehicles=(('GJ 01 AB 1234', 'bls'), ('GJ 01 CD 5678', 'als')))
        d = self.crew(owner, o, 'Ramesh')
        n = self.crew(owner, o, 'Kiran', role='nurse')
        c = self.crew(owner, o, 'Hetal', role='counter')
        self.assertEqual(self.duty(d, v1, where=None), 'field_invalid')
        self.assertIsNone(self.duty(d, v1))
        self.assertEqual(self.duty(n, v1), 'vehicle_busy')
        self.assertEqual(self.duty(d, v2), 'on_duty_elsewhere')
        self.assertEqual(self.duty(c, v2), 'not_your_part', 'the counter dispatches; it never drives')
        self.assertIsNone(self.duty(n, v2))
        self.as_user(owner)
        b = self.board(owner, o)
        self.assertEqual([(x['registration'], x['on_duty']) for x in b['vehicles']],
                         [('GJ 01 AB 1234', 'Ramesh Solanki'), ('GJ 01 CD 5678', 'Kiran Solanki')])
        # the phone keeps it fresh; only the one on duty moves it
        self.as_user(d)
        self.call('select public.ambulance_where(%s, %s::numeric, %s::numeric)', v1, 23.035, 72.54)
        self.as_user(n)
        self.assertEqual(self.err('select public.ambulance_where(%s, %s::numeric, %s::numeric)', v1, 23.0, 72.5),
                         'not_your_part')
        # on a job, nobody takes the vehicle off duty
        p = self.patient()
        r = self.ask(p)
        self.assertIsNone(self.accept(d, r, v1))
        self.assertEqual(self.duty(d, v1, on=False), 'on_a_job')
        self.assertEqual(self.duty(owner, v1, on=False), 'on_a_job')
        self.assertIsNone(self.duty(owner, v2, on=False), 'the owner can take a free vehicle off duty')

    # ---- AM-03 · the request ---------------------------------------------------------------------
    def test_am_03_asked_from_sos_only_when_one_is_on_duty_near_no_consent_or_parent_first_one_at_a_time(self):
        p = self.adult()   # signed up, hasn't agreed to care yet: an emergency doesn't wait (DPDP s.7(d))
        self.assertEqual(self.ask_word(p), 'none_near', 'nothing is created: call 112 or 108')
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.ambulance_requests'), 0)
        self.on_duty('Vadodara Ambulance', where=VADODARA)
        self.assertEqual(self.ask_word(p), 'none_near', '100 km away is not near')
        self.on_duty(where=CLOSE)
        self.assertEqual(self.ask_word(p, where=(40.0, 72.5)), 'field_invalid')
        self.assertEqual(self.ask_word(p, wants='helicopter'), 'field_invalid')
        self.assertEqual(self.ask_word(p, wants='als'), 'none_near', 'only a basic one is on duty')
        r = self.ask(p, landmark='  Opposite   the Satellite police station ')
        self.assertEqual(self.ask_word(p), 'already_live')
        self.as_owner()
        row = self.q('select for_name, phone, landmark, card, wants from public.ambulance_requests where id = %s', r)[0]
        self.assertEqual(row[0], 'Priya Sharma')
        self.assertEqual(row[1], self.phone_of(p))
        self.assertEqual(row[2], 'Opposite the Satellite police station')
        self.assertIsNone(row[3], 'the medical ID goes only when they turn it on')
        # a teen asks too, without waiting for a parent's okay
        t = self.teen()
        self.assertIsNotNone(self.ask(t))

    # ---- AM-04 · what a crew sees before taking it -------------------------------------------------
    def test_am_04_before_taking_it_a_crew_sees_only_how_far_and_what_is_needed(self):
        owner, o, v, d = self.on_duty(where=CLOSE)
        owner2, o2, v2, d2 = self.on_duty('Sanjeevani ALS', where=FAR, kind='als', reg='GJ 01 ZZ 9')
        owner3, o3, v3, d3 = self.on_duty('Baroda Ambulance', where=VADODARA, reg='GJ 06 AB 1')
        p = self.patient()
        self.as_user(p)
        self.call("select public.save_emergency_card('B+', array['Penicillin'], '{}')")
        r = self.ask(p, card=True)
        near = self.board(d, o)['open']
        self.assertEqual(len(near), 1)
        self.assertEqual(set(near[0]), {'id', 'wants', 'requested_at', 'km', 'vehicle'})
        self.assertEqual(near[0]['vehicle'], str(v))
        self.assertEqual(float(near[0]['km']), 2.3)
        self.assertEqual(float(self.board(d2, o2)['open'][0]['km']), 11.2)
        self.assertEqual(self.board(d3, o3)['open'], [], 'Vadodara is too far')
        self.as_user(d)
        self.assertEqual(self.err('select public.ambulance_job(%s)', r), 'not_found', 'not theirs until they take it')
        # an advanced life support request is shown only to an ALS vehicle
        q = self.patient()
        self.ask(q, wants='als')
        self.assertEqual([x['wants'] for x in self.board(d, o)['open']], ['any'])
        self.assertEqual(sorted(x['wants'] for x in self.board(d2, o2)['open']), ['als', 'any'])

    # ---- AM-05 · the first to accept ---------------------------------------------------------------
    def test_am_05_the_first_crew_to_accept_takes_it_and_only_then_sees_who_and_where(self):
        owner, o, v, d = self.on_duty(where=CLOSE)
        owner2, o2, v2, d2 = self.on_duty('Sanjeevani ALS', where=FAR, kind='als', reg='GJ 01 ZZ 9')
        p = self.patient()
        self.as_user(p)
        self.call("select public.save_emergency_card('B+', array['Penicillin'], '{}')")
        r = self.ask(p, card=True)
        self.as_user(d)
        job = self.call('select public.ambulance_accept(%s, %s, %s)', r, v, 9)
        self.assertEqual(job['for_name'], 'Priya Sharma')
        self.assertEqual(job['phone'], self.phone_of(p))
        self.assertEqual(job['landmark'], 'Opposite the Satellite police station')
        self.assertEqual(job['card'], {'blood_group': 'B+', 'allergies': ['Penicillin'], 'conditions': []})
        self.assertEqual(job['eta_minutes'], 9)
        self.assertEqual(self.accept(d2, r, v2), 'taken')
        self.assertEqual(self.board(d2, o2)['open'], [])
        self.as_user(d2)
        self.assertEqual(self.err('select public.ambulance_job(%s)', r), 'not_found')
        # the counter of the same service sees the job in full on its board
        c = self.crew(owner, o, 'Hetal', role='counter')
        self.assertEqual([j['id'] for j in self.board(c, o)['jobs']], [str(r)])
        m = self.mine(p)
        self.assertEqual((m['status'], m['service'], m['vehicle_reg'], m['crew_name'], m['eta_minutes']),
                         ('accepted', 'Jeevan Ambulance', 'GJ 01 AB 1234', 'Ramesh', 9))
        self.assertEqual(float(m['km']), 2.3)
        self.assertIsNotNone(m['seen_at'])

    # ---- AM-06 · what an accept needs ---------------------------------------------------------------
    def test_am_06_an_accept_needs_the_crew_s_own_estimate_a_vehicle_near_enough_and_the_right_kind(self):
        owner, o, v, d = self.on_duty(where=CLOSE)
        p = self.patient()
        r = self.ask(p)
        self.assertEqual(self.accept(d, r, v, eta=0), 'field_invalid')
        self.assertEqual(self.accept(d, r, v, eta=None), 'field_invalid')
        # the vehicle drives off 40 km
        self.as_user(d)
        self.call('select public.ambulance_where(%s, %s::numeric, %s::numeric)', v, 23.40, 72.53)
        self.assertEqual(self.accept(d, r, v), 'too_far')
        self.as_user(d)
        self.call('select public.ambulance_where(%s, %s::numeric, %s::numeric)', v, *CLOSE)
        q = self.patient()
        self.assertEqual(self.ask_word(q, wants='als'), 'none_near', 'nothing ALS is on duty')
        self.assertIsNone(self.accept(d, r, v))
        # a vehicle on a job takes no second one
        p3 = self.patient()
        owner2, o2, v2, d2 = self.on_duty('Sanjeevani ALS', where=FAR, kind='als', reg='GJ 01 ZZ 9')
        r3 = self.ask(p3)
        self.assertEqual(self.accept(d, r3, v), 'on_a_job')
        self.assertIsNone(self.accept(d2, r3, v2))

    # ---- AM-07 · on the way ------------------------------------------------------------------------
    def test_am_07_arrived_to_a_hospital_named_as_they_say_it_handed_over_each_seen_by_the_patient(self):
        owner, o, v, d = self.on_duty(where=CLOSE)
        p = self.patient()
        r = self.ask(p)
        self.assertEqual(self.step(d, r, 'arrived'), 'not_found', 'not theirs yet')
        self.assertIsNone(self.accept(d, r, v))
        self.assertEqual(self.step(d, r, 'to_hospital', 'Sterling Hospital'), 'not_arrived')
        self.assertIsNone(self.step(d, r, 'arrived'))
        m = self.mine(p)
        self.assertEqual(m['status'], 'arrived')
        self.assertIsNone(m['km'], 'how far only while it is coming')
        self.assertEqual(self.step(d, r, 'to_hospital', ' '), 'field_invalid')
        self.assertIsNone(self.step(d, r, 'to_hospital', '  Sterling   Hospital, Gurukul '))
        self.assertEqual(self.mine(p)['hospital'], 'Sterling Hospital, Gurukul')
        self.assertEqual(self.step(d, r, 'arrived'), 'too_late')
        self.assertIsNone(self.step(d, r, 'handed_over'))
        self.assertEqual(self.mine(p)['status'], 'handed_over')
        self.assertIsNone(self.duty(d, v, on=False), 'free again once handed over')
        # not taken anywhere
        self.assertIsNone(self.duty(d, v))
        q = self.patient()
        r2 = self.ask(q)
        self.assertIsNone(self.accept(d, r2, v))
        self.assertEqual(self.step(d, r2, 'no_transport'), 'not_arrived')
        self.assertIsNone(self.step(d, r2, 'arrived'))
        self.assertIsNone(self.step(d, r2, 'no_transport'))
        self.assertEqual(self.mine(q)['status'], 'no_transport')

    # ---- AM-08 · cancel --------------------------------------------------------------------------
    def test_am_08_the_patient_cancels_before_the_crew_arrives_and_can_ask_again(self):
        owner, o, v, d = self.on_duty(where=CLOSE)
        p = self.patient()
        r = self.ask(p)
        self.as_user(p)
        self.call('select public.ambulance_cancel(%s)', r)
        self.assertEqual(self.mine(p)['status'], 'cancelled')
        self.assertEqual(self.board(d, o)['open'], [])
        self.assertEqual(self.accept(d, r, v), 'taken')
        r2 = self.ask(p)
        self.assertIsNone(self.accept(d, r2, v))
        self.assertIsNone(self.step(d, r2, 'arrived'))
        self.as_user(p)
        self.assertEqual(self.err('select public.ambulance_cancel(%s)', r2), 'too_late')
        q = self.patient()
        self.as_user(q)
        self.assertEqual(self.err('select public.ambulance_cancel(%s)', r2), 'not_found')

    # ---- AM-09 · nobody took it ---------------------------------------------------------------------
    def test_am_09_nobody_accepting_in_10_minutes_ends_it(self):
        owner, o, v, d = self.on_duty(where=CLOSE)
        p = self.patient()
        r = self.ask(p)
        self.as_owner()
        self.q("update public.ambulance_requests set requested_at = now() - interval '11 minutes' where id = %s", r)
        self.assertEqual(self.board(d, o)['open'], [])
        self.assertEqual(self.mine(p)['status'], 'expired')
        self.assertEqual(self.accept(d, r, v), 'taken')
        self.assertIsNotNone(self.ask(p), 'they can ask again')

    # ---- AM-10 · goes with the account ---------------------------------------------------------------
    def test_am_10_a_request_goes_with_the_patient_s_account_and_vehicles_with_the_service(self):
        owner, o, v, d = self.on_duty(where=CLOSE)
        p = self.patient()
        r = self.ask(p)
        self.assertIsNone(self.accept(d, r, v))
        other = self.patient()
        self.assertIsNone(self.mine(other), 'another patient sees nothing of it')
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.assertEqual(self.one('select count(*) from public.ambulance_requests where id = %s', r), 0)
        self.assertEqual(self.board(d, o)['jobs'], [])
        self.assertIsNone(self.duty(d, v, on=False), 'the vehicle is free again')
        self.as_owner()
        self.q('delete from auth.users where id = %s', owner)
        self.assertEqual(self.one('select count(*) from public.ambulance_vehicles where org_id = %s', o), 0)
        # signed out, nothing opens
        self.as_anon()
        self.assertIsNotNone(self.denied('select public.ambulance_request(23.0, 72.5)'))
        self.assertIsNotNone(self.denied('select public.my_ambulance()'))
