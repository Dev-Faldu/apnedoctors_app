"""Lab orders end to end (deep 06: M6, M7, DOOR, JOURNEY, REPORT, R16, R17; deep 14: L1–L6, COLROUTE, QFLAG, CHAIN;
LB-01 … LB-12): a patient sends the tests their doctor wrote to the one lab they choose; a test matches the lab's own
words only; the lab says yes for the slot and the price; the same code at the door; tubes with their barcodes, checked
on arrival, a rejected one re-collected free; results from the lab's own machines or typed as printed; the director's
delta line and Westgard's rules hold for a person; a critical value goes up the chain every 15 minutes nobody sees it;
the pathologist signs; the patient sees what the release rule lets through.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import uuid

from test_partners import ist_today
from test_pharmacy_orders import PharmacyOrders, ORS
from test_machines import a_key

LAB = {'lab_name': 'Pathcare Labs', 'city': 'Ahmedabad', 'licence': 'GJ-LAB-77', 'nabl_number': 'MC-4411'}
CBC = {'name': 'Complete blood count', 'also': ['CBC', 'Haemogram'], 'price_paise': 35000, 'tube': 'EDTA (purple)',
       'report_hours': 6, 'code': 'HGB', 'delta_pct': 20}
GLU = {'name': 'Glucose, fasting', 'also': ['FBS', 'Sugar fasting'], 'price_paise': 12000, 'tube': 'Fluoride (grey)',
       'fasting_hours': 10, 'code': 'GLU', 'critical_low': 40, 'critical_high': 450, 'critical_unit': 'mg/dL'}
TSH = {'name': 'TSH', 'price_paise': 40000, 'tube': 'Serum (yellow)', 'home': False}


def tomorrow():
    return (ist_today() + datetime.timedelta(days=1)).isoformat()


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(LabOrders):
        if name.startswith('test_lb_'):
            suite.addTest(LabOrders(name))
    return suite


class LabOrders(PharmacyOrders):
    # ---- helpers -------------------------------------------------------------------------------
    def lab(self, name='Pathcare Labs', city='Ahmedabad', tests=(CBC, GLU, TSH), owner=None):
        owner = self.apply('lab', {**LAB, 'lab_name': name, 'city': city}, owner=owner)
        o = self.org(owner)
        for t in tests:
            self.as_user(owner)
            self.call('select public.lab_test_save(%s, null, %s)', o, json.dumps(t))
        return owner, o

    def rx_with_tests(self, tests=('CBC', 'Sugar fasting', 'Vitamin D'), patient=None):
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
        self.call('select public.pad_save_rest(%s, %s, %s, null, %s, null)', rx, [], list(tests), [])
        self.as_user(doc_user)
        self.call('select public.pad_sign(%s)', rx)
        self.doc_user = doc_user
        return p, rx

    def send_lab(self, p, rx, o, how='lab', day=None, slot='07-09', address=None, pin=None, tests=None):
        self.as_user(p)
        return self.call('select public.lab_send(%s, %s, %s, %s, %s, %s, %s, %s)', rx, o, how, day or tomorrow(), slot,
                         address, pin, tests)['id']

    def lab_mine(self, p):
        self.as_user(p)
        return self.call('select public.my_lab_orders()')

    def ldetail(self, u, order):
        self.as_user(u)
        return self.call('select public.org_lab_order(%s)', order)

    def catalogue(self, u, o):
        self.as_user(u)
        return {t['name']: t['id'] for t in self.call('select public.lab_catalogue(%s)', o)['tests']}

    def accept_lab(self, u, order, o, match=None, day=None, slot='07-09'):
        cat = self.catalogue(u, o)
        rows = []
        for l in self.ldetail(u, order)['lines']:
            name = (match or {}).get(l['written'], l['name'])
            rows.append({'id': l['id'], 'test_id': cat.get(name)})
        self.as_user(u)
        return self.error('select public.lab_accept(%s, %s, %s, %s)', order, json.dumps(rows), day or tomorrow(), slot)

    def collect(self, u, order, tubes=None, code=None):
        self.as_user(u)
        return self.call('select public.lab_collect(%s, %s, %s)', order,
                         json.dumps(tubes or [{'barcode': 'PC-260412', 'tube': 'EDTA (purple)'},
                                              {'barcode': 'PC-260413', 'tube': 'Fluoride (grey)'}]), code)

    def receive_all(self, u, order, rejected=None):
        for s in self.ldetail(u, order)['samples']:
            if s['received_at']:
                continue
            bad = (rejected or {}).get(s['barcode'])
            self.as_user(u)
            self.call('select public.lab_receive(%s, %s, true, %s, %s)', s['id'], bad != 'volume', bad == 'haemolysed',
                      bad)

    def line_of(self, u, order, name):
        return next(l['id'] for l in self.ldetail(u, order)['lines'] if l['name'] == name)

    def result(self, u, line, name, value, unit=None, rng=None, flag=None):
        self.as_user(u)
        return self.call('select public.lab_result_save(%s, %s, %s, %s, %s, %s)', line, name, value, unit, rng, flag)

    def to_received(self, o_owner, o, rx_tests=('CBC', 'Sugar fasting'), patient=None):
        """A lab-visit order for CBC and fasting sugar, accepted, collected with the code and received."""
        p, rx = self.rx_with_tests(rx_tests, patient)
        order = self.send_lab(p, rx, o)
        self.assertIsNone(self.accept_lab(o_owner, order, o))
        code = self.lab_mine(p)[0]['code']
        n = self.__dict__.setdefault('tubes_used', 0)
        self.tubes_used = n + 1
        self.collect(o_owner, order, [{'barcode': f'PC-{260412 + 2 * n}', 'tube': 'EDTA (purple)'},
                                      {'barcode': f'PC-{260413 + 2 * n}', 'tube': 'Fluoride (grey)'}], code=code)
        self.receive_all(o_owner, order)
        return p, order

    # ---- LB-01 · the lab's own words, and labs for a patient ------------------------------------
    def test_lb_01_a_test_matches_only_the_lab_s_own_words_and_labs_are_never_ranked_by_who_pays(self):
        owner, o = self.lab()
        self.lab('City Diagnostics', 'Pune', tests=({**CBC, 'price_paise': 30000, 'also': []},))
        p, rx = self.rx_with_tests()
        self.as_user(p)
        labs = self.call('select public.order_labs(%s)', rx)
        # Pathcare does two of the three (CBC by its own other name, "Sugar fasting" likewise); City only knows its own
        # full name for the blood count, so "CBC" doesn't match there
        self.assertEqual([(x['name'], x['nabl'], x['home'], [t['name'] for t in x['tests']]) for x in labs],
                         [('Pathcare Labs', 'MC-4411', True, ['Complete blood count', 'Glucose, fasting', None]),
                          ('City Diagnostics', 'MC-4411', True, [None, None, None])])
        order = self.send_lab(p, rx, o, how='home', address='12 Park Street, Navrangpura', pin='380009')
        lines = self.ldetail(owner, order)['lines']
        self.assertEqual([(l['written'], l['name'], l['price_paise'], l['can_do']) for l in lines],
                         [('CBC', 'Complete blood count', 35000, True), ('Sugar fasting', 'Glucose, fasting', 12000, True),
                          ('Vitamin D', None, None, None)])
        self.as_user(owner)
        self.assertEqual(self.err('select public.lab_test_save(%s, null, %s)', o, json.dumps({**CBC, 'name': 'cbc  '})),
                         None, 'another test may be called CBC; matching then needs a person')
        self.as_user(p)
        self.assertEqual([t['name'] for t in self.call('select public.order_labs(%s)', rx)[0]['tests']],
                         [None, 'Glucose, fasting', None], 'two tests answer to CBC now, so the lab matches by hand')

    def test_lb_02_the_rules_for_sending(self):
        owner, o = self.lab()
        pharmacy_owner, shop = self.shop()
        p, rx = self.rx_with_tests()
        stranger = self.patient()
        self.as_user(stranger)
        self.assertEqual(self.err("select public.lab_send(%s, %s, 'lab', %s, '07-09')", rx, o, tomorrow()), 'not_found')
        self.as_user(p)
        self.assertEqual(self.err("select public.lab_send(%s, %s, 'lab', %s, '07-09')", rx, shop, tomorrow()),
                         'lab_unavailable')
        self.as_user(p)
        self.assertEqual(self.err("select public.lab_send(%s, %s, 'home', %s, '07-09')", rx, o, tomorrow()),
                         'field_invalid')
        self.as_user(p)
        self.assertEqual(self.err("select public.lab_send(%s, %s, 'lab', %s, '07-09')", rx, o,
                                  (ist_today() - datetime.timedelta(days=1)).isoformat()), 'slot_past')
        self.as_user(p)
        self.assertEqual(self.err("select public.lab_send(%s, %s, 'lab', %s, '07-09')", rx, o,
                                  (ist_today() + datetime.timedelta(days=15)).isoformat()), 'field_invalid')
        self.send_lab(p, rx, o)
        self.as_user(p)
        self.assertEqual(self.err("select public.lab_send(%s, %s, 'lab', %s, '09-11')", rx, o, tomorrow()),
                         'already_sent')
        # without a doctor: tests picked from the lab's own list, for themselves
        self.as_user(p)
        tsh = next(t['id'] for t in self.call('select public.lab_tests_of(%s)', o) if t['name'] == 'TSH')
        own = self.send_lab(p, None, o, tests=[tsh])
        mine = {m['id']: m for m in self.lab_mine(p)}
        self.assertEqual((mine[own]['doctor'], [l['name'] for l in mine[own]['lines']], mine[own]['total_paise']),
                         (None, ['TSH'], 40000))
        # consent first
        q = self.patient()
        self.as_owner()
        self.q("update public.consents set withdrawn_at = now() where user_id = %s", q)
        self.as_user(q)
        self.assertEqual(self.err("select public.lab_send(null, %s, 'lab', %s, '07-09', null, null, %s)", o, tomorrow(),
                                  [tsh]), 'consent_needed')

    def test_lb_03_the_lab_matches_by_hand_prices_from_its_own_list_and_home_needs_home_tests(self):
        owner, o = self.lab()
        counter = self.member(owner, o, 'counter', 'Meena')
        p, rx = self.rx_with_tests(('CBC', 'Thyroid profile'))
        order = self.send_lab(p, rx, o, how='home', address='12 Park Street, Navrangpura', pin='380009')
        cbc_line = next(l['id'] for l in self.ldetail(counter, order)['lines'] if l['written'] == 'CBC')
        cbc = self.catalogue(owner, o)['Complete blood count']
        self.as_user(counter)
        self.assertEqual(self.err('select public.lab_accept(%s, %s, %s, %s)', order,
                                  json.dumps([{'id': cbc_line, 'test_id': cbc}]), tomorrow(), '07-09'), 'lines_needed')
        self.assertEqual(self.accept_lab(counter, order, o, match={'Thyroid profile': 'TSH'})[0], 'not_home')
        self.assertIsNone(self.accept_lab(counter, order, o, match={'Thyroid profile': 'nothing'}))
        mine = self.lab_mine(p)[0]
        self.assertEqual((mine['status'], [(l['name'], l['can_do']) for l in mine['lines']], mine['total_paise']),
                         ('accepted', [('Complete blood count', True), (None, False)], 35000))
        self.assertRegex(mine['code'], '^[A-HJ-NP-Z2-9]{6}$')
        # declined, with the reason
        p2, rx2 = self.rx_with_tests(('Vitamin D',))
        o2 = self.send_lab(p2, rx2, o)
        self.as_user(counter)
        self.assertEqual(self.err("select public.lab_decline(%s, 'other')", o2), 'field_invalid')
        self.as_user(counter)
        self.call("select public.lab_decline(%s, 'no_test')", o2)
        self.assertEqual([(m['status'], m['declined_reason'], m['code']) for m in self.lab_mine(p2)],
                         [('declined', 'no_test', None)])

    def test_lb_04_the_same_code_at_the_door_and_the_patient_s_code_at_the_counter(self):
        owner, o = self.lab()
        collector = self.member(owner, o, 'collector', 'Sunita')
        other = self.member(owner, o, 'collector', 'Kavita')
        p, rx = self.rx_with_tests(('CBC',))
        order = self.send_lab(p, rx, o, how='home', address='12 Park Street, Navrangpura', pin='380009')
        self.accept_lab(owner, order, o)
        self.as_user(owner)
        self.call('select public.lab_assign(%s, %s)', order, collector)
        # the collector sees the visit with the same code, the tube and nothing of the tests
        self.as_user(collector)
        visits = self.call('select public.org_lab_orders(%s)', o)['orders']
        mine = self.lab_mine(p)[0]
        self.assertEqual([(v['for'], v['code'], v['tubes']) for v in visits], [('Kamla Sharma', mine['code'], ['EDTA (purple)'])])
        self.assertNotIn('tests', visits[0])
        self.assertNotIn('lines', self.ldetail(collector, order))
        self.as_user(other)
        self.assertEqual(self.call('select public.org_lab_orders(%s)', o)['orders'], [])
        self.as_user(other)
        self.assertEqual(self.err('select public.lab_collect(%s, %s)', order, '[{"barcode":"PC-1","tube":"EDTA"}]'),
                         'not_your_part')
        self.as_user(collector)
        self.call('select public.lab_on_way(%s)', order)
        self.assertEqual((self.lab_mine(p)[0]['collector'], bool(self.lab_mine(p)[0]['on_way_at'])), ('Sunita', True))
        self.as_user(collector)
        self.assertEqual(self.err('select public.lab_collect(%s, %s)', order, '[{"barcode":"x","tube":"EDTA"}]'),
                         'field_invalid')
        self.collect(collector, order, [{'barcode': 'pc-260412', 'tube': 'EDTA (purple)'}])
        self.assertEqual((self.lab_mine(p)[0]['status'], self.lab_mine(p)[0]['code']), ('collected', None))
        # at the lab: five wrong tries lock the code until the patient makes a new one; a barcode once only
        p2, rx2 = self.rx_with_tests(('CBC',))
        o2 = self.send_lab(p2, rx2, o)
        self.accept_lab(owner, o2, o)
        for left in (4, 3, 2, 1, 0):
            self.assertEqual(self.collect(owner, o2, code='AAAAAA')['tries_left'], left)
        self.as_user(owner)
        self.assertEqual(self.err('select public.lab_collect(%s, %s, %s)', o2, '[]', 'AAAAAA'), 'code_locked')
        self.as_user(p2)
        code = self.call('select public.lab_new_code(%s)', o2)['code']
        self.as_user(owner)
        self.assertEqual(self.err('select public.lab_collect(%s, %s, %s)', o2,
                                  '[{"barcode":"PC-260412","tube":"EDTA (purple)"}]', code.lower()), 'barcode_used')
        self.assertTrue(self.collect(owner, o2, [{'barcode': 'PC-260499', 'tube': 'EDTA (purple)'}],
                                     code[:3] + '-' + code[3:])['collected'])

    def test_lb_05_each_tube_checked_on_arrival_and_a_rejected_one_re_collected_free(self):
        owner, o = self.lab()
        tech = self.member(owner, o, 'technician', 'Ravi')
        counter = self.member(owner, o, 'counter', 'Meena')
        p, rx = self.rx_with_tests(('CBC', 'Sugar fasting'))
        order = self.send_lab(p, rx, o)
        self.accept_lab(owner, order, o)
        self.collect(owner, order, code=self.lab_mine(p)[0]['code'])
        s = self.ldetail(tech, order)['samples'][0]
        self.as_user(counter)
        self.assertEqual(self.err('select public.lab_receive(%s, true, true, false)', s['id']), 'not_your_part')
        self.as_user(tech)
        self.assertEqual(self.err('select public.lab_receive(%s, null, true, false)', s['id']), 'checks_needed')
        self.receive_all(tech, order, rejected={'PC-260413': 'haemolysed'})
        mine = self.lab_mine(p)[0]
        self.assertEqual((mine['status'], mine['rejected']),
                         ('recollect', [{'tube': 'Fluoride (grey)', 'why': 'haemolysed', 'words': None}]))
        self.assertRegex(mine['code'], '^[A-HJ-NP-Z2-9]{6}$')
        self.assertEqual(mine['total_paise'], 47000, 'the re-collection costs nothing more')
        self.collect(owner, order, [{'barcode': 'PC-260414', 'tube': 'Fluoride (grey)'}], code=mine['code'])
        self.receive_all(tech, order)
        self.assertEqual(self.lab_mine(p)[0]['status'], 'received')

    def test_lb_06_results_from_the_lab_s_own_machines_matched_by_barcode_and_code_once(self):
        owner, o = self.lab()
        p, order = self.to_received(owner, o)
        self.as_user(owner)
        box = self.call('select public.make_bridge_code()')['code']
        self.as_role('service_role')
        b = self.call('select public.bridge_pair(%s, %s, %s)', box, a_key(), 'Lab bench box')['bridge']

        def item(sample, code, value, unit, rng, flag, name):
            return {'id': str(uuid.uuid4()), 'kind': 'reading', 'protocol': 'astm', 'machine': 'Analyser^XN^SN1',
                    'sample': sample, 'code': code, 'name': name, 'value': value, 'unit': unit, 'range': rng,
                    'flag': flag, 'status': 'F', 'at': '20261224101400'}
        items = [item('PC260412', 'HGB', '13.1', 'g/dL', '12-15', 'N', 'Haemoglobin'),
                 item('PC-260413', 'GLU', '112', 'mg/dL', '70-99', 'H', 'Glucose, fasting'),
                 item('PC-999999', 'GLU', '90', 'mg/dL', '70-99', '', 'Glucose, fasting'),   # another tube
                 item('PC-260412', 'PLT', '250', '10^3/uL', '150-400', '', 'Platelets')]     # a code it doesn't map
        self.as_role('service_role')
        self.call('select public.bridge_ingest(%s, %s)', b, json.dumps(items))
        self.as_user(owner)
        self.assertEqual(self.call('select public.lab_pull(%s)', order)['pulled'], 2)
        self.as_user(owner)
        self.assertEqual(self.call('select public.lab_pull(%s)', order)['pulled'], 0, 'each machine result once')
        d = self.ldetail(owner, order)
        self.assertEqual((d['status'], sorted((r['name'], r['value'], r['unit'], r['range'], r['flag'], r['source'])
                                             for r in d['results'])),
                         ('testing', [('Glucose, fasting', '112', 'mg/dL', '70-99', 'H', 'machine'),
                                      ('Haemoglobin', '13.1', 'g/dL', '12-15', 'N', 'machine')]))

    def test_lb_07_a_value_past_the_director_s_own_delta_line_is_held_for_a_person(self):
        owner, o = self.lab()
        path = self.member(owner, o, 'pathologist', 'Neha')
        tech = self.member(owner, o, 'technician', 'Ravi')
        p, first = self.to_received(owner, o, ('CBC',))
        self.result(tech, self.line_of(tech, first, 'Complete blood count'), 'Haemoglobin', '13.0', 'g/dL', '12-15')
        self.as_user(path)
        self.call('select public.lab_sign(%s)', first)
        _, second = self.to_received(owner, o, ('CBC',), patient=p)
        line = self.line_of(tech, second, 'Complete blood count')
        r = self.result(tech, line, 'Haemoglobin', '9.8', 'g/dL', '12-15', 'L')
        self.assertEqual((r['held'], r['held_pct'], r['held_from']), (True, 25, '13.0'))
        self.as_user(path)
        self.assertEqual(self.err('select public.lab_sign(%s)', second), 'results_held')
        self.as_user(tech)
        self.assertEqual(self.err('select public.lab_release(%s)', r['id']), 'not_your_part')
        self.as_user(path)
        self.call('select public.lab_release(%s)', r['id'])
        self.as_user(path)
        self.assertEqual(self.call('select public.lab_sign(%s)', second)['status'], 'signed')
        # another person's earlier value never counts
        _, third = self.to_received(owner, o, ('CBC',))
        self.assertFalse(self.result(tech, self.line_of(tech, third, 'Complete blood count'), 'Haemoglobin', '9.0',
                                     'g/dL')['held'])

    def test_lb_08_westgard_s_rules_hold_a_test_until_its_next_run_passes(self):
        owner, o = self.lab()
        tech = self.member(owner, o, 'technician', 'Ravi')
        path = self.member(owner, o, 'pathologist', 'Neha')
        glu = self.catalogue(owner, o)['Glucose, fasting']

        def run(level, value, mean=100, sd=2):
            self.as_user(tech)
            return self.call('select public.lab_qc_add(%s, %s, %s::numeric, %s::numeric, %s::numeric)', glu, level,
                             value, mean, sd)
        self.assertIsNone(run(1, 100.5)['rule'])
        self.assertEqual(run(1, 104.5)['rule'], '1-2s')                   # a warning only
        self.assertFalse(run(1, 99)['held'])
        self.assertEqual(run(1, 107)['rule'], '1-3s')
        self.assertTrue(self.ldetail_qc(owner, o, 'Glucose, fasting'))
        p, order = self.to_received(owner, o, ('Sugar fasting',))
        self.result(tech, self.line_of(tech, order, 'Glucose, fasting'), 'Glucose, fasting', '96', 'mg/dL', '70-99')
        self.as_user(path)
        self.assertEqual(self.err('select public.lab_sign(%s)', order), 'qc_held')
        self.assertFalse(run(1, 100)['held'], 'the next run of that level passes')
        self.assertEqual(run(1, 104.2)['rule'], '1-2s')
        self.assertEqual(run(1, 104.4)['rule'], '2-2s')
        run(1, 100)
        self.assertEqual(run(2, 195, mean=200, sd=2)['rule'], '1-2s')     # level 2 low …
        self.assertEqual(run(1, 104.1)['rule'], 'R-4s')                    # … level 1 high within the hour
        run(2, 200, mean=200, sd=2)
        run(1, 100)
        for v in (102.2, 102.4, 102.1):
            run(1, v)
        self.assertEqual(run(1, 102.3)['rule'], '4-1s')
        run(1, 100)
        for v in (100.5, 100.4, 100.6, 100.3, 100.2, 100.8, 100.1, 100.9, 100.7):
            run(1, v)
        self.assertEqual(run(1, 100.5)['rule'], '10x')
        run(1, 99.5)
        self.as_user(path)
        self.assertEqual(self.call('select public.lab_sign(%s)', order)['status'], 'signed')

    def ldetail_qc(self, u, o, name):
        self.as_user(u)
        return next(t['held'] for t in self.call('select public.org_lab_qc(%s)', o) if t['name'] == name)

    def test_lb_09_only_a_pathologist_signs_once_everything_is_in(self):
        owner, o = self.lab()
        tech = self.member(owner, o, 'technician', 'Ravi')
        path = self.member(owner, o, 'pathologist', 'Neha')
        p, order = self.to_received(owner, o)
        self.result(tech, self.line_of(tech, order, 'Complete blood count'), 'Haemoglobin', '13.1', 'g/dL', '12-15')
        self.as_user(path)
        self.assertEqual(self.err('select public.lab_sign(%s)', order), 'results_missing')
        self.result(tech, self.line_of(tech, order, 'Glucose, fasting'), 'Glucose, fasting', '112', 'mg/dL', '70-99',
                    'H')
        for u in (tech, owner):
            self.as_user(u)
            self.assertEqual(self.err('select public.lab_sign(%s)', order), 'not_your_part')
        self.as_user(path)
        self.call('select public.lab_sign(%s)', order)
        mine = self.lab_mine(p)[0]
        self.assertEqual((mine['status'], mine['signer']), ('signed', 'Neha'))
        self.as_user(tech)
        self.assertEqual(self.err('select public.lab_result_save(%s, %s, %s)',
                                  self.line_of(tech, order, 'Glucose, fasting'), 'Glucose, fasting', '90'), 'too_late')
        # an owner who is a verified doctor signs too (the application names no pathologist)
        doc_owner, _ = self.doctor('Meera Iyer')
        _, o2 = self.lab('Iyer Path Lab', owner=doc_owner)
        p2, order2 = self.to_received(doc_owner, o2, ('CBC',))
        self.result(doc_owner, self.line_of(doc_owner, order2, 'Complete blood count'), 'Haemoglobin', '12.9', 'g/dL')
        self.as_user(doc_owner)
        self.assertEqual(self.call('select public.lab_sign(%s)', order2)['status'], 'signed')
        self.assertEqual(self.lab_mine(p2)[0]['signer'], 'Meera Sharma')

    def test_lb_10_the_release_rule_in_range_at_once_marked_with_the_note_or_after_24_hours(self):
        owner, o = self.lab()
        tech = self.member(owner, o, 'technician', 'Ravi')
        path = self.member(owner, o, 'pathologist', 'Neha')
        p, order = self.to_received(owner, o)
        self.result(tech, self.line_of(tech, order, 'Complete blood count'), 'Haemoglobin', '13.1', 'g/dL', '12-15', 'N')
        self.result(tech, self.line_of(tech, order, 'Glucose, fasting'), 'Glucose, fasting', '112', 'mg/dL', '70-99', 'H')
        self.assertEqual(self.lab_mine(p)[0]['results'], [], 'nothing before the signature')
        self.as_user(path)
        self.call('select public.lab_sign(%s)', order)
        mine = self.lab_mine(p)[0]
        self.assertEqual(([r['name'] for r in mine['results']], mine['waiting'], mine['doctor']),
                         (['Haemoglobin'], 1, 'Asha Rao'))
        self.assertIsNotNone(mine['release_at'])
        # the doctor sees everything and writes her note, which lets the rest through
        self.as_user(self.doc_user)
        reports = self.call('select public.my_lab_reports()')
        self.assertEqual([(x['for'], len(x['results']), x['note']) for x in reports], [('Kamla Sharma', 2, None)])
        stranger, _ = self.doctor('Iyer Rao')
        self.as_user(stranger)
        self.assertEqual(self.err('select public.lab_note(%s, %s)', order, 'Looks fine'), 'not_your_part')
        self.as_user(self.doc_user)
        self.call('select public.lab_note(%s, %s)', order, 'Sugar is a little high. Let us talk at your next visit.')
        mine = self.lab_mine(p)[0]
        self.assertEqual(([r['name'] for r in mine['results']], mine['waiting'], mine['release_at']),
                         (['Haemoglobin', 'Glucose, fasting'], 0, None))
        # without a note: after 24 hours
        p2, o2 = self.to_received(owner, o, ('Sugar fasting',))
        self.result(tech, self.line_of(tech, o2, 'Glucose, fasting'), 'Glucose, fasting', '130', 'mg/dL', '70-99', 'H')
        self.as_user(path)
        self.call('select public.lab_sign(%s)', o2)
        self.assertEqual(self.lab_mine(p2)[0]['waiting'], 1)
        self.as_owner()
        self.q("update public.lab_orders set signed_at = now() - interval '25 hours' where id = %s", o2)
        self.assertEqual([r['value'] for r in self.lab_mine(p2)[0]['results']], ['130'])
        # booked without a doctor: all at once
        p3 = self.patient()
        self.as_user(p3)
        glu = next(t['id'] for t in self.call('select public.lab_tests_of(%s)', o) if t['name'] == 'Glucose, fasting')
        o3 = self.send_lab(p3, None, o, tests=[glu])
        self.accept_lab(owner, o3, o)
        self.collect(owner, o3, [{'barcode': 'PC-300001', 'tube': 'Fluoride (grey)'}], code=self.lab_mine(p3)[0]['code'])
        self.receive_all(owner, o3)
        self.result(tech, self.line_of(tech, o3, 'Glucose, fasting'), 'Glucose, fasting', '140', 'mg/dL', '70-99', 'H')
        self.as_user(path)
        self.call('select public.lab_sign(%s)', o3)
        self.assertEqual(([r['value'] for r in self.lab_mine(p3)[0]['results']], self.lab_mine(p3)[0]['waiting']),
                         (['140'], 0))

    def test_lb_11_a_critical_value_goes_up_the_chain_every_15_minutes_until_someone_sees_it(self):
        owner, o = self.lab()
        tech = self.member(owner, o, 'technician', 'Ravi')
        path = self.member(owner, o, 'pathologist', 'Neha')
        counter = self.member(owner, o, 'counter', 'Meena')
        p, order = self.to_received(owner, o, ('Sugar fasting',))
        line = self.line_of(tech, order, 'Glucose, fasting')
        r = self.result(tech, line, 'Glucose, fasting', '32', 'mg/dL', '70-99', 'LL')
        self.assertTrue(r['critical'])
        self.as_user(tech)
        self.assertEqual(self.err('select public.lab_result_save(%s, %s, %s, %s)', line, 'Glucose, fasting', '33',
                                  'mg/dL'), 'critical_kept')
        self.as_user(self.doc_user)
        crit = self.call('select public.my_criticals()')
        self.assertEqual([(c['step'], c['for'], c['result']['value'], c['phone']) for c in crit],
                         [('doctor', 'Kamla Sharma', '32', None)])
        # nobody sees it: the pathologist, the owner, then a call to the patient
        self.as_user(path)
        self.assertEqual(self.err('select public.critical_seen(%s)', crit[0]['id']), 'not_your_part')
        start = datetime.datetime.now(datetime.timezone.utc)
        for minutes, step in ((16, 'pathologist'), (32, 'owner'), (48, 'patient'), (64, 'patient')):
            self.as_owner()
            self.q('select private.lab_chain_step(%s)', start + datetime.timedelta(minutes=minutes))
            self.as_user(owner)
            self.assertEqual(self.call('select public.org_criticals(%s)', o)[0]['step'], step)
        self.as_user(counter)
        c = self.call('select public.org_criticals(%s)', o)[0]
        self.assertEqual(c['phone'], self.phone_of(p))
        self.as_user(tech)
        self.assertIsNone(self.call('select public.org_criticals(%s)', o)[0]['phone'], 'only those who call')
        self.as_user(counter)
        self.call('select public.critical_seen(%s)', c['id'])
        self.as_user(owner)
        log = self.call('select public.org_criticals(%s)', o)[0]['log']
        self.assertEqual([(x['kind'], x['step'], x['who']) for x in log],
                         [('alerted', 'doctor', 'Asha Rao'), ('alerted', 'pathologist', None),
                          ('alerted', 'owner', None), ('alerted', 'patient', None), ('called', 'patient', 'Meena')])
        # the patient sees it once someone has seen it and the doctor's note or 24 hours have come
        self.as_user(path)
        self.call('select public.lab_sign(%s)', order)
        self.assertEqual(self.lab_mine(p)[0]['waiting'], 1)
        self.as_user(self.doc_user)
        self.call('select public.lab_note(%s, %s)', order, 'Please come in today.')
        self.assertEqual([x['value'] for x in self.lab_mine(p)[0]['results']], ['32'])

    def test_lb_11b_the_ordering_doctor_sees_it_first_and_the_chain_stops(self):
        owner, o = self.lab()
        tech = self.member(owner, o, 'technician', 'Ravi')
        p, order = self.to_received(owner, o, ('Sugar fasting',))
        self.result(tech, self.line_of(tech, order, 'Glucose, fasting'), 'Glucose, fasting', '480', 'mg/dL')
        self.as_user(self.doc_user)
        cid = self.call('select public.my_criticals()')[0]['id']
        self.as_user(self.doc_user)
        self.call('select public.critical_seen(%s)', cid)
        self.as_owner()
        self.q("select private.lab_chain_step(now() + interval '1 hour')")
        self.as_user(owner)
        c = self.call('select public.org_criticals(%s)', o)[0]
        self.assertEqual((c['step'], c['acked_name'], [x['kind'] for x in c['log']]), ('doctor', 'Asha Rao',
                                                                                         ['alerted', 'seen']))
        # a value in another unit is never compared with the list
        _, o2 = self.to_received(owner, o, ('Sugar fasting',))
        self.assertFalse(self.result(tech, self.line_of(tech, o2, 'Glucose, fasting'), 'Glucose, fasting', '2.0',
                                     'mmol/L')['critical'])

    def test_lb_12_each_role_its_own_part_and_everything_goes_with_the_account(self):
        owner, o = self.lab()
        collector = self.member(owner, o, 'collector', 'Sunita')
        counter = self.member(owner, o, 'counter', 'Meena')
        self.as_user(counter)
        self.assertEqual(self.err('select public.lab_test_save(%s, null, %s)', o, json.dumps(GLU)), 'not_your_part')
        self.as_user(collector)
        self.assertEqual(self.err('select public.lab_catalogue(%s)', o), 'not_your_part')
        pharmacy_owner, shop = self.shop()
        self.as_user(pharmacy_owner)
        self.assertEqual(self.err('select public.org_lab_orders(%s)', shop), 'not_your_part')
        stranger = self.patient()
        self.as_user(stranger)
        self.assertEqual(self.err('select public.org_lab_orders(%s)', o), 'not_in_org')
        p, order = self.to_received(owner, o)
        self.as_user(stranger)
        self.assertEqual(self.lab_mine(stranger), [])
        for t in ('lab_tests', 'lab_orders', 'lab_order_lines', 'lab_samples', 'lab_results', 'lab_qc',
                  'lab_criticals', 'lab_critical_log'):
            self.as_role('authenticated')
            self.assertTrue(self.denied(f'select * from public.{t}'), t)
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.lab_orders'), 0)
        self.assertEqual(self.one('select count(*) from public.lab_samples'), 0)
