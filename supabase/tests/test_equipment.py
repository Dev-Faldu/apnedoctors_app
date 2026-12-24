"""Equipment rentals (deep 14: E1 what's free, deposits and returns, each item's cleaning record; EQ-01 … EQ-10): the
shop's own items as it names them, out only after a cleaning recorded since they came back; a patient asks the one
shop they choose; the shop confirms with a free item of that kind (held), declines with a reason, sends it out with the
deposit as taken, takes it back with its condition and the deposit given back; each role its own part; what goes with
the account.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json

from test_lab_orders import LabOrders
from test_partners import ist_today

SHOP = {'store_name': 'Sahara Medical Rentals', 'city': 'Ahmedabad', 'shop_registration': 'GJ/AHD/SE/2021/4471'}
O2 = {'kind': 'oxygen_concentrator', 'name': '5 L oxygen concentrator', 'serial': 'oc-5l-0021', 'day_paise': 35000,
      'deposit_paise': 1000000}


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(Equipment):
        if name.startswith('test_eq_'):
            suite.addTest(Equipment(name))
    return suite


class Equipment(LabOrders):
    # ---- helpers -------------------------------------------------------------------------------
    def rental_shop(self, name='Sahara Medical Rentals', owner=None):
        owner = self.apply('equipment', {**SHOP, 'store_name': name}, owner=owner)
        return owner, self.org(owner)

    def item(self, u, o, **kw):
        self.as_user(u)
        return self.call('select public.equipment_item_save(%s, null, %s)', o, json.dumps({**O2, **kw}))

    def item_err(self, u, o, iid=None, **kw):
        self.as_user(u)
        return self.err('select public.equipment_item_save(%s, %s, %s)', o, iid, json.dumps({**O2, **kw}))

    def clean(self, u, i, how='Wiped with 70% alcohol, filter changed'):
        self.as_user(u)
        return self.err('select public.equipment_clean(%s, %s)', i, how)

    def ready_item(self, owner, o, **kw):
        i = self.item(owner, o, **kw)
        self.assertIsNone(self.clean(owner, i))
        return i

    def ask(self, p, o, kind='oxygen_concentrator', days=10, start=1, address='14 Sunrise Park, Bodakdev, Ahmedabad',
            pin='380054', words='For my father, after his discharge.'):
        self.as_user(p)
        return self.err('select public.equipment_ask(%s, %s, %s, %s, %s, %s, %s)', o, kind,
                        ist_today() + datetime.timedelta(days=start), days, address, pin, words)

    def asked(self, p, o, kind='oxygen_concentrator', days=10, start=1):
        self.as_user(p)
        return self.call('select public.equipment_ask(%s, %s, %s, %s, %s, %s, %s)', o, kind,
                         ist_today() + datetime.timedelta(days=start), days, '14 Sunrise Park, Bodakdev, Ahmedabad',
                         '380054', 'For my father, after his discharge.')['id']

    def step(self, u, r, step, item=None, words=None, rupees=None):
        self.as_user(u)
        return self.err('select public.equipment_step(%s, %s, %s, %s, %s)', r, step, item, words, rupees)

    def board(self, u, o):
        self.as_user(u)
        return self.call('select public.equipment_board(%s)', o)

    def status(self, i):
        self.as_owner()
        return self.one('select status from public.equipment_items where id = %s', i)

    # ---- EQ-01 · the shop's items -------------------------------------------------------------------
    def test_eq_01_items_as_the_shop_names_them_new_ones_wait_to_be_cleaned_only_the_owner_changes_them(self):
        owner, o = self.rental_shop()
        counter = self.member(owner, o, 'counter', 'Meena')
        i = self.item(owner, o)
        self.assertEqual(self.status(i), 'cleaning', 'a new item goes out only after a cleaning')
        self.assertEqual(self.item_err(owner, o, serial='OC-5L-0021'), 'item_exists')
        self.assertEqual(self.item_err(owner, o, kind='ventilator', serial=None), 'field_invalid')
        self.assertEqual(self.item_err(owner, o, name='x', serial=None), 'field_invalid')
        self.assertEqual(self.item_err(owner, o, day_paise=-1, serial=None), 'field_invalid')
        self.assertEqual(self.item_err(counter, o, serial=None), 'owner_only')
        b = self.board(counter, o)
        self.assertEqual((b['role'], len(b['items'])), ('counter', 1))
        self.assertEqual((b['items'][0]['serial'], b['items'][0]['status'], b['items'][0]['cleaned']),
                         ('OC-5L-0021', 'cleaning', None))
        # another kind of partner has no rental part
        ph = self.apply()
        self.as_user(ph)
        self.assertEqual(self.err('select public.equipment_board(%s)', self.org(ph)), 'not_your_part')

    # ---- EQ-02 · cleaning ------------------------------------------------------------------------------
    def test_eq_02_a_cleaning_in_their_words_makes_it_free_only_when_it_waits_to_be_cleaned(self):
        owner, o = self.rental_shop()
        counter = self.member(owner, o, 'counter', 'Meena')
        rider = self.member(owner, o, 'delivery', 'Suresh')
        i = self.item(owner, o)
        self.assertEqual(self.clean(counter, i, ' '), 'field_invalid')
        self.assertEqual(self.clean(rider, i), 'not_your_part')
        self.assertIsNone(self.clean(counter, i))
        self.assertEqual(self.status(i), 'free')
        self.assertEqual(self.clean(counter, i), 'not_to_clean', 'a free item needs no second cleaning')
        c = self.board(owner, o)['items'][0]['cleaned']
        self.assertEqual((c['by'], c['how']), ('Meena', 'Wiped with 70% alcohol, filter changed'))
        # repair, then back to be cleaned
        self.as_user(owner)
        self.call('select public.equipment_item_save(%s, %s, %s)', o, i, json.dumps({**O2, 'status': 'repair'}))
        self.assertEqual(self.status(i), 'repair')
        self.assertIsNone(self.clean(owner, i, 'Compressor serviced, cleaned'))
        self.assertEqual(self.status(i), 'free')

    # ---- EQ-03 · the patient finds a shop -------------------------------------------------------------
    def test_eq_03_shops_by_name_with_what_each_has_free_by_kind(self):
        owner, o = self.rental_shop('Sahara Medical Rentals')
        owner2, o2 = self.rental_shop('Asha Equipment')
        self.ready_item(owner, o)
        self.item(owner, o, serial='OC-5L-0022')
        self.ready_item(owner, o, kind='wheelchair', name='Folding wheelchair', serial='WC-07', day_paise=8000,
                        deposit_paise=200000)
        self.ready_item(owner2, o2, kind='hospital_bed', name='2-crank bed', serial='HB-1', day_paise=15000,
                        deposit_paise=500000)
        p = self.patient()
        self.as_user(p)
        shops = self.call('select public.equipment_shops()')
        self.assertEqual([s['name'] for s in shops], ['Asha Equipment', 'Sahara Medical Rentals'])
        kinds = {k['kind']: (k['free'], k['day_paise']) for k in shops[1]['kinds']}
        self.assertEqual(kinds, {'oxygen_concentrator': (1, 35000), 'wheelchair': (1, 8000)})

    # ---- EQ-04 · asking ---------------------------------------------------------------------------------
    def test_eq_04_the_patient_asks_one_shop_with_care_consent_once_per_kind(self):
        owner, o = self.rental_shop()
        self.ready_item(owner, o)
        p = self.patient()
        self.assertEqual(self.ask(p, o, kind='wheelchair'), 'field_invalid', 'the shop has none')
        self.assertEqual(self.ask(p, o, days=0), 'field_invalid')
        self.assertEqual(self.ask(p, o, days=91), 'field_invalid')
        self.assertEqual(self.ask(p, o, start=15), 'field_invalid')
        self.assertEqual(self.ask(p, o, start=-1), 'field_invalid')
        self.assertEqual(self.ask(p, o, address='Bodakdev'), 'field_invalid')
        self.assertEqual(self.ask(p, o, pin='08005'), 'field_invalid')
        r = self.asked(p, o)
        self.assertEqual(self.ask(p, o), 'already_asked')
        self.as_user(p)
        mine = self.call('select public.my_rentals()')
        self.assertEqual((mine[0]['id'], mine[0]['shop'], mine[0]['status'], mine[0]['item']),
                         (r, 'Sahara Medical Rentals', 'asked', None))
        # no care consent yet: nothing asked
        stranger = self.new_user()
        self.basics(stranger, *self.years_ago(30), first='Ravi', gender='man')
        self.as_user(stranger)
        self.assertEqual(self.err('select public.equipment_ask(%s, %s, %s, %s, %s, %s, %s)', o, 'oxygen_concentrator',
                                  ist_today(), 5, '14 Sunrise Park, Bodakdev', '380054', None), 'consent_needed')

    # ---- EQ-05 · confirm, out, back ------------------------------------------------------------------
    def test_eq_05_confirmed_with_a_free_item_out_with_the_deposit_back_with_its_condition(self):
        owner, o = self.rental_shop()
        counter = self.member(owner, o, 'counter', 'Meena')
        rider = self.member(owner, o, 'delivery', 'Suresh')
        dirty = self.item(owner, o)
        chair = self.ready_item(owner, o, kind='wheelchair', name='Folding wheelchair', serial='WC-07')
        good = self.ready_item(owner, o, serial='OC-5L-0030')
        p = self.patient()
        r = self.asked(p, o)
        self.assertEqual(self.step(rider, r, 'confirm', good), 'not_your_part')
        self.assertEqual(self.step(counter, r, 'confirm', dirty), 'item_unavailable', 'not cleaned yet')
        self.assertEqual(self.step(counter, r, 'confirm', chair), 'item_unavailable', 'not what was asked for')
        self.assertEqual(self.step(counter, r, 'out', rupees=10000), 'not_confirmed')
        self.assertIsNone(self.step(counter, r, 'confirm', good))
        self.assertEqual(self.status(good), 'held')
        self.as_user(p)
        m = self.call('select public.my_rentals()')[0]
        self.assertEqual((m['status'], m['item'], m['serial'], m['day_paise'], m['deposit_paise']),
                         ('confirmed', '5 L oxygen concentrator', 'OC-5L-0030', 35000, 1000000))
        self.assertEqual(m['cleaned']['how'], 'Wiped with 70% alcohol, filter changed')
        self.assertEqual(self.step(rider, r, 'out', rupees=-1), 'field_invalid')
        self.assertIsNone(self.step(rider, r, 'out', rupees=10000))
        self.assertEqual(self.status(good), 'out')
        self.assertEqual(self.step(rider, r, 'back', words='Fine', rupees=20000), 'field_invalid',
                         'never more back than was taken')
        self.assertIsNone(self.step(rider, r, 'back', words='Working, a scratch on the side', rupees=9500))
        self.assertEqual(self.status(good), 'cleaning', 'cleaned again before anyone else gets it')
        self.as_user(p)
        m = self.call('select public.my_rentals()')[0]
        self.assertEqual((m['status'], m['deposit_taken'], m['deposit_back'], m['condition'], m['out_by'], m['back_by']),
                         ('returned', 10000, 9500, 'Working, a scratch on the side', 'Suresh', 'Suresh'))
        self.assertEqual(self.step(counter, r, 'confirm', good), 'too_late')
        self.assertEqual(self.step(counter, r, 'lend'), 'field_invalid')

    # ---- EQ-06 · declined, cancelled ------------------------------------------------------------------
    def test_eq_06_declined_with_a_reason_or_cancelled_before_it_goes_out_the_held_item_free_again(self):
        owner, o = self.rental_shop()
        i = self.ready_item(owner, o)
        p = self.patient()
        r = self.asked(p, o)
        self.assertIsNone(self.step(owner, r, 'confirm', i))
        self.assertEqual(self.step(owner, r, 'decline'), 'field_invalid')
        self.assertIsNone(self.step(owner, r, 'decline', words='All our concentrators are out this week.'))
        self.assertEqual(self.status(i), 'free')
        self.as_user(p)
        m = self.call('select public.my_rentals()')[0]
        self.assertEqual((m['status'], m['reason']), ('declined', 'All our concentrators are out this week.'))
        r2 = self.asked(p, o)
        self.assertIsNone(self.step(owner, r2, 'confirm', i))
        self.as_user(p)
        self.assertIsNone(self.err('select public.equipment_cancel(%s)', r2))
        self.assertEqual(self.status(i), 'free')
        self.as_user(p)
        self.assertEqual(self.err('select public.equipment_cancel(%s)', r2), 'too_late')
        # out: too late to cancel
        r3 = self.asked(p, o)
        self.step(owner, r3, 'confirm', i)
        self.step(owner, r3, 'out', rupees=10000)
        self.as_user(p)
        self.assertEqual(self.err('select public.equipment_cancel(%s)', r3), 'too_late')
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.err('select public.equipment_cancel(%s)', r3), 'not_found')

    # ---- EQ-07 · a busy item -----------------------------------------------------------------------------
    def test_eq_07_an_item_held_or_out_can_t_be_sent_for_repair_or_retired(self):
        owner, o = self.rental_shop()
        i = self.ready_item(owner, o)
        p = self.patient()
        r = self.asked(p, o)
        self.step(owner, r, 'confirm', i)
        self.assertEqual(self.item_err(owner, o, i, status='retired'), 'item_busy')
        self.assertEqual(self.item_err(owner, o, i, status='free'), 'field_invalid', 'only a cleaning makes it free')
        # a second patient can't get the held one
        p2 = self.patient()
        r2 = self.asked(p2, o)
        self.assertEqual(self.step(owner, r2, 'confirm', i), 'item_unavailable')

    # ---- EQ-08 · each role its own part -------------------------------------------------------------
    def test_eq_08_the_rider_sees_only_what_s_confirmed_or_out_strangers_and_other_shops_nothing(self):
        owner, o = self.rental_shop()
        rider = self.member(owner, o, 'delivery', 'Suresh')
        i = self.ready_item(owner, o)
        self.ready_item(owner, o, serial='OC-5L-0031')
        p, p2 = self.patient(), self.patient()
        r = self.asked(p, o)
        self.asked(p2, o)
        self.step(owner, r, 'confirm', i)
        b = self.board(rider, o)
        self.assertEqual(([x['id'] for x in b['rentals']], b['items']), ([r], []))
        owner2, o2 = self.rental_shop('Asha Equipment')
        self.assertEqual(self.step(owner2, r, 'out', rupees=0), 'not_in_org')
        for who in (p, owner2):
            self.as_user(who)
            self.assertEqual(self.err('select public.equipment_board(%s)', o), 'not_in_org')
        for who in (p, owner, rider):
            for t in ('equipment_items', 'equipment_rentals', 'equipment_cleanings'):
                self.as_user(who)
                self.assertIsNotNone(self.denied(f'select * from public.{t}'))

    # ---- EQ-09 · with the account ----------------------------------------------------------------------
    def test_eq_09_a_rental_not_out_goes_with_the_account_one_out_waits_for_the_item_to_come_back(self):
        owner, o = self.rental_shop()
        held = self.ready_item(owner, o)
        lent = self.ready_item(owner, o, kind='wheelchair', name='Folding wheelchair', serial='WC-07')
        p = self.patient()
        r1 = self.asked(p, o)
        self.step(owner, r1, 'confirm', held)
        r2 = self.asked(p, o, kind='wheelchair')
        self.step(owner, r2, 'confirm', lent)
        self.step(owner, r2, 'out', rupees=2000)
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.assertEqual(self.one('select count(*) from public.equipment_rentals where id = %s', r1), 0)
        self.assertEqual(self.status(held), 'free')
        self.assertIsNotNone(self.one('select for_name from public.equipment_rentals where id = %s', r2))
        self.assertEqual(self.one('select patient_id from public.equipment_rentals where id = %s', r2), None)
        # the shop still collects it; once back, it goes too, and the item waits to be cleaned
        self.assertIsNone(self.step(owner, r2, 'back', words='Fine', rupees=2000))
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.equipment_rentals where id = %s', r2), 0)
        self.assertEqual(self.status(lent), 'cleaning')
        # the shop goes with its owner
        self.as_owner()
        self.q('delete from auth.users where id = %s', owner)
        self.assertEqual(self.one('select count(*) from public.equipment_items where org_id = %s', o), 0)

    # ---- EQ-10 · signed out -----------------------------------------------------------------------------
    def test_eq_10_signed_out_nothing_opens(self):
        owner, o = self.rental_shop()
        self.as_anon()
        for sql in ('select public.equipment_shops()', 'select public.my_rentals()'):
            self.assertIsNotNone(self.denied(sql))
            self.as_anon()
        self.assertIsNotNone(self.denied('select public.equipment_board(%s)', o))
        self.as_anon()
        self.assertIsNotNone(self.denied('select * from public.equipment_items'))
