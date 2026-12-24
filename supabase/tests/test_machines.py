"""Machines (deep 20 sections 2 and 3; MA-01 … MA-08): a box paired once with a code, every machine it hears, every
result kept as the machine printed it, mapped and held only by a person's own choices, and only ever its owner's.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import base64
import json
import os
import uuid

from test_book import BookHelpers
from test_network import Network

ALPHABET = set('ABCDEFGHJKLMNPQRSTUVWXYZ23456789')


def a_key():
    return base64.b64encode(os.urandom(32)).decode()


def reading(code='GLU', value='112', unit='mg/dL', patient='PT-1009', machine='Analyser^ChemLab 200^SN4471',
            at='20261224101400', **more):
    return {'id': str(uuid.uuid4()), 'kind': 'reading', 'protocol': 'astm', 'machine': machine, 'sample': '260412',
            'code': code, 'name': 'Glucose, fasting', 'value': value, 'unit': unit, 'range': '70-99', 'flag': 'H',
            'status': 'F', 'at': at, 'patient': patient, **more}


class Machines(BookHelpers):
    pharmacist = Network.pharmacist

    # ---- helpers -------------------------------------------------------------------------------
    def code(self, u):
        self.as_user(u)
        return self.call('select public.make_bridge_code()')['code']

    def pair(self, code, key=None, name='Lab bench box'):
        self.as_role('service_role')
        return self.call('select public.bridge_pair(%s, %s, %s)', code, key or a_key(), name)

    def bridge(self, u):
        return self.pair(self.code(u))['bridge']

    def ingest(self, b, items):
        self.as_role('service_role')
        return self.call('select public.bridge_ingest(%s, %s)', b, json.dumps(items))

    def bridges(self, u):
        self.as_user(u)
        return self.call('select public.my_bridges()')

    def results(self, u, m):
        self.as_user(u)
        return self.call('select public.machine_results(%s)', m)

    def err(self, sql, *args):
        e = self.error(sql, *args)
        return e[0] if e else None

    def machine(self, u):
        return self.bridges(u)[0]['machines'][0]['id']

    # ---- tests ---------------------------------------------------------------------------------
    def test_ma_01_a_one_time_code_only_for_verified_people(self):
        doc_u, _ = self.doctor()
        self.as_user(doc_u)
        c = self.call('select public.make_bridge_code()')
        self.assertEqual(len(c['code']), 8)
        self.assertTrue(set(c['code']) <= ALPHABET, c['code'])
        self.assertTrue(self.one("select %s::timestamptz between now() + interval '29 minutes' and "
                                 "now() + interval '31 minutes'", c['expires_at']))
        for _ in range(4):
            self.call('select public.make_bridge_code()')
        self.assertEqual(self.err('select public.make_bridge_code()'), 'too_many_codes')
        # a pharmacy approved as a partner may; a patient may not; the public can't even ask
        self.assertEqual(len(self.code(self.pharmacist())), 8)
        self.as_user(self.patient())
        self.assertEqual(self.err('select public.make_bridge_code()'), 'not_verified')
        self.as_anon()
        self.assertIsNotNone(self.denied('select public.make_bridge_code()'))

    def test_ma_02_pairing_uses_the_code_once_and_one_key_once(self):
        doc_u, _ = self.doctor()
        self.assertEqual(self.pair('ABCDEFGH')['kind'], 'code_wrong')
        c = self.code(doc_u)
        key = a_key()
        got = self.pair(c, key)
        self.assertEqual(got['kind'], 'paired')
        self.assertEqual(self.pair(c)['kind'], 'code_used')
        self.assertEqual(self.pair(self.code(doc_u), key)['kind'], 'key_taken')
        self.assertEqual(self.pair(self.code(doc_u), 'not a key')['kind'], 'key_format')
        late = self.code(doc_u)
        self.as_owner()
        self.q("update public.bridge_codes set expires_at = now() - interval '1 minute' where code = %s", late)
        self.assertEqual(self.pair(late)['kind'], 'code_expired')
        self.assertEqual(self.bridges(doc_u)[0]['name'], 'Lab bench box')
        self.as_role('service_role')
        self.assertEqual(self.call('select public.bridge_key(%s)', got['bridge']), key)
        # only the server's own function pairs or reads keys
        for who in ('anon', 'user'):
            self.as_anon() if who == 'anon' else self.as_user(doc_u)
            self.assertIsNotNone(self.denied("select public.bridge_pair('ABCDEFGH', %s, 'x')", a_key()), who)
            self.assertIsNotNone(self.denied('select public.bridge_key(%s)', got['bridge']), who)
            self.assertIsNotNone(self.denied("select public.bridge_ingest(%s, '[]')", got['bridge']), who)
            self.assertIsNotNone(self.denied('select * from public.machine_results'), who)

    def test_ma_03_each_machine_as_it_names_itself_each_result_as_printed_once(self):
        doc_u, _ = self.doctor()
        b = self.bridge(doc_u)
        one, two = reading(), reading(code='A1C', value='6.1', unit='%')
        got = self.ingest(b, [one, two, one])
        self.assertEqual(got['kind'], 'kept')
        self.assertEqual(sorted(got['accepted']), sorted([one['id'], two['id'], one['id']]))
        self.assertEqual(self.ingest(b, [one])['accepted'], [one['id']], 'sent again: told it is kept, kept once')
        m = self.bridges(doc_u)[0]['machines']
        self.assertEqual(len(m), 1)
        self.assertEqual((m[0]['ident'], m[0]['protocol'], m[0]['confirmed'], m[0]['today']),
                         ('Analyser^ChemLab 200^SN4471', 'astm', False, 2))
        r = self.results(doc_u, m[0]['id'])['results']
        self.assertEqual(len(r), 2)
        glu = next(x for x in r if x['code'] == 'GLU')
        self.assertEqual((glu['value'], glu['unit'], glu['range'], glu['flag'], glu['status'], glu['machine_at']),
                         ('112', 'mg/dL', '70-99', 'H', 'F', '20261224101400'))
        self.assertIsNone(glu['loinc'])
        # a person names it and confirms it once
        self.as_user(doc_u)
        self.assertEqual(self.err("select public.confirm_machine(%s, 'toaster', 'Bench')", m[0]['id']),
                         'kind_needed')
        self.assertEqual(self.err("select public.confirm_machine(%s, 'analyser', '  ')", m[0]['id']), 'name_needed')
        self.call("select public.confirm_machine(%s, 'analyser', 'Chemistry analyser')", m[0]['id'])
        m = self.bridges(doc_u)[0]['machines'][0]
        self.assertEqual((m['kind'], m['name'], m['confirmed']), ('analyser', 'Chemistry analyser', True))
        # nobody else sees it or reaches it
        other_u, _ = self.doctor('Bela Iyer')
        self.assertEqual(self.bridges(other_u), [])
        self.as_user(other_u)
        self.assertEqual(self.err('select public.machine_results(%s)', m['id']), 'not_found')

    def test_ma_04_a_code_maps_to_loinc_only_as_a_person_confirms(self):
        doc_u, _ = self.doctor()
        b = self.bridge(doc_u)
        self.ingest(b, [reading()])
        m = self.machine(doc_u)
        self.as_user(doc_u)
        self.assertEqual(self.err("select public.set_machine_code(%s, 'GLU', 'glucose', null)", m), 'loinc_format')
        self.assertEqual(self.err("select public.set_machine_code(%s, 'GLU', '2345-7', 0)", m), 'hold_range')
        self.call("select public.set_machine_code(%s, 'GLU', '2345-7', null)", m)
        self.ingest(b, [reading(value='98')])
        r = self.results(doc_u, m)
        self.assertEqual({x['loinc'] for x in r['results']}, {'2345-7'}, 'the earlier one and the new one')
        self.assertEqual(r['codes'], [{'code': 'GLU', 'loinc': '2345-7', 'hold_change_pct': None}])

    def test_ma_05_held_past_the_persons_own_line_never_by_ours(self):
        doc_u, _ = self.doctor()
        b = self.bridge(doc_u)
        self.ingest(b, [reading(value='100', at='20261220090000')])
        m = self.machine(doc_u)
        # no line set: nothing is ever held, however far it moves
        self.ingest(b, [reading(value='400')])
        self.assertEqual({x['state'] for x in self.results(doc_u, m)['results']}, {'new'})
        self.as_user(doc_u)
        self.call("select public.set_machine_code(%s, 'GLU', '2345-7', 50)", m)
        self.ingest(b, [reading(value='410')])                      # +2.5% from 400: not held
        self.ingest(b, [reading(value='105', at='20261224101400')])  # -74% from 410: held
        self.ingest(b, [reading(value='300', unit='mmol/L')])         # another unit: never compared
        self.ingest(b, [reading(value='900', patient='')])            # no patient sent: never compared
        r = self.results(doc_u, m)['results']
        self.assertEqual(r[0]['state'], 'held', 'held ones first')
        self.assertEqual((r[0]['value'], r[0]['held_change_pct']), ('105', 74))
        self.assertEqual(sum(1 for x in r if x['state'] == 'held'), 1)
        self.assertEqual(self.bridges(doc_u)[0]['machines'][0]['held'], 1)

    def test_ma_06_a_person_releases_a_held_result_and_nothing_else_changes(self):
        doc_u, _ = self.doctor()
        b = self.bridge(doc_u)
        self.ingest(b, [reading(value='100')])
        m = self.machine(doc_u)
        self.as_user(doc_u)
        self.call("select public.set_machine_code(%s, 'GLU', null, 20)", m)
        self.ingest(b, [reading(value='200')])
        held = next(x for x in self.results(doc_u, m)['results'] if x['state'] == 'held')
        other_u, _ = self.doctor('Bela Iyer')
        self.as_user(other_u)
        self.assertEqual(self.err('select public.release_result(%s)', held['id']), 'not_found')
        self.as_user(doc_u)
        self.call('select public.release_result(%s)', held['id'])
        after = next(x for x in self.results(doc_u, m)['results'] if x['id'] == held['id'])
        self.assertEqual((after['state'], after['value'], after['unit']), ('released', '200', 'mg/dL'))
        self.assertEqual(self.err('select public.release_result(%s)', held['id']), 'not_held')

    def test_ma_07_unpaired_its_key_stops_at_once(self):
        doc_u, _ = self.doctor()
        b = self.bridge(doc_u)
        self.as_user(doc_u)
        self.call('select public.remove_bridge(%s)', b)
        self.assertEqual(self.bridges(doc_u), [])
        self.as_role('service_role')
        self.assertIsNone(self.call('select public.bridge_key(%s)', b))
        self.assertEqual(self.ingest(b, [reading()])['kind'], 'unknown_bridge')
        self.as_user(doc_u)
        self.assertEqual(self.err('select public.remove_bridge(%s)', b), 'not_found')

    def test_ma_08_a_suspended_owner_a_bad_item_a_study_and_erasing(self):
        doc_u, _ = self.doctor()
        b = self.bridge(doc_u)
        study = {'id': str(uuid.uuid4()), 'kind': 'study', 'protocol': 'dicom', 'machine': 'CT_ROOM_2',
                 'study_uid': '1.2.826.0.1.3680043.8.498.1', 'accession': 'ACC-5501', 'modality': 'CT',
                 'description': 'CT chest', 'study_date': '20261224', 'series': 1, 'images': 3, 'patient': 'PT-1009'}
        bad = reading(value='9' * 300)
        got = self.ingest(b, [reading(), study, bad, {'kind': 'reading'}])
        self.assertEqual(len(got['accepted']), 2)
        self.assertEqual(got['refused'], [bad['id']], 'too long to keep as sent: refused, never cut')
        self.assertEqual(self.ingest(b, [reading()] * 501)['kind'], 'too_many')
        ct = next(x for x in self.bridges(doc_u)[0]['machines'] if x['protocol'] == 'dicom')
        s = self.results(doc_u, ct['id'])['results'][0]
        self.assertEqual((s['kind'], s['study']['accession'], s['study']['images']), ('study', 'ACC-5501', 3))
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", doc_u)
        self.as_role('service_role')
        self.assertIsNone(self.call('select public.bridge_key(%s)', b))
        self.assertEqual(self.ingest(b, [reading()])['kind'], 'unknown_bridge')
        self.as_owner()
        self.q('delete from auth.users where id = %s', doc_u)
        for t in ('bridges', 'bridge_codes', 'machines', 'machine_results', 'machine_codes'):
            self.assertEqual(self.one(f'select count(*) from public.{t}'), 0, t)
