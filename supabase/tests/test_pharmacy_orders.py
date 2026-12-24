"""Pharmacy orders end to end (deep 04: V15, M4, PICKUP; deep 14: Q3, Q4, Q5; PO-01 … PO-12): a patient sends a signed
prescription to a pharmacy they choose; its pharmacist checks it and prices each line (never above the MRP); a swap is
only asked, the same salt, strength and form, never against the doctor's "no substitute", and only the patient
decides; packed with batch and expiry; handed over with the patient's one-time code; Schedule H1 lines fill the
register. Each role sees only its own part.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json

from test_partners import Partners, ALPHABET, ist_today

ORS = {'name': 'ORS sachet', 'amount': 1, 'unit': 'sachet', 'schedule': 'fixed', 'morning': True, 'afternoon': True,
       'night': True, 'food': 'any', 'days': 3}
AZI = {'name': 'Azithral 500 tablet', 'amount': 1, 'unit': 'tablet', 'schedule': 'fixed', 'morning': True,
       'food': 'after', 'days': 3}


def soon(hours=3):
    return (datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(hours=hours)).isoformat()


def next_month(n=6):
    t = ist_today()
    m = t.month - 1 + n
    return f'{t.year + m // 12}-{m % 12 + 1:02d}'


class PharmacyOrders(Partners):
    # ---- helpers -------------------------------------------------------------------------------
    def signed_rx(self, items=(ORS, AZI), no_swap=None, patient=None):
        """A visit with Dr Asha Rao, its prescription written and signed; returns (patient, prescription id)."""
        doc_user, d = self.doctor()
        p = patient or self.patient()
        v = self.today_visit(p, d, 3, status='booked', minutes_ago=5)
        for to in ('called', 'in_room'):
            self.as_user(doc_user)
            self.call('select public.advance_visit(%s, %s)', v, to)
        self.as_user(doc_user)
        rx = self.call('select public.pad_open(%s)', v)['id']
        for it in items:
            self.as_user(doc_user)
            self.call('select public.pad_save_item(%s, %s)', rx, json.dumps(it))
        if no_swap:
            self.as_owner()
            item = self.one('select id from public.prescription_items where prescription_id = %s and name = %s',
                            rx, no_swap)
            self.as_user(doc_user)
            self.call('select public.pad_no_swap(%s, true)', item)
        self.as_user(doc_user)
        self.call('select public.pad_sign(%s)', rx)
        self.doc_user = doc_user
        return p, rx

    def shop(self, name='Shree Medical', city='Ahmedabad'):
        owner = self.apply(details={'store_name': name, 'city': city, 'drug_licence_20': 'GJ-AHD-20B-1182',
                                    'drug_licence_21': 'GJ-AHD-21B-1182', 'pharmacist_registration': 'GPC 44102',
                                    'gstin': '24ABCDE1234F1Z5'})
        return owner, self.org(owner)

    def send(self, p, rx, o, how='pickup', address=None, pin=None):
        self.as_user(p)
        return self.call('select public.send_order(%s, %s, %s, %s, %s)', rx, o, how, address, pin)['id']

    def mine(self, p):
        self.as_user(p)
        return self.call('select public.my_orders()')

    def detail(self, u, order):
        self.as_user(u)
        return self.call('select public.org_order(%s)', order)

    def lines(self, u, order):
        return {l['name']: l for l in self.detail(u, order)['lines']}

    def accept(self, u, order, prices=None, ready=None):
        """Has every line: 2 packs at MRP ₹90.00, sold at ₹85.50, unless told otherwise."""
        rows = []
        for l in self.detail(u, order)['lines']:
            have, mrp, price = (prices or {}).get(l['name'], (True, 9000, 8550))
            rows.append({'id': l['id'], 'have': have, 'packs': 2, 'mrp_paise': mrp, 'price_paise': price})
        self.as_user(u)
        return self.error('select public.order_accept(%s, %s, %s)', order, json.dumps(rows), ready or soon())

    def ready(self, u, order, h1=(), expiry=None):
        rows = [{'id': l['id'], 'batch': 'B23K9', 'expiry': expiry or next_month(), 'h1': l['name'] in h1}
                for l in self.detail(u, order)['lines'] if l['have']]
        self.as_user(u)
        return self.error('select public.order_ready(%s, %s)', order, json.dumps(rows))

    def hand(self, u, order, code):
        self.as_user(u)
        return self.call('select public.order_hand_over(%s, %s)', order, code)

    def word(self, sql, *args):
        e = self.error(sql, *args)
        return e[0] if e else None

    def offer(self, u, line, salt='azithromycin', strength='500 mg', form='tablet', name='Azee 500 tablet',
              swap=('Azithromycin', '500mg', 'Tablet'), mrp=7000, price=6500):
        self.as_user(u)
        return self.word('select public.order_offer_swap(%s, %s, %s, %s, %s, %s, %s, %s, %s, %s)',
                         line, salt, strength, form, name, *swap, mrp, price)

    # ---- PO-01 · send ---------------------------------------------------------------------------
    def test_po_01_pharmacies_by_name_and_a_signed_prescription_sent_to_one(self):
        owner, o = self.shop()
        self.shop('Apollo Pharmacy', 'Pune')
        self.apply('lab', {'lab_name': 'Pathcare Labs', 'city': 'Ahmedabad', 'licence': 'GJ-LAB-77'})
        p, rx = self.signed_rx()
        self.as_user(p)
        listed = self.call('select public.order_pharmacies()')
        self.assertEqual([(x['name'], x['city'], x['delivers']) for x in listed],
                         [('Apollo Pharmacy', 'Pune', False), ('Shree Medical', 'Ahmedabad', False)])
        self.as_user(p)
        self.assertEqual([x['name'] for x in self.call("select public.order_pharmacies('ahmedab')")], ['Shree Medical'])
        order = self.send(p, rx, o)
        mine = self.mine(p)
        self.assertEqual([(m['status'], m['how'], m['pharmacy']['name'], m['doctor'], m['code']) for m in mine],
                         [('sent', 'pickup', 'Shree Medical', 'Asha Rao', None)])
        self.assertEqual([(l['name'], l['have'], l['no_swap']) for l in mine[0]['lines']],
                         [('ORS sachet', None, False), ('Azithral 500 tablet', None, False)])
        self.as_user(owner)
        q3 = self.call('select public.org_orders(%s)', o)
        self.assertEqual([(x['id'], x['status'], x['for'], x['lines']) for x in q3['orders']],
                         [(str(order), 'sent', 'Kamla', 2)])

    def test_po_02_the_rules_for_sending(self):
        owner, o = self.shop()
        p, rx = self.signed_rx()
        stranger = self.patient()
        self.as_user(stranger)
        self.assertEqual(self.word("select public.send_order(%s, %s, 'pickup')", rx, o), 'not_found')
        lab = self.org(self.apply('lab', {'lab_name': 'Pathcare Labs', 'licence': 'GJ-LAB-77'}))
        self.as_user(p)
        self.assertEqual(self.word("select public.send_order(%s, %s, 'pickup')", rx, lab),
                         'pharmacy_unavailable')
        self.as_user(p)
        self.assertEqual(self.word("select public.send_order(%s, %s, 'delivery', '12 Park Street, Navrangpura', "
                                   "'380009')", rx, o), 'no_delivery')
        self.as_user(owner)
        self.call('select public.org_set_delivers(%s, true)', o)
        for addr, pin, detail in [('short', '380009', 'address'), ('12 Park Street, Navrangpura', '080009', 'pincode')]:
            self.as_user(p)
            self.assertEqual(self.error("select public.send_order(%s, %s, 'delivery', %s, %s)", rx, o, addr, pin),
                             ('field_invalid', detail))
        # a draft isn't sent
        doc_user, d = self.doctor('Kiran Desai')
        v = self.today_visit(p, d, 4, status='booked', minutes_ago=5)
        for to in ('called', 'in_room'):
            self.as_user(doc_user)
            self.call('select public.advance_visit(%s, %s)', v, to)
        self.as_user(doc_user)
        draft = self.call('select public.pad_open(%s)', v)['id']
        self.as_user(p)
        self.assertEqual(self.word("select public.send_order(%s, %s, 'pickup')", draft, o), 'not_signed')
        # a lapsed required licence: not listed, nothing sent
        self.as_user(owner)
        self.call("select public.save_org_licence(%s, 'drug_licence_21', 'GJ-AHD-21B-1182', %s)", o,
                  ist_today() - datetime.timedelta(days=2))
        self.as_user(p)
        self.assertEqual(self.call('select public.order_pharmacies()'), [])
        self.as_user(p)
        self.assertEqual(self.word("select public.send_order(%s, %s, 'pickup')", rx, o), 'pharmacy_paused')
        # signed out, no care consent
        self.as_anon()
        self.assertIsNotNone(self.word("select public.send_order(%s, %s, 'pickup')", rx, o))
        self.as_user(p)
        self.call("select public.withdraw_consent('care')")
        self.as_user(p)
        self.assertEqual(self.word("select public.send_order(%s, %s, 'pickup')", rx, o), 'consent_needed')

    def test_po_02_a_teen_needs_their_parents_yes(self):
        owner, o = self.shop()
        t = self.teen('919811112222')
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted' where id = %s", t)
        self.agreed(t, gender=None)
        _, rx = self.signed_rx(patient=t)
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'expired' where id = %s", t)
        self.as_user(t)
        self.assertEqual(self.word("select public.send_order(%s, %s, 'pickup')", rx, o), 'parent_needed')
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted' where id = %s", t)
        self.send(t, rx, o)

    def test_po_03_one_live_order_per_prescription(self):
        _, o = self.shop()
        _, o2 = self.shop('Apollo Pharmacy')
        p, rx = self.signed_rx()
        first = self.send(p, rx, o)
        self.as_user(p)
        self.assertEqual(self.word("select public.send_order(%s, %s, 'pickup')", rx, o2), 'already_sent')
        self.as_user(p)
        self.call('select public.cancel_order(%s)', first)
        self.send(p, rx, o2)
        self.assertEqual([(m['pharmacy']['name'], m['status']) for m in self.mine(p)],
                         [('Apollo Pharmacy', 'sent'), ('Shree Medical', 'cancelled')])

    # ---- PO-04 · the pharmacist checks it -------------------------------------------------------
    def test_po_04_only_the_pharmacist_or_owner_checks_it_and_prices_never_above_mrp(self):
        owner, o = self.shop()
        pharmacist = self.member(owner, o, 'pharmacist', 'Nisha')
        counter = self.member(owner, o, 'counter', 'Meena')
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.as_user(counter)
        self.assertEqual(self.word("select public.order_accept(%s, '[]', %s)", order, soon()), 'not_your_part')
        self.assertEqual(self.accept(pharmacist, order, ready=(datetime.datetime.now(datetime.timezone.utc)
                                                                - datetime.timedelta(hours=1)).isoformat()),
                         ('field_invalid', 'ready_by'))
        self.assertEqual(self.accept(pharmacist, order, {'ORS sachet': (True, 2000, 2100)}), ('above_mrp', None))
        self.assertEqual(self.accept(pharmacist, order, {'ORS sachet': (False, None, None),
                                                         'Azithral 500 tablet': (False, None, None)}),
                         ('nothing_to_give', None))
        self.assertIsNone(self.accept(pharmacist, order, {'ORS sachet': (False, None, None),
                                                          'Azithral 500 tablet': (True, 11900, 11000)}))
        m = self.mine(p)[0]
        self.assertEqual(m['status'], 'accepted')
        self.assertEqual([(l['name'], l['have'], l['packs'], l['mrp_paise'], l['price_paise']) for l in m['lines']],
                         [('ORS sachet', False, None, None, None), ('Azithral 500 tablet', True, 2, 11900, 11000)])
        self.assertEqual(m['total_paise'], 2 * 11000)  # PO-13: the price is per pack
        self.assertIsNotNone(m['ready_by'])

    def test_po_05_declined_with_its_reason(self):
        owner, o = self.shop()
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.as_user(owner)
        self.assertEqual(self.error("select public.order_decline(%s, 'other')", order), ('field_invalid', 'words'))
        self.as_user(owner)
        self.call("select public.order_decline(%s, 'schedule_x')", order)
        m = self.mine(p)[0]
        self.assertEqual((m['status'], m['declined_reason'], m['declined_words']), ('declined', 'schedule_x', None))
        self.as_user(owner)
        self.assertEqual(self.word("select public.order_decline(%s, 'other', 'Closed today')", order), 'not_open')

    # ---- PO-06 · M4: a swap, only asked ---------------------------------------------------------
    def test_po_06_a_swap_is_the_same_salt_strength_and_form_and_only_the_patient_decides(self):
        owner, o = self.shop()
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.accept(owner, order)
        azi = self.lines(owner, order)['Azithral 500 tablet']['id']
        self.assertEqual(self.offer(owner, azi, swap=('Azithromycin', '250 mg', 'tablet')), 'swap_not_same')
        self.assertEqual(self.offer(owner, azi, swap=('Azithromycin', '500 mg', 'suspension')), 'swap_not_same')
        self.assertEqual(self.offer(owner, azi, name='Azithral 500 Tablet'), 'field_invalid')
        self.assertEqual(self.offer(owner, azi, mrp=7000, price=7100), 'above_mrp')
        self.assertIsNone(self.offer(owner, azi))
        self.assertEqual(self.offer(owner, azi), 'already_asked')
        line = {l['name']: l for l in self.mine(p)[0]['lines']}['Azithral 500 tablet']
        self.assertEqual({k: line['swap'][k] for k in ('name', 'salt', 'strength', 'form', 'price_paise', 'state')},
                         {'name': 'Azee 500 tablet', 'salt': 'azithromycin', 'strength': '500 mg', 'form': 'tablet',
                          'price_paise': 6500, 'state': 'asked'})
        # nothing is packed while it waits; the pharmacy can't answer for the patient
        self.assertEqual(self.ready(owner, order), ('swap_waiting', None))
        self.as_user(owner)
        self.assertEqual(self.word('select public.order_answer_swap(%s, true)', azi), 'not_found')
        self.as_user(p)
        self.call('select public.order_answer_swap(%s, true)', azi)
        self.as_user(p)
        self.assertEqual(self.word('select public.order_answer_swap(%s, false)', azi), 'nothing_asked')
        self.assertEqual(self.mine(p)[0]['total_paise'], 2 * 8550 + 2 * 6500)
        self.assertIsNone(self.ready(owner, order))

    def test_po_07_never_against_the_doctors_no_substitute(self):
        owner, o = self.shop()
        p, rx = self.signed_rx(no_swap='Azithral 500 tablet')
        order = self.send(p, rx, o)
        self.accept(owner, order)
        lines = self.lines(owner, order)
        self.assertTrue(lines['Azithral 500 tablet']['no_swap'])
        self.assertEqual(self.offer(owner, lines['Azithral 500 tablet']['id']), 'no_swap')
        self.assertIsNone(self.offer(owner, lines['ORS sachet']['id'], salt='oral rehydration salts', strength='21 g',
                                     form='sachet', name='Electral sachet',
                                     swap=('Oral rehydration salts', '21g', 'Sachet')))
        # once signed, the doctor's word can't change
        self.as_owner()
        item = self.one('select id from public.prescription_items where prescription_id = %s and name = %s',
                        rx, 'ORS sachet')
        self.as_user(self.doc_user)
        self.assertEqual(self.word('select public.pad_no_swap(%s, true)', item), 'already_signed')

    # ---- PO-08 · packed, with batch, expiry and the code ----------------------------------------
    def test_po_08_packed_with_batch_and_expiry_and_a_one_time_code_for_the_patient_only(self):
        owner, o = self.shop()
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.accept(owner, order)
        self.assertEqual(self.ready(owner, order, expiry=f'{ist_today():%Y-%m}'), ('expired', None))
        rows = [{'id': l['id'], 'batch': '', 'expiry': next_month()} for l in self.detail(owner, order)['lines']]
        self.as_user(owner)
        self.assertEqual(self.error('select public.order_ready(%s, %s)', order, json.dumps(rows)),
                         ('field_invalid', 'batch'))
        self.assertIsNone(self.ready(owner, order))
        m = self.mine(p)[0]
        self.assertEqual(m['status'], 'ready')
        self.assertEqual(len(m['code']), 6)
        self.assertTrue(set(m['code']) <= ALPHABET)
        self.assertNotIn('"code"', json.dumps(self.detail(owner, order)))
        self.assertNotIn(m['code'], json.dumps(self.detail(owner, order)))
        self.as_user(owner)
        self.assertNotIn(m['code'], json.dumps(self.call('select public.org_orders(%s)', o)))

    # ---- PO-09 · handover with the code, and the H1 register ------------------------------------
    def test_po_09_handed_over_with_the_code_as_typed_and_h1_fills_the_register(self):
        owner, o = self.shop()
        counter = self.member(owner, o, 'counter', 'Meena')
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.accept(owner, order)
        self.ready(owner, order, h1=('Azithral 500 tablet',))
        code = self.mine(p)[0]['code']
        self.assertEqual(self.hand(counter, order, 'ZZZZZZ'), {'handed': False, 'tries_left': 4})
        self.assertEqual(self.hand(counter, order, (code[:3] + '-' + code[3:]).lower()), {'handed': True})
        m = self.mine(p)[0]
        self.assertEqual((m['status'], m['code']), ('handed_over', None))
        self.as_user(owner)
        reg = self.call('select public.org_h1_register(%s)', o)
        self.assertEqual([(r['patient_name'], r['prescriber_name'], r['drug'], r['packs'], r['batch']) for r in reg],
                         [('Kamla Sharma', 'Asha Rao', 'Azithral 500 tablet', 2, 'B23K9')])
        self.assertTrue(reg[0]['prescriber_registration'].startswith('Gujarat Medical Council G-'))
        self.assertEqual(reg[0]['keep_until'], (ist_today().replace(year=ist_today().year + 3)).isoformat())
        self.as_user(counter)
        self.assertEqual(self.word('select public.org_h1_register(%s)', o), 'not_your_part')
        self.assertEqual(self.word('select public.order_hand_over(%s, %s)', order, code), 'not_open')

    def test_po_09_five_wrong_tries_lock_the_code_until_the_patient_makes_a_new_one(self):
        owner, o = self.shop()
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.accept(owner, order)
        self.ready(owner, order)
        for left in (4, 3, 2, 1, 0):
            self.assertEqual(self.hand(owner, order, 'ZZZZZZ'), {'handed': False, 'tries_left': left})
        old = self.mine(p)[0]
        self.assertTrue(old['code_locked'])
        self.as_user(owner)
        self.assertEqual(self.word('select public.order_hand_over(%s, %s)', order, old['code']), 'code_locked')
        self.as_user(p)
        new = self.call('select public.order_new_code(%s)', order)
        self.assertNotEqual(new, old['code'])
        self.assertFalse(self.mine(p)[0]['code_locked'])
        self.assertEqual(self.hand(owner, order, new), {'handed': True})

    # ---- PO-10 · the patient cancels ------------------------------------------------------------
    def test_po_10_cancel_before_its_on_the_way(self):
        owner, o = self.shop()
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.accept(owner, order)
        self.ready(owner, order)
        self.as_user(p)
        self.call('select public.cancel_order(%s)', order)
        m = self.mine(p)[0]
        self.assertEqual((m['status'], m['code']), ('cancelled', None))
        self.as_user(owner)
        self.assertEqual(self.word('select public.order_hand_over(%s, %s)', order, 'ABCDEF'), 'not_open')

    # ---- PO-11 · delivery: the rider sees the address and the code check, never the medicines ---
    def test_po_11_a_delivery_goes_to_one_rider_who_hands_it_over_at_the_door(self):
        owner, o = self.shop()
        rider = self.member(owner, o, 'delivery', 'Suresh')
        other = self.member(owner, o, 'delivery', 'Arjun')
        counter = self.member(owner, o, 'counter', 'Meena')
        self.as_user(counter)
        self.assertEqual(self.word('select public.org_set_delivers(%s, true)', o), 'owner_only')
        self.as_user(owner)
        self.call('select public.org_set_delivers(%s, true)', o)
        p, rx = self.signed_rx()
        order = self.send(p, rx, o, 'delivery', '  12 Park Street,   Navrangpura ', '380 009')
        self.assertEqual((self.mine(p)[0]['address'], self.mine(p)[0]['pincode']),
                         ('12 Park Street, Navrangpura', '380009'))
        self.accept(owner, order)
        self.ready(owner, order)
        self.as_user(rider)
        self.assertEqual(self.call('select public.org_orders(%s)', o)['orders'], [])
        self.as_user(counter)
        self.assertEqual(self.word('select public.order_send_out(%s, %s)', order, counter), 'not_a_rider')
        self.as_user(counter)
        self.call('select public.order_send_out(%s, %s)', order, rider)
        self.as_user(rider)
        seen = self.call('select public.org_orders(%s)', o)['orders']
        self.assertEqual([(x['status'], x['for'], x['address'], x['pincode'], x['lines']) for x in seen],
                         [('out', 'Kamla', '12 Park Street, Navrangpura', '380009', 2)])
        self.assertNotIn('Azithral', json.dumps(seen))
        self.as_user(rider)
        self.assertEqual(self.word('select public.org_order(%s)', order), 'not_your_part')
        self.as_user(other)
        self.assertEqual(self.call('select public.org_orders(%s)', o)['orders'], [])
        self.as_user(other)
        self.assertEqual(self.word('select public.order_hand_over(%s, %s)', order, 'ABCDEF'), 'not_your_part')
        self.as_user(counter)
        self.assertEqual(self.word('select public.order_hand_over(%s, %s)', order, 'ABCDEF'), 'not_your_part')
        self.as_user(p)
        self.assertEqual(self.word('select public.cancel_order(%s)', order), 'too_late')
        self.assertEqual(self.hand(rider, order, self.mine(p)[0]['code']), {'handed': True})

    # ---- PO-13, PO-14 · the total is per pack; the rider sees what to collect ---------------------
    def test_po_13_the_total_is_each_price_times_its_packs(self):
        owner, o = self.shop()
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.accept(owner, order, {'ORS sachet': (True, 2100, 2000), 'Azithral 500 tablet': (True, 11900, 11000)})
        self.assertEqual(self.mine(p)[0]['total_paise'], 2 * 2000 + 2 * 11000)
        self.assertEqual(self.detail(owner, order)['total_paise'], 2 * 2000 + 2 * 11000)

    def test_po_14_the_rider_sees_the_amount_to_collect_and_still_no_medicine(self):
        owner, o = self.shop()
        rider = self.member(owner, o, 'delivery', 'Suresh')
        self.as_user(owner)
        self.call('select public.org_set_delivers(%s, true)', o)
        p, rx = self.signed_rx()
        order = self.send(p, rx, o, 'delivery', '12 Park Street, Navrangpura', '380009')
        self.as_user(owner)
        self.assertIsNone(self.call('select public.org_orders(%s)', o)['orders'][0]['total_paise'])
        self.accept(owner, order)
        self.ready(owner, order)
        self.as_user(owner)
        self.call('select public.order_send_out(%s, %s)', order, rider)
        self.as_user(rider)
        seen = self.call('select public.org_orders(%s)', o)['orders']
        self.assertEqual([x['total_paise'] for x in seen], [2 * 8550 + 2 * 8550])
        self.assertNotIn('Azithral', json.dumps(seen))
        self.assertNotIn('ORS', json.dumps(seen))

    # ---- PO-12 · each side sees only its own ----------------------------------------------------
    def test_po_12_the_pharmacy_sees_only_the_medicines_and_strangers_nothing(self):
        owner, o = self.shop()
        counter = self.member(owner, o, 'counter', 'Meena')
        p, rx = self.signed_rx()
        self.as_owner()
        self.q("update public.visits set reason = 'my private words' from public.prescriptions r "
               "where r.visit_id = visits.id and r.id = %s", rx)
        self.q("update public.prescriptions set advice = '{rest well}', note = 'a note for them' where id = %s", rx)
        order = self.send(p, rx, o)
        full = self.detail(owner, order)
        self.assertEqual([i['name'] for i in full['prescription']['items']], ['ORS sachet', 'Azithral 500 tablet'])
        self.assertEqual(full['prescription']['doctor']['full_name'], 'Asha Rao')
        text = json.dumps(full)
        for private in ('my private words', 'rest well', 'a note for them', 'allergies', 'penicillin'):
            self.assertNotIn(private, text)
        self.assertIsNone(self.detail(counter, order)['prescription'])
        stranger = self.person('Vikram')
        for sql in ('select public.org_orders(%s)',):
            self.as_user(stranger)
            self.assertEqual(self.word(sql, o), 'not_in_org')
        self.as_user(stranger)
        self.assertEqual(self.word('select public.org_order(%s)', order), 'not_in_org')
        self.assertEqual(self.mine(stranger), [])
        self.as_user(stranger)
        self.assertEqual(self.word('select public.cancel_order(%s)', order), 'not_found')
        for table in ('pharmacy_orders', 'pharmacy_order_lines', 'h1_register'):
            self.as_user(owner)
            self.assertIsNotNone(self.word(f'select count(*) from public.{table}'))

    def test_po_12_orders_go_with_the_patients_account_the_register_stays_with_the_pharmacy(self):
        owner, o = self.shop()
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.accept(owner, order)
        self.ready(owner, order, h1=('Azithral 500 tablet',))
        self.hand(owner, order, self.mine(p)[0]['code'])
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.assertEqual(self.one('select count(*) from public.pharmacy_orders where patient_id = %s', p), 0)
        self.as_user(owner)
        self.assertEqual(len(self.call('select public.org_h1_register(%s)', o)), 1)
        self.as_owner()
        self.q('delete from auth.users where id = %s', owner)
        self.assertEqual(self.one('select count(*) from public.h1_register'), 0)
