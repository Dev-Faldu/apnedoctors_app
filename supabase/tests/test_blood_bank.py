"""Blood banks (deep 14: BB1 stock and cross-match; Pro S20; BB-01 … BB-10): the centre's own bags as printed, counted
by group and component; a verified doctor's cross-match request for a patient from her own visits, with their written
consent; each step recorded by the centre's staff (sample in, cross-matched, bags reserved or short in their words,
issued, declined); the doctor sees the steps and the bags; each role its own part; what goes with the account.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime

from test_lab_orders import LabOrders
from test_partners import ist_today

CENTRE = {'centre_name': 'Red Cross Blood Centre', 'city': 'Ahmedabad', 'blood_centre_licence': 'GJ/BB/2019/114'}


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(BloodBank):
        if name.startswith('test_bb_'):
            suite.addTest(BloodBank(name))
    return suite


class BloodBank(LabOrders):
    # ---- helpers -------------------------------------------------------------------------------
    def centre(self, name='Red Cross Blood Centre', owner=None):
        owner = self.apply('bloodbank', {**CENTRE, 'centre_name': name}, owner=owner)
        return owner, self.org(owner)

    def staff(self, owner, o, first='Neha', role='technician'):
        u = self.new_user(self.phone())
        self.basics(u, *self.years_ago(30), first=first, gender='woman')
        self.join(u, self.invite(owner, o, self.phone_of(u)[2:], f'{first} Joshi', role)['code'])
        return u

    def bag(self, u, o, no, group='B+', component='packed_red_cells', expires_in=20, collected_ago=3, volume=350):
        today = ist_today()
        self.as_user(u)
        return self.err('select public.blood_unit_add(%s, %s, %s, %s, %s, %s, %s)', o, no, group, component, volume,
                        today - datetime.timedelta(days=collected_ago), today + datetime.timedelta(days=expires_in))

    def add(self, u, o, no, **kw):
        self.assertIsNone(self.bag(u, o, no, **kw))
        self.as_owner()
        return self.one('select id from public.blood_units where org_id = %s and bag_no = %s', o,
                        ' '.join(no.upper().split()))

    def stock(self, u, o):
        self.as_user(u)
        return self.call('select public.blood_stock(%s)', o)

    def a_visit(self):
        doc_u, d = self.doctor()
        p = self.patient()
        v = self.today_visit(p, d, 3, status='in_room', minutes_ago=5)
        return doc_u, d, p, v

    def send(self, doc_u, o, v, group='B+', component='packed_red_cells', units=2, days=1, urgent=False,
             note='Hb 6.8 this morning; day care tomorrow.', consent=True):
        self.as_user(doc_u)
        return self.err('select public.blood_request_send(%s, %s, %s, %s, %s, %s, %s, %s, %s)', o, v, group, component,
                        units, ist_today() + datetime.timedelta(days=days), urgent, note, consent)

    def sent(self, doc_u, o, v, group='B+', component='packed_red_cells', units=2, days=1, urgent=False,
             note='Hb 6.8 this morning; day care tomorrow.'):
        self.as_user(doc_u)
        return self.call('select public.blood_request_send(%s, %s, %s, %s, %s, %s, %s, %s, true)', o, v, group,
                         component, units, ist_today() + datetime.timedelta(days=days), urgent, note)['id']

    def step(self, u, q, step, words=None, units=None):
        self.as_user(u)
        return self.err('select public.blood_request_step(%s, %s, %s, %s::uuid[])', q, step, words, units)

    def board(self, u, o):
        self.as_user(u)
        return self.call('select public.blood_requests_board(%s)', o)

    def mine(self, doc_u):
        self.as_user(doc_u)
        return self.call('select public.my_blood_requests()')

    # ---- BB-01 · the shelf -----------------------------------------------------------------------
    def test_bb_01_bags_as_printed_counted_by_group_and_component_an_expired_bag_isn_t_added(self):
        owner, o = self.centre()
        t = self.staff(owner, o)
        c = self.staff(owner, o, 'Ravi', role='counter')
        self.add(t, o, 'rc-24-00117')
        self.add(t, o, 'RC 24  00118', expires_in=5)
        self.add(owner, o, 'RC-24-00119', group='O-', component='platelets', expires_in=4, volume=60)
        s = self.stock(c, o)
        self.assertEqual(s['role'], 'counter')
        self.assertFalse(s['may_change'])
        self.assertEqual(sorted((x['group'], x['component'], x['available'], x['expiring']) for x in s['counts']),
                         [('B+', 'packed_red_cells', 2, 1), ('O-', 'platelets', 1, 1)])
        self.assertEqual([u['bag_no'] for u in s['units']], ['RC-24-00119', 'RC 24 00118', 'RC-24-00117'],
                         'the soonest expiry first, each bag number as printed (upper case, spaces kept single)')
        self.assertEqual(self.bag(t, o, 'RC-24-00117'), 'unit_exists')
        self.assertEqual(self.bag(t, o, 'RC-24-00200', expires_in=-1), 'expired')
        self.assertEqual(self.bag(t, o, 'RC-24-00201', collected_ago=-1), 'field_invalid')
        self.assertEqual(self.bag(t, o, 'RC-24-00202', group='B'), 'field_invalid')
        self.assertEqual(self.bag(t, o, 'RC-24-00203', component='serum'), 'field_invalid')
        self.assertEqual(self.bag(t, o, 'R1'), 'field_invalid')
        self.assertEqual(self.bag(c, o, 'RC-24-00204'), 'not_your_part', 'the counter reads the shelf, never changes it')
        # another kind of partner has no blood bank part
        ph = self.apply()
        self.as_user(ph)
        self.assertEqual(self.err('select public.blood_stock(%s)', self.org(ph)), 'not_your_part')

    # ---- BB-02 · off the shelf -------------------------------------------------------------------
    def test_bb_02_a_bag_comes_off_with_its_reason_and_an_expired_one_is_counted_apart(self):
        owner, o = self.centre()
        t = self.staff(owner, o)
        b = self.add(t, o, 'RC-24-00117')
        self.add(t, o, 'RC-24-00118')
        self.as_user(t)
        self.assertEqual(self.err('select public.blood_unit_discard(%s, %s)', b, ' '), 'field_invalid')
        self.as_user(t)
        self.assertIsNone(self.err('select public.blood_unit_discard(%s, %s)', b, 'Seal broken'))
        self.as_user(t)
        self.assertEqual(self.err('select public.blood_unit_discard(%s, %s)', b, 'Again'), 'not_available')
        s = self.stock(t, o)
        self.assertEqual([x['available'] for x in s['counts']], [1])
        gone = [u for u in s['units'] if u['bag_no'] == 'RC-24-00117'][0]
        self.assertEqual((gone['status'], gone['discarded_reason']), ('discarded', 'Seal broken'))
        # a bag that ran out on the shelf: not counted as available, counted as expired
        self.as_owner()
        self.q("update public.blood_units set expires_on = %s where bag_no = 'RC-24-00118'",
               ist_today() - datetime.timedelta(days=1))
        s = self.stock(t, o)
        self.assertEqual(s['counts'], [])
        self.assertEqual(s['expired'], 1)
        self.assertTrue([u for u in s['units'] if u['bag_no'] == 'RC-24-00118'][0]['expired'])

    # ---- BB-03 · the doctor finds a centre -------------------------------------------------------
    def test_bb_03_centres_by_name_with_what_s_on_the_shelf_only_for_a_verified_doctor(self):
        owner, o = self.centre('Red Cross Blood Centre')
        owner2, o2 = self.centre('Prathama Blood Centre')
        self.add(owner, o, 'RC-24-00117')
        self.add(owner, o, 'RC-24-00118', group='O-')
        doc_u, d, p, v = self.a_visit()
        self.as_user(doc_u)
        banks = self.call('select public.blood_banks()')
        self.assertEqual([b['name'] for b in banks], ['Prathama Blood Centre', 'Red Cross Blood Centre'])
        self.assertEqual(sorted((x['group'], x['available']) for x in banks[1]['counts']), [('B+', 1), ('O-', 1)])
        self.as_user(p)
        self.assertEqual(self.err('select public.blood_banks()'), 'not_a_verified_doctor')
        self.as_user(owner)
        self.assertEqual(self.err('select public.blood_banks()'), 'not_a_verified_doctor')

    # ---- BB-04 · sending ---------------------------------------------------------------------------
    def test_bb_04_for_her_own_patient_with_their_consent_the_name_from_the_visit(self):
        owner, o = self.centre()
        doc_u, d, p, v = self.a_visit()
        self.assertEqual(self.send(doc_u, o, v, consent=False), 'consent_needed')
        self.assertEqual(self.send(doc_u, o, v, units=5), 'field_invalid')
        self.assertEqual(self.send(doc_u, o, v, days=15), 'field_invalid')
        self.assertEqual(self.send(doc_u, o, v, days=-1), 'field_invalid')
        self.assertEqual(self.send(doc_u, o, v, group='Rh+'), 'field_invalid')
        # another doctor's visit isn't hers
        other_u, _ = self.doctor('Kiran Desai')
        self.assertEqual(self.send(other_u, o, v), 'not_found')
        # a pharmacy isn't a blood centre
        ph = self.apply()
        self.assertEqual(self.send(doc_u, self.org(ph), v), 'not_found')
        q = self.sent(doc_u, o, v, group=None, urgent=True)
        r = self.board(owner, o)['requests'][0]
        self.assertEqual(r['id'], q)
        self.assertEqual((r['for_name'], r['doctor'], r['group'], r['units'], r['urgent'], r['status']),
                         ('Kamla Sharma', 'Asha Rao', None, 2, True, 'sent'))
        self.assertEqual(r['note'], 'Hb 6.8 this morning; day care tomorrow.')
        self.as_owner()
        self.assertIsNotNone(self.one('select consent_at from public.blood_requests where id = %s', q))

    # ---- BB-05 · the steps ---------------------------------------------------------------------------
    def test_bb_05_each_step_in_order_by_the_centre_s_staff_fewer_bags_is_short_in_their_words(self):
        owner, o = self.centre()
        t = self.staff(owner, o)
        c = self.staff(owner, o, 'Ravi', role='counter')
        b1 = self.add(t, o, 'RC-24-00117')
        b2 = self.add(t, o, 'RC-24-00118')
        plasma = self.add(t, o, 'RC-24-00119', component='plasma')
        doc_u, d, p, v = self.a_visit()
        q = self.sent(doc_u, o, v)
        self.assertEqual(self.step(c, q, 'matched'), 'not_your_part', 'the counter only marks the sample in')
        self.assertEqual(self.step(t, q, 'matched'), 'no_sample')
        self.assertIsNone(self.step(c, q, 'sample'))
        self.assertEqual(self.step(c, q, 'sample'), 'too_late', 'marked once')
        self.assertEqual(self.step(t, q, 'reserve', units=[str(b1)]), 'not_matched')
        self.assertIsNone(self.step(t, q, 'matched'))
        self.assertEqual(self.board(t, o)['requests'][0]['matched_by'], 'Neha Joshi')
        self.assertEqual(self.step(t, q, 'reserve', units=[str(plasma)]), 'unit_unavailable', 'not the component asked')
        other_owner, o2 = self.centre('Prathama Blood Centre')
        theirs = self.add(other_owner, o2, 'PB-1')
        self.assertEqual(self.step(t, q, 'reserve', units=[str(theirs)]), 'unit_unavailable', 'not their bag')
        self.assertEqual(self.step(t, q, 'reserve', units=[str(b1)]), 'field_invalid', 'fewer than asked needs words')
        self.assertIsNone(self.step(t, q, 'reserve', units=[str(b1)],
                                    words='One unit now. The second comes from the regional bank tomorrow morning.'))
        r = self.board(t, o)['requests'][0]
        self.assertEqual((r['status'], [x['bag_no'] for x in r['bags']]), ('short', ['RC-24-00117']))
        self.assertEqual(self.step(t, q, 'reserve', units=[str(b1)]), 'unit_unavailable', 'a bag is held once')
        self.assertEqual(self.step(t, q, 'issue'), 'not_reserved')
        self.assertIsNone(self.step(t, q, 'reserve', units=[str(b2)]))
        r = self.board(t, o)['requests'][0]
        self.assertEqual((r['status'], r['bank_words'], len(r['bags'])), ('reserved', None, 2))
        self.assertIsNotNone(r['held_till'])
        self.assertEqual(self.stock(t, o)['counts'], [{'group': 'B+', 'component': 'plasma', 'available': 1,
                                                        'expiring': 0}])
        self.assertIsNone(self.step(t, q, 'issue'))
        self.as_owner()
        self.assertEqual(self.one("select count(*) from public.blood_units where request_id = %s and status = 'issued'",
                                  q), 2)
        self.assertEqual(self.step(t, q, 'decline', words='Too late'), 'too_late')

    def test_bb_05b_too_many_bags_and_an_unknown_step(self):
        owner, o = self.centre()
        bags = [str(self.add(owner, o, f'RC-24-0011{i}')) for i in range(3)]
        doc_u, d, p, v = self.a_visit()
        q = self.sent(doc_u, o, v, units=2)
        self.assertIsNone(self.step(owner, q, 'sample'))
        self.assertIsNone(self.step(owner, q, 'matched'))
        self.assertEqual(self.step(owner, q, 'reserve', units=bags), 'too_many')
        self.assertEqual(self.step(owner, q, 'reserve', units=[bags[0], bags[0]]), 'unit_unavailable')
        self.assertEqual(self.step(owner, q, 'transfuse'), 'field_invalid')
        self.assertEqual(self.step(owner, q, 'short'), 'field_invalid', 'short is said in their words')

    # ---- BB-06 · the doctor's side ---------------------------------------------------------------
    def test_bb_06_the_doctor_sees_the_steps_and_bags_and_cancels_before_it_s_issued(self):
        owner, o = self.centre()
        b1 = self.add(owner, o, 'RC-24-00117')
        doc_u, d, p, v = self.a_visit()
        q = self.sent(doc_u, o, v, units=1)
        self.assertIsNone(self.step(owner, q, 'sample'))
        self.assertIsNone(self.step(owner, q, 'matched'))
        self.assertIsNone(self.step(owner, q, 'reserve', units=[str(b1)]))
        m = self.mine(doc_u)[0]
        self.assertEqual((m['bank'], m['status'], [b['bag_no'] for b in m['bags']]),
                         ('Red Cross Blood Centre', 'reserved', ['RC-24-00117']))
        self.assertIsNotNone(m['sample_at'])
        self.assertIsNotNone(m['matched_at'])
        other_u, _ = self.doctor('Kiran Desai')
        self.assertEqual(self.mine(other_u), [], 'another doctor sees nothing of it')
        self.as_user(other_u)
        self.assertEqual(self.err('select public.blood_request_cancel(%s)', q), 'not_found')
        self.as_user(doc_u)
        self.assertIsNone(self.err('select public.blood_request_cancel(%s)', q))
        self.assertEqual(self.stock(owner, o)['counts'][0]['available'], 1, 'its bag is back on the shelf')
        self.as_user(doc_u)
        self.assertEqual(self.err('select public.blood_request_cancel(%s)', q), 'too_late')

    # ---- BB-07 · declined ------------------------------------------------------------------------------
    def test_bb_07_declined_in_the_centre_s_words_its_bags_back_on_the_shelf(self):
        owner, o = self.centre()
        b1 = self.add(owner, o, 'RC-24-00117')
        doc_u, d, p, v = self.a_visit()
        q = self.sent(doc_u, o, v, units=2)
        self.assertIsNone(self.step(owner, q, 'sample'))
        self.assertIsNone(self.step(owner, q, 'matched'))
        self.assertIsNone(self.step(owner, q, 'reserve', units=[str(b1)], words='Only one B+ unit today.'))
        self.assertEqual(self.step(owner, q, 'decline'), 'field_invalid')
        self.assertIsNone(self.step(owner, q, 'decline', words='The sample was haemolysed. Please send a new one.'))
        m = self.mine(doc_u)[0]
        self.assertEqual((m['status'], m['bank_words'], m['bags']),
                         ('declined', 'The sample was haemolysed. Please send a new one.', []))
        self.assertEqual(self.stock(owner, o)['counts'][0]['available'], 1)

    # ---- BB-08 · each role its own part -------------------------------------------------------------
    def test_bb_08_strangers_another_centre_and_the_doctor_never_read_a_centre_s_work(self):
        owner, o = self.centre()
        self.add(owner, o, 'RC-24-00117')
        doc_u, d, p, v = self.a_visit()
        q = self.sent(doc_u, o, v)
        other_owner, o2 = self.centre('Prathama Blood Centre')
        self.assertEqual(self.board(other_owner, o2)['requests'], [])
        self.assertEqual(self.step(other_owner, q, 'sample'), 'not_in_org')
        stranger = self.patient()
        for sql in ('select public.blood_stock(%s)', 'select public.blood_requests_board(%s)'):
            self.as_user(stranger)
            self.assertEqual(self.err(sql, o), 'not_in_org')
            self.as_user(doc_u)
            self.assertEqual(self.err(sql, o), 'not_in_org')
        self.as_user(stranger)
        self.assertEqual(self.err('select public.my_blood_requests()'), 'not_a_verified_doctor')
        # nobody reads the tables directly
        for who in (stranger, owner, doc_u):
            self.as_user(who)
            self.assertIsNotNone(self.denied('select * from public.blood_units'))
            self.as_user(who)
            self.assertIsNotNone(self.denied('select * from public.blood_requests'))

    # ---- BB-09 · with the account ----------------------------------------------------------------------
    def test_bb_09_a_request_not_issued_goes_with_the_patient_s_account_an_issued_one_stays(self):
        owner, o = self.centre()
        b1 = self.add(owner, o, 'RC-24-00117')
        b2 = self.add(owner, o, 'RC-24-00118')
        doc_u, d, p, v = self.a_visit()
        held = self.sent(doc_u, o, v, units=1)
        for s in ('sample', 'matched'):
            self.assertIsNone(self.step(owner, held, s))
        self.assertIsNone(self.step(owner, held, 'reserve', units=[str(b1)]))
        given = self.sent(doc_u, o, v, units=1, days=2)
        for s in ('sample', 'matched'):
            self.assertIsNone(self.step(owner, given, s))
        self.assertIsNone(self.step(owner, given, 'reserve', units=[str(b2)]))
        self.assertIsNone(self.step(owner, given, 'issue'))
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.assertEqual(self.one('select count(*) from public.blood_requests where id = %s', held), 0)
        self.assertEqual(self.one("select status from public.blood_units where id = %s", b1), 'available')
        self.assertEqual(self.one('select patient_name from public.blood_requests where id = %s', given),
                         'Kamla Sharma', 'the issue record stays with the centre')
        self.assertEqual(self.one("select status from public.blood_units where id = %s", b2), 'issued')
        # the centre goes with its owner, bags and requests with it
        self.as_owner()
        self.q('delete from auth.users where id = %s', owner)
        self.assertEqual(self.one('select count(*) from public.blood_units where org_id = %s', o), 0)
        self.assertEqual(self.one('select count(*) from public.blood_requests where org_id = %s', o), 0)

    # ---- BB-10 · signed out -----------------------------------------------------------------------------
    def test_bb_10_signed_out_nothing_opens(self):
        owner, o = self.centre()
        self.as_anon()
        for sql in ('select public.blood_banks()', 'select public.my_blood_requests()'):
            self.assertIsNotNone(self.denied(sql))
            self.as_anon()
        self.assertIsNotNone(self.denied('select public.blood_stock(%s)', o))
        self.as_anon()
        self.assertIsNotNone(self.denied('select * from public.blood_units'))
