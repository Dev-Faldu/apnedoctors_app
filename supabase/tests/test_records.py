"""Your records (wave G, part 1; docs/product/specs/records.md: RC): papers with their photos and the values as printed,
vaccines, and readings, for you and the people you manage. Only you reach them, after the care consent.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest
import uuid

from test_getting_in import GettingIn, today


def ago(days):
    return today() - datetime.timedelta(days=days)


class Records(GettingIn):
    def me(self):
        u = self.adult()
        self.agreed(u, gender=None)
        return u

    def upload(self, u, name):
        self.as_user(u)
        self.q("insert into storage.objects (bucket_id, name, owner, metadata) values ('records', %s, %s, %s)",
               name, u, json.dumps({'mimetype': 'image/jpeg', 'size': 2048}))

    def save(self, rid, *, person=None, kind='report', title='Blood test', place='City Lab', doctor=None, on=None,
             vals='[]', files=None):
        return self.call('select public.save_record(%s, %s, %s, %s, %s, %s, %s, %s::jsonb, %s::text[])',
                         rid, person, kind, title, place, doctor, on or ago(3), vals, files or [])

    def records(self, person=None):
        return self.call('select public.my_records(%s)', person)

    # ---- RC-04 · a paper, as printed --------------------------------------------------------------------------------
    def test_rc_04_a_report_with_its_photo_and_values_as_printed(self):
        u = self.me()
        rid = uuid.uuid4()
        self.upload(u, f'{u}/{rid}-1.jpg')
        vals = json.dumps([{'name': 'Haemoglobin', 'value': '11.8', 'unit': 'g/dL', 'range': '12–15', 'flag': 'low'},
                           {'name': 'Platelets', 'value': '2,10,000', 'unit': '/µL'}])
        r = self.save(rid, vals=vals, files=[f'{u}/{rid}-1.jpg'])
        self.assertEqual((r['kind'], r['title'], r['place'], r['on'], r['files']),
                         ('report', 'Blood test', 'City Lab', ago(3).isoformat(), [f'{u}/{rid}-1.jpg']))
        self.assertEqual(r['vals'][0]['flag'], 'low')
        # a change replaces it
        self.save(rid, title='CBC', vals='[]', files=[])
        self.assertEqual([x['title'] for x in self.records()['records']], ['CBC'])

    def test_rc_04_only_what_fits_and_never_the_future(self):
        u = self.me()
        for vals in ('[{"name": "Hb"}]', '[{"name": "Hb", "value": "12", "meaning": "fine"}]',
                     '[{"name": "Hb", "value": "12", "flag": "abnormal"}]', '{"name": "Hb"}'):
            self.assertEqual(self.error('select public.save_record(%s, null, %s, %s, null, null, %s, %s::jsonb)',
                                        uuid.uuid4(), 'report', 'Blood test', ago(1), vals), ('field_invalid', None), vals)
        self.assertEqual(self.error('select public.save_record(%s, null, %s, %s, null, null, %s)',
                                    uuid.uuid4(), 'tattoo', 'Blood test', ago(1)), ('field_invalid', None))
        self.assertEqual(self.error('select public.save_record(%s, null, %s, %s, null, null, %s)',
                                    uuid.uuid4(), 'report', 'Blood test', ago(-1)), ('day_out_of_range', None))
        self.assertIsNotNone(u)

    def test_rc_04_a_photo_must_be_yours_and_already_uploaded(self):
        u, other = self.me(), self.me()
        rid = uuid.uuid4()
        self.upload(other, f'{other}/{rid}-1.jpg')
        self.as_user(u)
        for f in (f'{u}/{rid}-1.jpg', f'{other}/{rid}-1.jpg', f'{u}/{uuid.uuid4()}-1.jpg'):
            self.assertEqual(self.error('select public.save_record(%s, null, %s, %s, null, null, %s, %s::jsonb, %s::text[])',
                                        rid, 'report', 'Blood test', ago(1), '[]', [f]), ('file_missing', None), f)

    def test_rc_04_photos_go_only_into_your_own_folder(self):
        u, other = self.me(), self.me()
        self.as_user(u)
        self.assertIsNotNone(self.denied(
            "insert into storage.objects (bucket_id, name, owner) values ('records', %s, %s)", f'{other}/x-1.jpg', u))
        self.assertIsNone(self.denied(
            "insert into storage.objects (bucket_id, name, owner) values ('records', %s, %s)", f'{u}/x-1.jpg', u))

    def test_rc_07_delete_answers_its_photos_and_nobody_deletes_yours(self):
        u, other = self.me(), self.me()
        rid = uuid.uuid4()
        self.upload(u, f'{u}/{rid}-1.jpg')
        self.save(rid, files=[f'{u}/{rid}-1.jpg'])
        self.as_user(other)
        self.assertEqual(self.error('select public.delete_record(%s)', rid), ('not_found', None))
        self.assertEqual(self.error('select public.save_record(%s, null, %s, %s, null, null, %s)',
                                    rid, 'report', 'Mine now', ago(1)), ('not_found', None))
        self.as_user(u)
        self.assertEqual(self.call('select public.delete_record(%s)', rid), {'files': [f'{u}/{rid}-1.jpg']})
        self.assertEqual(self.records()['records'], [])

    # ---- RC-05 · vaccines -------------------------------------------------------------------------------------------
    def test_rc_05_given_and_due_as_set(self):
        self.me()
        a, b = uuid.uuid4(), uuid.uuid4()
        self.call('select public.save_vaccine(%s, null, %s, 1, 3, %s, null, %s)', a, 'HPV', ago(20), 'Dr Shah')
        self.call('select public.save_vaccine(%s, null, %s, 2, 3, null, %s, null)', b, 'HPV', ago(-40))
        v = self.records()['vaccines']
        self.assertEqual([(x['dose'], x['given_on'], x['due_on']) for x in v],
                         [(2, None, ago(-40).isoformat()), (1, ago(20).isoformat(), None)])
        for sql, args in (('select public.save_vaccine(%s, null, %s, 1, 3, null, null, null)', ()),
                          ('select public.save_vaccine(%s, null, %s, 4, 3, %s, null, null)', (ago(1),))):
            self.assertEqual(self.error(sql, uuid.uuid4(), 'HPV', *args), ('field_invalid', None))
        self.assertEqual(self.error('select public.save_vaccine(%s, null, %s, 1, 1, %s, null, null)',
                                    uuid.uuid4(), 'Flu', ago(-1)), ('day_out_of_range', None))
        self.assertEqual(self.call('select public.delete_vaccine(%s)', a), {'deleted': 1})

    # ---- RC-06 · readings -------------------------------------------------------------------------------------------
    def test_rc_06_readings_as_measured_within_reason(self):
        self.me()
        self.call("select public.add_reading(null, 'bp', 118, 76, null, now() - interval '1 day')")
        self.call("select public.add_reading(null, 'sugar', 104, null, 'fasting', now())")
        self.call("select public.add_reading(null, 'pulse', 72, null, null, now())")
        r = self.records()['readings']
        # newest first: yesterday's blood pressure is last
        self.assertEqual({(x['kind'], x['a'], x['b']) for x in r}, {('sugar', 104, None), ('pulse', 72, None), ('bp', 118, 76)})
        self.assertEqual(r[-1]['kind'], 'bp')
        for sql in ("select public.add_reading(null, 'bp', 76, 118, null, now())",
                    "select public.add_reading(null, 'bp', 300, 80, null, now())",
                    "select public.add_reading(null, 'sugar', 104, 5, null, now())",
                    "select public.add_reading(null, 'weight', 70, null, null, now())"):
            self.assertEqual(self.error(sql), ('field_invalid', None), sql)
        self.assertEqual(self.error("select public.add_reading(null, 'pulse', 72, null, null, now() + interval '1 day')"),
                         ('day_out_of_range', None))
        self.assertEqual(self.call('select public.delete_reading(%s)', r[0]['id']), {'deleted': 1})

    # ---- for the people you manage ------------------------------------------------------------------------------
    def test_rc_08_records_for_ba_stay_hers_and_only_yours_to_open(self):
        u = self.me()
        ba = self.call("select public.save_person('Savitaben Shah', 'grandmother', 1948, null)")['id']
        self.save(uuid.uuid4(), person=ba, title='ECG')
        self.save(uuid.uuid4(), title='My CBC')
        self.assertEqual([x['title'] for x in self.records(ba)['records']], ['ECG'])
        self.assertEqual([x['title'] for x in self.records()['records']], ['My CBC'])
        other = self.me()
        self.assertEqual(self.error('select public.my_records(%s)', ba), ('not_found', None))
        self.assertEqual(self.records()['records'], [])
        self.assertIsNotNone((u, other))

    # ---- the walls ------------------------------------------------------------------------------------------------
    def test_rc_09_only_after_the_care_consent_and_nobody_reads_the_tables(self):
        u = self.adult()
        self.as_user(u)
        self.assertEqual(self.error('select public.my_records()'), ('consent_needed', None))
        for role in ('anon', 'authenticated'):
            self.as_owner()
            self.cur.execute(f'set local role {role}')
            for table in ('records', 'vaccines', 'readings'):
                self.assertIsNotNone(self.error(f'select * from public.{table}'), (role, table))

    def test_rc_10_an_account_with_photos_left_waits_for_them_then_everything_goes(self):
        u = self.me()
        rid = uuid.uuid4()
        self.upload(u, f'{u}/{rid}-1.jpg')
        self.save(rid, files=[f'{u}/{rid}-1.jpg'])
        self.call('select public.request_account_deletion()')
        self.as_owner()
        self.q("update public.profiles set deletion_scheduled_for = now() - interval '1 minute' where id = %s", u)
        self.assertEqual(self.one('select private.erase_due_accounts()'), 0)
        self.q("delete from storage.objects where bucket_id = 'records' and name like %s", f'{u}/%')
        self.assertEqual(self.one('select private.erase_due_accounts()'), 1)
        self.assertEqual(self.q('select count(*) from public.records')[0][0], 0)
        row = self.q("select public, file_size_limit from storage.buckets where id = 'records'")
        self.assertEqual(row, [(False, 10485760)])


if __name__ == '__main__':
    unittest.main()
