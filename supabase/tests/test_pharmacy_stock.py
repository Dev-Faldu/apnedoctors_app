"""A pharmacy's stock, expiry radar, reorder and return lists, and money (deep 14: Q6, EXPIRY, PAI4, Q7; PS-01 …
PS-09): batches as printed, every change kept as a move, handover taking packs out by itself, the packs promised in open
orders, lists the owner approves (their phone sends them), and what patients paid by week. Each role sees only its own
part.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest

from test_partners import ist_today
from test_pharmacy_orders import AZI, PharmacyOrders, next_month

LAB = {'lab_name': 'Pathcare Labs', 'licence': 'CE-GJ-1192', 'nabl_number': 'MC-4411'}


def load_tests(loader, tests, pattern):
    # only this file's own cases (the order and partner cases it builds on run in their own files)
    return unittest.TestSuite(PharmacyStock(n) for n in loader.getTestCaseNames(PharmacyStock) if n.startswith('test_ps_'))


def save(t, u, o, name='Azithral 500 tablet', batch='b23k9', expiry=None, packs=10, mrp=11900, dist='Shah Pharma',
         reorder=None, h1=False, sid=None):
    t.as_user(u)
    return t.error('select public.stock_save(%s, %s, %s, %s, %s, %s, %s, %s, %s, %s)', o, sid, name, batch,
                   expiry or f'{next_month()}-01', packs, mrp, dist, reorder, h1)


class PharmacyStock(PharmacyOrders):
    def stock(self, u, o):
        self.as_user(u)
        return self.call('select public.org_stock(%s)', o)

    def add(self, u, o, **kw):
        self.assertIsNone(save(self, u, o, **kw))
        return {r['batch']: r for r in self.stock(u, o)['rows']}[kw.get('batch', 'b23k9').upper()]

    def move(self, u, sid, packs, reason):
        self.as_user(u)
        return self.word('select public.stock_move(%s, %s, %s)', sid, packs, reason)

    # ---- PS-01 · who keeps stock ------------------------------------------------------------------
    def test_ps_01_the_owner_and_pharmacist_keep_stock_the_counter_sees_it_a_rider_and_strangers_dont(self):
        owner, o = self.shop()
        pharmacist = self.member(owner, o, 'pharmacist', 'Asha')
        counter = self.member(owner, o, 'counter', 'Meena')
        rider = self.member(owner, o, 'delivery', 'Suresh')
        row = self.add(pharmacist, o)
        self.assertEqual((row['name'], row['batch'], row['packs'], row['mrp_paise'], row['distributor']),
                         ('Azithral 500 tablet', 'B23K9', 10, 11900, 'Shah Pharma'))
        self.assertEqual(row['expiry'], f'{next_month()}-01')
        self.assertEqual(row['key'], 'azithral500tablet')
        self.assertEqual(self.stock(counter, o)['role'], 'counter')
        self.assertEqual(len(self.stock(counter, o)['rows']), 1)
        self.assertEqual(save(self, counter, o, batch='C1')[0], 'not_your_part')
        self.as_user(rider)
        self.assertEqual(self.word('select public.org_stock(%s)', o), 'not_your_part')
        stranger = self.person('Vikram')
        self.as_user(stranger)
        self.assertEqual(self.word('select public.org_stock(%s)', o), 'not_in_org')
        self.assertEqual(self.move(stranger, row['id'], 1, 'sold'), 'not_in_org')
        lab_owner = self.apply('lab', LAB)
        lab = self.org(lab_owner)
        self.as_user(lab_owner)
        self.assertEqual(self.word('select public.org_stock(%s)', lab), 'not_your_part')
        self.as_anon()
        self.assertIsNotNone(self.error('select public.org_stock(%s)', o))

    # ---- PS-02 · as printed ----------------------------------------------------------------------
    def test_ps_02_a_batch_as_printed_never_expired_never_twice(self):
        owner, o = self.shop()
        self.assertEqual(save(self, owner, o, expiry=f'{ist_today():%Y-%m}-01')[0], 'expired')
        self.assertEqual(save(self, owner, o, name='A')[0], 'name_needed')
        self.assertEqual(save(self, owner, o, batch='#')[0], 'batch_needed')
        self.assertEqual(save(self, owner, o, packs=-1)[0], 'packs_needed')
        self.assertEqual(save(self, owner, o, mrp=0)[0], 'mrp_wrong')
        row = self.add(owner, o)
        self.assertEqual(save(self, owner, o, name='azithral 500  Tablet', batch='B23K9 ')[0], 'stock_exists')
        # another batch of the same medicine is its own row; a typed day becomes its month
        self.add(owner, o, batch='B24A1', expiry=f'{next_month(9)}-17', packs=0)
        rows = self.stock(owner, o)['rows']
        self.assertEqual([r['batch'] for r in rows], ['B23K9', 'B24A1'])
        self.assertEqual(rows[1]['expiry'], f'{next_month(9)}-01')
        self.assertEqual(rows[1]['moves'], [])
        self.assertEqual([(m['delta'], m['reason']) for m in row['moves']], [(10, 'received')])

    # ---- PS-03 · moves ----------------------------------------------------------------------------
    def test_ps_03_every_change_is_a_move_never_below_none(self):
        owner, o = self.shop()
        counter = self.member(owner, o, 'counter', 'Meena')
        row = self.add(owner, o)
        self.assertIsNone(self.move(counter, row['id'], 3, 'sold'))
        self.assertEqual(self.move(counter, row['id'], 1, 'damaged'), 'not_your_part')
        self.assertEqual(self.move(counter, row['id'], 8, 'sold'), 'not_enough')
        self.assertEqual(self.move(owner, row['id'], 0, 'sold'), 'packs_needed')
        self.assertEqual(self.move(owner, row['id'], 1, 'stolen'), 'reason_wrong')
        self.assertIsNone(self.move(owner, row['id'], 5, 'received'))
        self.assertIsNone(self.move(owner, row['id'], 2, 'returned'))
        # counted again: the difference is kept, not the new number
        self.assertIsNone(save(self, owner, o, sid=row['id'], packs=7, reorder=4))
        r = self.stock(owner, o)['rows'][0]
        self.assertEqual((r['packs'], r['reorder_at']), (7, 4))
        self.assertEqual([(m['delta'], m['reason']) for m in r['moves']],
                         [(-3, 'counted'), (-2, 'returned'), (5, 'received'), (-3, 'sold'), (10, 'received')])
        self.assertEqual(r['sold_28'], 3)
        # sales older than 28 days don't count
        self.as_owner()
        self.q("update public.pharmacy_stock_moves set at = now() - interval '40 days' where reason = 'sold'")
        self.assertEqual(self.stock(owner, o)['rows'][0]['sold_28'], 0)
        self.as_user(counter)
        self.assertEqual(self.word('select public.stock_remove(%s)', row['id']), 'not_your_part')
        self.as_user(owner)
        self.assertIsNone(self.error('select public.stock_remove(%s)', row['id']))
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.pharmacy_stock_moves where stock_id = %s', row['id']), 0)

    # ---- PS-04 · handover takes the packs out --------------------------------------------------------
    def test_ps_04_handover_takes_the_packs_from_the_same_batch_by_itself(self):
        owner, o = self.shop()
        azi = self.add(owner, o, packs=3)
        other = self.add(owner, o, batch='Z9', packs=5)
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.accept(owner, order)
        self.ready(owner, order)                      # both lines batch B23K9, 2 packs each
        self.hand(owner, order, self.mine(p)[0]['code'])
        rows = {r['batch']: r for r in self.stock(owner, o)['rows']}
        self.assertEqual(rows['B23K9']['packs'], 1)
        self.assertEqual(rows['Z9']['packs'], 5)       # another batch is never touched
        self.assertEqual([(m['delta'], m['reason']) for m in rows['B23K9']['moves']][0], (-2, 'order'))
        self.assertEqual(rows['B23K9']['sold_28'], 2)
        self.as_owner()
        self.assertEqual(str(self.one("select order_id from public.pharmacy_stock_moves where reason = 'order'")), order)
        # no ORS in stock: nothing changed for it, and nothing goes below none
        p2, rx2 = self.signed_rx(items=(AZI,))
        order2 = self.send(p2, rx2, o)
        self.accept(owner, order2)
        self.ready(owner, order2)
        self.hand(owner, order2, self.mine(p2)[0]['code'])
        self.assertEqual({r['batch']: r['packs'] for r in self.stock(owner, o)['rows']}, {'B23K9': 0, 'Z9': 5})
        self.assertEqual((azi['packs'], other['packs']), (3, 5))

    # ---- PS-05 · promised in open orders ----------------------------------------------------------
    def test_ps_05_packs_promised_in_open_orders_count_by_medicine_the_swap_when_yes(self):
        owner, o = self.shop()
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.assertEqual(self.stock(owner, o)['waiting'], [])     # not checked yet
        self.accept(owner, order)
        line = self.lines(owner, order)['Azithral 500 tablet']['id']
        self.offer(owner, line)
        self.as_user(p)
        self.call('select public.order_answer_swap(%s, true)', line)
        w = {x['key']: x['packs'] for x in self.stock(owner, o)['waiting']}
        self.assertEqual(w, {'orssachet': 2, 'azee500tablet': 2})
        self.ready(owner, order)
        self.hand(owner, order, self.mine(p)[0]['code'])
        self.assertEqual(self.stock(owner, o)['waiting'], [])

    # ---- PS-06 · the owner's yes ----------------------------------------------------------------------
    def test_ps_06_only_the_owner_approves_a_list_kept_as_approved(self):
        owner, o = self.shop()
        pharmacist = self.member(owner, o, 'pharmacist', 'Asha')
        lines = [{'name': 'Azithral 500 tablet', 'packs': 10}, {'name': 'ORS sachet', 'packs': 20}]
        self.as_user(pharmacist)
        self.assertEqual(self.word('select public.stock_approve(%s, %s, %s, %s)', o, 'reorder', 'Shah Pharma',
                                   json.dumps(lines)), 'owner_only')
        self.as_user(owner)
        for bad in ([], [{'name': 'A', 'packs': 1}], [{'name': 'ORS sachet', 'packs': 0}]):
            self.assertEqual(self.word('select public.stock_approve(%s, %s, %s, %s)', o, 'reorder', None,
                                       json.dumps(bad)), 'lines_needed')
        self.assertEqual(self.word('select public.stock_approve(%s, %s, %s, %s)', o, 'return', None,
                                   json.dumps(lines)), 'lines_needed')          # a return names each batch
        self.assertEqual(self.word('select public.stock_approve(%s, %s, %s, %s)', o, 'gift', None,
                                   json.dumps(lines)), 'kind_wrong')
        x = self.call('select public.stock_approve(%s, %s, %s, %s)', o, 'reorder', ' Shah Pharma ', json.dumps(lines))
        self.assertEqual((x['kind'], x['distributor'], x['lines']), ('reorder', 'Shah Pharma', lines))
        self.call('select public.stock_approve(%s, %s, %s, %s)', o, 'return', 'Shah Pharma',
                  json.dumps([{'name': 'ORS sachet', 'packs': 4, 'batch': 'or771'}]))
        listed = self.stock(pharmacist, o)['lists']
        self.assertEqual([l['kind'] for l in listed], ['return', 'reorder'])
        self.assertEqual(listed[0]['lines'], [{'name': 'ORS sachet', 'packs': 4, 'batch': 'OR771'}])
        self.as_owner()
        self.assertEqual(self.one('select approved_by from public.pharmacy_lists where kind = %s', 'reorder'), owner)

    # ---- PS-07 · money ---------------------------------------------------------------------------------
    def test_ps_07_money_is_what_patients_paid_by_week_for_the_owner_only(self):
        owner, o = self.shop()
        pharmacist = self.member(owner, o, 'pharmacist', 'Asha')
        p, rx = self.signed_rx()
        order = self.send(p, rx, o)
        self.accept(owner, order)
        self.ready(owner, order)
        self.hand(owner, order, self.mine(p)[0]['code'])
        p2, rx2 = self.signed_rx()
        order2 = self.send(p2, rx2, o)
        self.accept(owner, order2)                     # accepted, not handed over: not money yet
        self.as_user(pharmacist)
        self.assertEqual(self.word('select public.org_money(%s)', o), 'owner_only')
        self.as_user(owner)
        m = self.call('select public.org_money(%s)', o)
        self.assertEqual(len(m['weeks']), 8)
        today = ist_today()
        monday = today - datetime.timedelta(days=today.weekday())
        self.assertEqual(m['weeks'][0]['from'], monday.isoformat())
        self.assertEqual((m['weeks'][0]['orders'], m['weeks'][0]['pickup'], m['weeks'][0]['paid_paise']),
                         (1, 1, 2 * 8550 + 2 * 8550))
        self.assertEqual(sum(w['orders'] for w in m['weeks'][1:]), 0)
        lab_owner = self.apply('lab', LAB)
        self.as_user(lab_owner)
        self.assertEqual(self.word('select public.org_money(%s)', self.org(lab_owner)), 'not_your_part')

    # ---- PS-08 · whose it is -------------------------------------------------------------------------
    def test_ps_08_stock_stays_with_the_shop_and_goes_with_it(self):
        owner, o = self.shop()
        pharmacist = self.member(owner, o, 'pharmacist', 'Asha')
        row = self.add(pharmacist, o)
        self.as_owner()
        self.q('delete from auth.users where id = %s', pharmacist)
        self.assertEqual(self.one('select count(*) from public.pharmacy_stock where org_id = %s', o), 1)
        self.assertIsNone(self.one('select by_user from public.pharmacy_stock_moves where stock_id = %s', row['id']))
        self.as_user(owner)
        self.call('select public.stock_approve(%s, %s, %s, %s)', o, 'reorder', None,
                  json.dumps([{'name': 'ORS sachet', 'packs': 2}]))
        self.as_owner()
        self.q('delete from public.pro_applications where user_id = %s', owner)
        self.q('delete from auth.users where id = %s', owner)
        for t in ['pharmacy_stock', 'pharmacy_stock_moves', 'pharmacy_lists']:
            self.assertEqual(self.one(f'select count(*) from public.{t} where org_id = %s', o), 0, t)

    # ---- PS-09 · closed to everyone else ---------------------------------------------------------------
    def test_ps_09_the_tables_are_closed_and_the_helpers_private(self):
        owner, o = self.shop()
        self.add(owner, o)
        self.as_user(owner)
        for t in ['pharmacy_stock', 'pharmacy_stock_moves', 'pharmacy_lists']:
            self.assertIsNotNone(self.error(f'select * from public.{t}'), t)
        for f in ['private.stock_role(%s)', 'private.stock_key(%s)']:
            self.assertIsNotNone(self.error(f'select {f}', o if 'role' in f else 'x'), f)
        self.as_anon()
        for f in ['org_money', 'org_stock']:
            self.assertIsNotNone(self.error(f'select public.{f}(%s)', o), f)
