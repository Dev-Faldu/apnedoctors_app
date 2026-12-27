"""Medicines the doctor writes in more detail (plan/deep/05-medicines.md MD7, MD8, MD9;
20261226090000_medicine_detail): doses in steps, the gap between drops or puffs, and the sites an injection takes turns
through, written on the pad; the patient's strip counts each day's own step; where each injection went is kept.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest

from test_book import BookHelpers
from test_getting_in import IST, today

PRED = {'name': 'Prednisolone 10 mg tablet', 'amount': 4, 'unit': 'tablet', 'schedule': 'fixed', 'morning': True,
        'food': 'after', 'days': 3,
        'steps': [{'amount': 4, 'days': 1}, {'amount': 2, 'days': 1}, {'amount': 1, 'days': 1}]}
DROPS = {'name': 'Timolol 0.5% eye drops', 'amount': 2, 'unit': 'drop', 'schedule': 'fixed', 'morning': True,
         'night': True, 'food': 'any', 'days': 10, 'gap_seconds': 300}
INSULIN = {'name': 'Insulin glargine', 'amount': 10, 'unit': 'unit', 'schedule': 'fixed', 'night': True,
           'food': 'any', 'sites': ['belly_left', 'belly_right', 'thigh_left', 'thigh_right']}
ORS = {'name': 'ORS sachet', 'amount': 1, 'unit': 'sachet', 'schedule': 'fixed', 'morning': True, 'night': True,
       'food': 'any', 'days': 3}


class MedicineDetail(BookHelpers):
    # ---- helpers -------------------------------------------------------------------------------
    def draft(self, doc_user, d, patient, token=3, person=None):
        v = self.today_visit(patient, d, token, status='booked', minutes_ago=5)
        if person:
            self.as_owner()
            self.q('update public.visits set person_id = %s, for_self = false, visitor_name = %s where id = %s',
                   person, 'Savitaben Shah', v)
        for step in ('called', 'in_room'):
            self.as_user(doc_user)
            self.call("select public.advance_visit(%s, %s)", v, step)
        self.as_user(doc_user)
        return v, self.call('select public.pad_open(%s)', v)['id']

    def line(self, doc_user, rx, item, item_id=None):
        self.as_user(doc_user)
        return self.call('select public.pad_save_line(%s, %s, %s)', rx, json.dumps(item), item_id)

    def line_error(self, doc_user, rx, item, item_id=None):
        self.as_user(doc_user)
        return self.error('select public.pad_save_line(%s, %s, %s)', rx, json.dumps(item), item_id)

    def signed(self, doc_user, d, patient, items, token=3, days_ago=0, person=None):
        v, rx = self.draft(doc_user, d, patient, token, person)
        for item in items:
            self.line(doc_user, rx, item)
        self.as_user(doc_user)
        self.call('select public.pad_sign(%s)', rx)
        if days_ago:
            self.as_owner()
            self.q("update public.prescriptions set signed_at = signed_at - make_interval(days => %s) where id = %s",
                   days_ago, rx)
        return v, rx

    def meds(self, u, person=None):
        self.as_user(u)
        return self.call('select public.my_medicines(%s)', person)

    def med(self, u, name, person=None):
        return next(m for m in self.meds(u, person)['medicines'] if m['item']['name'] == name)

    def site(self, u, key, site, day=None, slot=None):
        self.as_user(u)
        return self.call('select public.med_site(%s, %s, %s, %s)', key, site, day, slot)

    def site_error(self, u, key, site, day=None, slot=None):
        self.as_user(u)
        return self.error('select public.med_site(%s, %s, %s, %s)', key, site, day, slot)

    # ---- MX-01 · doses in steps ----------------------------------------------------------------
    def test_mx_01_steps_set_the_amount_and_days_and_only_real_changes_are_kept(self):
        doc, d = self.doctor()
        me = self.patient()
        _, rx = self.draft(doc, d, me)
        # whatever amount and days were sent, the first step and the steps' total win
        got = self.line(doc, rx, {**PRED, 'amount': 9, 'days': 30})['items'][0]
        self.assertEqual((float(got['amount']), got['days']), (4.0, 3))
        self.assertEqual([(float(s['amount']), s['days']) for s in got['steps']], [(4.0, 1), (2.0, 1), (1.0, 1)])
        bad = [
            {**PRED, 'steps': [{'amount': 4, 'days': 5}]},                                  # one step is no steps
            {**PRED, 'steps': [{'amount': 4 - n * .5, 'days': 2} for n in range(7)]},        # 7 steps
            {**PRED, 'steps': [{'amount': 2, 'days': 3}, {'amount': 2, 'days': 3}]},         # the same twice
            {**PRED, 'steps': [{'amount': 2, 'days': 0}, {'amount': 1, 'days': 3}]},         # no days
            {**PRED, 'steps': [{'amount': 60, 'days': 2}, {'amount': 1, 'days': 3}]},        # too much
            {**PRED, 'steps': [{'amount': 2, 'days': 60}, {'amount': 1, 'days': 31}]},       # past 90 days
            {**PRED, 'steps': 'taper'},
            {**PRED, 'schedule': 'needed', 'when_needed': 'pain', 'max_per_day': 2},          # only at fixed times
        ]
        for item in bad:
            self.assertEqual(self.line_error(doc, rx, item), ('field_invalid', 'steps'), item['steps'])
        # editing the line without steps takes them off
        plain = self.line(doc, rx, {**ORS, 'name': PRED['name']}, got['id'])['items'][0]
        self.assertEqual((plain['steps'], float(plain['amount']), plain['days']), (None, 1.0, 3))

    # ---- MX-02 · the gap between drops or puffs ------------------------------------------------
    def test_mx_02_a_gap_only_on_drops_or_puffs_and_only_as_written(self):
        doc, d = self.doctor()
        me = self.patient()
        _, rx = self.draft(doc, d, me)
        self.assertEqual(self.line(doc, rx, DROPS)['items'][0]['gap_seconds'], 300)
        puff = self.line(doc, rx, {**DROPS, 'name': 'Salbutamol inhaler', 'unit': 'puff', 'gap_seconds': 60})
        self.assertEqual(puff['items'][1]['gap_seconds'], 60)
        for item in ({**ORS, 'gap_seconds': 300}, {**DROPS, 'gap_seconds': 5}, {**DROPS, 'gap_seconds': 3600},
                     {**DROPS, 'gap_seconds': 'a while'}):
            self.assertEqual(self.line_error(doc, rx, item), ('field_invalid', 'gap_seconds'))
        # none written stays none: the patient's phone asks for the doctor's gap, we never invent one
        self.assertIsNone(self.line(doc, rx, {**DROPS, 'name': 'Moxifloxacin eye drops', 'gap_seconds': None})
                          ['items'][2]['gap_seconds'])

    # ---- MX-03 · injection sites ---------------------------------------------------------------
    def test_mx_03_sites_two_to_six_of_the_six_only_for_units_or_ml(self):
        doc, d = self.doctor()
        me = self.patient()
        _, rx = self.draft(doc, d, me)
        got = self.line(doc, rx, INSULIN)['items'][0]
        self.assertEqual(got['sites'], ['belly_left', 'belly_right', 'thigh_left', 'thigh_right'])
        for item in ({**INSULIN, 'sites': ['belly_left']}, {**INSULIN, 'sites': ['belly_left', 'neck']},
                     {**INSULIN, 'sites': ['belly_left', 'belly_left']}, {**ORS, 'sites': ['belly_left', 'arm_left']},
                     {**INSULIN, 'sites': 'belly'}, {**INSULIN, 'sites': [1, 2]}):
            self.assertEqual(self.line_error(doc, rx, item), ('field_invalid', 'sites'))
        # none: an ordinary line, as before
        self.assertEqual(self.line(doc, rx, ORS)['items'][1]['sites'], [])
        # the doctor's own draft only, as pad_save_item checks
        other, _ = self.doctor(name='Kavya Iyer')
        self.assertEqual(self.line_error(other, rx, INSULIN)[0], 'not_found')

    # ---- MX-04 · repeat last and templates carry them ------------------------------------------
    def test_mx_04_repeat_last_and_templates_copy_steps_gap_and_sites_unchecked(self):
        doc, d = self.doctor()
        me = self.patient()
        _, first = self.signed(doc, d, me, [PRED, DROPS, INSULIN])
        self.as_user(doc)
        self.call('select public.save_template(%s, %s)', first, 'Taper and eyes')
        _, rx = self.draft(doc, d, me, token=4)
        self.as_user(doc)
        got = self.call('select public.pad_repeat_last(%s)', rx)['items']
        by = {i['name']: i for i in got}
        self.assertEqual(len(by[PRED['name']]['steps']), 3)
        self.assertEqual(by[DROPS['name']]['gap_seconds'], 300)
        self.assertEqual(by[INSULIN['name']]['sites'], INSULIN['sites'])
        self.assertTrue(all(not i['checked'] for i in got))
        _, rx2 = self.draft(doc, d, self.patient(), token=5)
        self.as_user(doc)
        tid = self.call('select public.my_templates()')[0]['id']
        self.as_user(doc)
        used = self.call('select public.use_template(%s, %s)', rx2, tid)['items']
        self.assertEqual(len(next(i for i in used if i['name'] == PRED['name'])['steps']), 3)

    # ---- MX-05 · the patient's course follows the steps ----------------------------------------
    def test_mx_05_the_course_ends_after_the_steps_and_the_strip_counts_each_days_step(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [PRED], days_ago=2)
        m = self.med(me, PRED['name'])
        start = today() - datetime.timedelta(days=2)
        self.assertEqual((m['start_day'], m['end_day']), (start.isoformat(), today().isoformat()))
        self.assertEqual(len(m['item']['steps']), 3)
        self.as_user(me)
        self.call('select public.set_med_stock(%s, %s)', m['key'], 20)
        # a dose on each day: 4 on day 1, 2 on day 2, 1 today (each taken on its own day; today, now)
        for n in range(3):
            day = start + datetime.timedelta(days=n)
            when = None if day == today() else datetime.datetime.combine(day, datetime.time(6, 0), tzinfo=IST)
            self.as_user(me)
            self.call("select public.log_dose(%s, %s, 'morning', 'taken', %s)", m['key'], day, when)
        self.assertEqual(float(self.med(me, PRED['name'])['stock']['left']), 13.0)

    # ---- MX-06 · where an injection went -------------------------------------------------------
    def test_mx_06_only_the_doctors_sites_never_the_same_twice_and_the_dose_marked(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [INSULIN, ORS])
        k = self.med(me, INSULIN['name'])['key']
        self.assertEqual(self.site_error(me, k, 'arm_left'), ('field_invalid', 'site'))
        self.assertEqual(self.site_error(me, k, None), ('field_invalid', 'site'))
        given = self.site(me, k, 'belly_left', today(), 'night')
        self.assertEqual((given['site'], given['dose']['status']), ('belly_left', 'taken'))
        self.assertEqual(self.site_error(me, k, 'belly_left')[0], 'same_site')
        # already marked taken (the moment's Taken): the site is kept, the dose isn't marked again
        again = self.site(me, k, 'belly_right', today(), 'night')
        self.assertIsNone(again['dose'])
        doses = [x for x in self.meds(me)['doses'] if x['key'] == k]
        self.assertEqual([(x['slot'], x['status']) for x in doses], [('night', 'taken')])
        # a moment the doctor didn't write, a line with no sites, someone else's medicine
        self.assertEqual(self.site_error(me, k, 'thigh_left', today(), 'morning'), ('field_invalid', 'slot'))
        ors = self.med(me, ORS['name'])['key']
        self.assertEqual(self.site_error(me, ors, 'belly_left'), ('field_invalid', 'site'))
        self.assertEqual(self.site_error(self.patient(), k, 'thigh_left')[0], 'not_found')

    # ---- MX-07 · undo --------------------------------------------------------------------------
    def test_mx_07_undo_takes_the_site_and_its_dose_for_twelve_hours(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [INSULIN])
        k = self.med(me, INSULIN['name'])['key']
        given = self.site(me, k, 'thigh_left', today(), 'night')
        self.as_user(me)
        self.assertEqual(self.call('select public.med_site_undo(%s)', given['id']), {'undone': True})
        got = self.meds(me)
        self.assertEqual((got['sites'], [x for x in got['doses'] if x['key'] == k]), ([], []))
        later = self.site(me, k, 'thigh_left')
        self.as_owner()
        self.q("update public.med_sites set at = at - interval '13 hours' where id = %s", later['id'])
        self.as_user(self.patient())
        self.assertEqual(self.error('select public.med_site_undo(%s)', later['id'])[0], 'not_found')
        self.as_user(me)
        self.assertEqual(self.error('select public.med_site_undo(%s)', later['id'])[0], 'not_found')

    # ---- MX-08 · the patient reads where they went; it goes with the account -------------------
    def test_mx_08_newest_first_for_whose_medicine_and_gone_with_the_account(self):
        doc, d = self.doctor()
        me = self.patient()
        ba = self.person(me)['id']
        self.signed(doc, d, me, [INSULIN], person=ba)
        k = self.med(me, INSULIN['name'], ba)['key']
        self.site(me, k, 'belly_left')
        self.site(me, k, 'belly_right')
        self.assertEqual([s['site'] for s in self.meds(me, ba)['sites']], ['belly_right', 'belly_left'])
        self.assertEqual(self.meds(me)['sites'], [])
        self.as_owner()
        self.q('delete from auth.users where id = %s', me)
        self.assertEqual(self.one('select count(*) from public.med_sites'), 0)

    # ---- MX-09 · nobody else reaches it --------------------------------------------------------
    def test_mx_09_the_public_reaches_none_of_it(self):
        self.as_anon()
        for sql, args in (('select public.pad_save_line(gen_random_uuid(), %s, null)', [json.dumps(PRED)]),
                          ("select public.med_site('rx:00000000-0000-0000-0000-000000000000', 'belly_left')", []),
                          ('select public.med_site_undo(gen_random_uuid())', []),
                          ('select count(*) from public.med_sites', [])):
            self.assertIsNotNone(self.error(sql, *args), sql)


if __name__ == '__main__':
    unittest.main()
