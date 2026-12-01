"""Medicines: your day on a sun arc (docs/product/specs/medicines.md: MD-01–MD-14).

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest

from test_book import BookHelpers
from test_getting_in import IST, today

ORS = {'name': 'ORS sachet', 'amount': 1, 'unit': 'sachet', 'schedule': 'fixed', 'morning': True, 'afternoon': True,
       'night': True, 'food': 'any', 'days': 3}
PARA = {'name': 'Paracetamol 650 mg tablet', 'amount': 1, 'unit': 'tablet', 'schedule': 'needed',
        'when_needed': 'temperature above 100°F', 'max_per_day': 3, 'gap_hours': 6, 'food': 'after', 'days': 3}
CET = {'name': 'Cetirizine 10 mg tablet', 'amount': 1, 'unit': 'tablet', 'schedule': 'fixed', 'night': True,
       'food': 'any', 'days': 5, 'missed_note': 'If you miss it, skip it and take the next one at night.'}


def at(day, hh, mm=0):
    return datetime.datetime.combine(day, datetime.time(hh, mm), tzinfo=IST)


class Meds(BookHelpers):
    # ---- helpers -------------------------------------------------------------------------------
    def signed(self, doc_user, d, patient, items, token=3, days_ago=0, person=None):
        """A visit with this doctor and a signed prescription, signed `days_ago` days back."""
        v = self.today_visit(patient, d, token, status='booked', minutes_ago=5)
        if person:
            self.as_owner()
            self.q('update public.visits set person_id = %s, for_self = false, visitor_name = %s where id = %s',
                   person, 'Savitaben Shah', v)
        self.as_user(doc_user)
        self.call("select public.advance_visit(%s, 'called')", v)
        self.as_user(doc_user)
        self.call("select public.advance_visit(%s, 'in_room')", v)
        self.as_user(doc_user)
        rx = self.call('select public.pad_open(%s)', v)['id']
        for item in items:
            self.as_user(doc_user)
            self.call('select public.pad_save_item(%s, %s)', rx, json.dumps(item))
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

    def key(self, u, name, person=None):
        return next(m['key'] for m in self.meds(u, person)['medicines'] if m['item']['name'] == name)

    def log(self, u, key, day, slot, status='taken', when=None):
        self.as_user(u)
        return self.call('select public.log_dose(%s, %s, %s, %s, %s)', key, day, slot, status, when)

    def log_error(self, u, key, day, slot, status='taken', when=None):
        self.as_user(u)
        return self.error('select public.log_dose(%s, %s, %s, %s, %s)', key, day, slot, status, when)

    # ---- MD-01 · your day ----------------------------------------------------------------------
    def test_md_01_your_day_one_per_person_increasing(self):
        me = self.patient()
        self.assertIsNone(self.meds(me)['day'])
        self.as_user(me)
        self.assertEqual(self.call('select public.save_med_day(null, 420, 510, 810, 1230, 1380)')['lunch'], 810)
        self.as_user(me)
        self.call('select public.save_med_day(null, 360, 480, 780, 1200, 1320)')
        self.assertEqual(self.meds(me)['day'], {'wake': 360, 'breakfast': 480, 'lunch': 780, 'dinner': 1200,
                                                'sleep': 1320})
        ba = self.person(me)['id']
        self.as_user(me)
        self.call('select public.save_med_day(%s, 300, 420, 720, 1140, 1260)', ba)
        self.assertEqual(self.meds(me, ba)['day']['wake'], 300)
        self.assertEqual(self.meds(me)['day']['wake'], 360)
        # out of order, or someone else's person: refused
        self.as_user(me)
        self.assertEqual(self.error('select public.save_med_day(null, 600, 510, 810, 1230, 1380)'),
                         ('field_invalid', 'day'))
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error('select public.save_med_day(%s, 420, 510, 810, 1230, 1380)', ba)[0], 'not_found')

    # ---- MD-02 · placing, MD-13 · arrived ------------------------------------------------------
    def test_md_02_md_13_a_signed_prescription_arrives_placed_and_is_announced_once(self):
        doc, d = self.doctor()
        me = self.patient()
        _, rx = self.signed(doc, d, me, [ORS, PARA, CET])
        got = self.meds(me)
        names = sorted(m['item']['name'] for m in got['medicines'])
        self.assertEqual(names, ['Cetirizine 10 mg tablet', 'ORS sachet', 'Paracetamol 650 mg tablet'])
        ors = next(m for m in got['medicines'] if m['item']['name'] == 'ORS sachet')
        self.assertEqual((ors['source'], ors['doctor'], ors['start_day'], ors['end_day']),
                         ('doctor', 'Asha Rao', today().isoformat(), (today() + datetime.timedelta(days=2)).isoformat()))
        self.assertEqual(got['arrived'][0]['medicines'], 3)
        self.as_user(me)
        self.call('select public.meds_seen(%s)', rx)
        self.assertEqual(self.meds(me)['arrived'], [])
        # someone else sees none of it
        self.assertEqual(self.meds(self.patient())['medicines'], [])

    # ---- MD-03–MD-05 · taken, later, skipped ---------------------------------------------------
    def test_md_03_taken_once_a_moment_with_undo_never_outside_the_course(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [ORS])
        k = self.key(me, 'ORS sachet')
        first = self.log(me, k, today(), 'night', 'later', datetime.datetime.now(IST) + datetime.timedelta(hours=1))
        again = self.log(me, k, today(), 'night')
        self.assertEqual((again['id'], again['status']), (first['id'], 'taken'))
        doses = self.meds(me)['doses']
        self.assertEqual([(x['slot'], x['status']) for x in doses], [('night', 'taken')])
        # tomorrow, before the course, a moment the doctor didn't write: refused
        self.assertEqual(self.log_error(me, k, today() + datetime.timedelta(days=1), 'night')[0], 'not_in_course')
        self.assertEqual(self.log_error(me, k, today() - datetime.timedelta(days=1), 'night')[0], 'not_in_course')
        self.assertEqual(self.log_error(me, k, today(), 'needed'), ('field_invalid', 'slot'))
        # a taken time in the future, or on another day: refused
        self.assertEqual(self.log_error(me, k, today(), 'morning', 'taken',
                                        datetime.datetime.now(IST) + datetime.timedelta(hours=2)),
                         ('field_invalid', 'at'))
        # undo, only mine
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error('select public.undo_dose(%s)', again['id'])[0], 'not_found')
        self.as_user(me)
        self.call('select public.undo_dose(%s)', again['id'])
        self.assertEqual(self.meds(me)['doses'], [])

    def test_md_04_md_05_later_today_only_skipped_kept(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [ORS], days_ago=1)
        k = self.key(me, 'ORS sachet')
        now = datetime.datetime.now(IST)
        self.assertEqual(self.log_error(me, k, today(), 'night', 'later', now + datetime.timedelta(minutes=10)),
                         ('field_invalid', 'at'))
        self.assertEqual(self.log_error(me, k, today(), 'night', 'later', now + datetime.timedelta(hours=4)),
                         ('field_invalid', 'at'))
        yesterday = today() - datetime.timedelta(days=1)
        self.assertEqual(self.log_error(me, k, yesterday, 'night', 'later', now + datetime.timedelta(hours=1)),
                         ('field_invalid', 'at'))
        self.assertEqual(self.log(me, k, yesterday, 'night', 'skipped')['status'], 'skipped')
        # "I took it, forgot to tap": that day, roughly when
        self.assertEqual(self.log(me, k, yesterday, 'afternoon', 'taken', at(yesterday, 14, 10))['status'], 'taken')
        self.assertEqual(self.log_error(me, k, yesterday, 'morning', 'taken', at(today(), 0, 5)),
                         ('field_invalid', 'at'))

    def test_md_06_when_needed_each_one_its_own_record(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [PARA])
        k = self.key(me, 'Paracetamol 650 mg tablet')
        for _ in range(4):  # the doctor's limit is shown; the record is never refused
            self.log(me, k, today(), 'needed')
        self.assertEqual(len(self.meds(me)['doses']), 4)
        self.assertEqual(self.log_error(me, k, today(), 'needed', 'skipped'), ('field_invalid', 'slot'))
        self.assertEqual(self.log_error(me, k, today(), 'morning'), ('field_invalid', 'slot'))

    # ---- MD-07 · only mine ---------------------------------------------------------------------
    def test_md_07_only_mine_and_ba_only_through_me(self):
        doc, d = self.doctor()
        me = self.patient()
        ba = self.person(me)['id']
        self.signed(doc, d, me, [CET], person=ba)
        self.assertEqual(self.meds(me)['medicines'], [])
        k = self.key(me, 'Cetirizine 10 mg tablet', ba)
        self.assertEqual(self.log(me, k, today(), 'night')['status'], 'taken')
        self.assertEqual(self.meds(me, ba)['people'][0]['name'], 'Savitaben Shah')
        other = self.patient()
        self.assertEqual(self.log_error(other, k, today(), 'night')[0], 'not_found')
        self.as_user(other)
        self.assertEqual(self.error('select public.my_medicines(%s)', ba)[0], 'not_found')
        self.as_user(other)
        self.assertEqual(self.error('select public.set_med_stock(%s, 5)', k)[0], 'not_found')
        self.as_user(other)
        self.assertEqual(self.error('select public.med_note(%s, %s)', k, 'sleepy')[0], 'not_found')
        self.as_user(other)
        self.assertEqual(self.error("select public.log_dose('rx:not-a-uuid', current_date, 'night', 'taken')")[0],
                         'not_found')

    # ---- MD-08 · stock -------------------------------------------------------------------------
    def test_md_08_stock_counts_down_from_what_i_counted(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [ORS], days_ago=1)
        k = self.key(me, 'ORS sachet')
        self.as_user(me)
        self.call('select public.set_med_stock(%s, 10)', k)
        yesterday = today() - datetime.timedelta(days=1)
        self.log(me, k, yesterday, 'afternoon', 'taken', at(yesterday, 13, 40))
        self.log(me, k, yesterday, 'night', 'skipped')
        self.log(me, k, yesterday, 'morning', 'taken', at(yesterday, 8, 40))
        ors = next(m for m in self.meds(me)['medicines'] if m['key'] == k)
        self.assertEqual((ors['stock']['count'], float(ors['stock']['left'])), (10, 8.0))
        self.as_user(me)
        self.assertEqual(self.error('select public.set_med_stock(%s, 1000)', k), ('field_invalid', 'count'))

    # ---- MD-09 · my own medicine ---------------------------------------------------------------
    def test_md_09_my_own_medicine_in_my_doctors_words(self):
        me = self.patient()
        self.as_user(me)
        k = self.call('select public.add_own_medicine(null, %s, %s)',
                      json.dumps({'name': 'Amlodipine 5 mg tablet', 'amount': 1, 'unit': 'tablet',
                                  'schedule': 'fixed', 'morning': True, 'food': 'after'}), 'Dr Iyer')['key']
        m = next(x for x in self.meds(me)['medicines'] if x['key'] == k)
        self.assertEqual((m['source'], m['told_by'], m['end_day'], m['item']['morning']), ('self', 'Dr Iyer', None, True))
        self.assertEqual(self.log(me, k, today(), 'morning')['status'], 'taken')
        self.as_user(me)
        self.assertEqual(self.error('select public.add_own_medicine(null, %s)',
                                    json.dumps({'name': 'X', 'amount': 1, 'unit': 'tablet', 'schedule': 'fixed',
                                                'morning': True})), ('field_invalid', 'name'))
        self.as_user(me)
        self.assertEqual(self.error('select public.add_own_medicine(null, %s)',
                                    json.dumps({'name': 'Vitamin D3', 'amount': 1, 'unit': 'tablet',
                                                'schedule': 'fixed'})), ('field_invalid', 'times'))
        self.as_user(me)
        self.assertEqual(self.error('select public.add_own_medicine(null, %s)',
                                    json.dumps({'name': 'Vitamin D3', 'amount': 99, 'unit': 'tablet',
                                                'schedule': 'fixed', 'night': True})), ('field_invalid', 'amount'))
        self.as_user(me)
        self.call('select public.stop_own_medicine(%s)', k)
        m = next(x for x in self.meds(me)['medicines'] if x['key'] == k)
        self.assertEqual(m['end_day'], today().isoformat())
        # the doctor's own lines change only on the doctor's pad
        doc, d = self.doctor()
        self.signed(doc, d, me, [ORS])
        self.as_user(me)
        self.assertEqual(self.error('select public.stop_own_medicine(%s)', self.key(me, 'ORS sachet'))[0],
                         'not_yours_to_stop')

    # ---- MD-10 · the doctor's missed-dose note -------------------------------------------------
    def test_md_10_the_doctors_missed_dose_note_and_nothing_else(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [CET, ORS])
        got = {m['item']['name']: m['item']['missed_note'] for m in self.meds(me)['medicines']}
        self.assertEqual(got, {'Cetirizine 10 mg tablet': CET['missed_note'], 'ORS sachet': None})
        v = self.today_visit(me, d, 9, minutes_ago=5)
        self.as_user(doc)
        self.call("select public.advance_visit(%s, 'called')", v)
        self.as_user(doc)
        rx = self.call('select public.pad_open(%s)', v)['id']
        self.as_user(doc)
        self.assertEqual(self.error('select public.pad_save_item(%s, %s)', rx, json.dumps({**ORS, 'missed_note': 'x'})),
                         ('field_invalid', 'missed_note'))

    # ---- MD-11 · notes, MD-12 · two weeks for the doctor ---------------------------------------
    def test_md_11_md_12_the_doctor_sees_two_weeks_as_they_were_and_my_words(self):
        doc, d = self.doctor()
        me = self.patient()
        _, rx = self.signed(doc, d, me, [ORS], days_ago=2)
        two = today() - datetime.timedelta(days=2)
        one = today() - datetime.timedelta(days=1)
        # signed at 8 am that day, so all of its moments count whatever the time of this run (late at night, the
        # signing minute would fall after dinner and that night would not be part of the course)
        self.as_owner()
        self.q('update public.prescriptions set signed_at = %s where id = %s', at(two, 8), rx)
        k = self.key(me, 'ORS sachet')
        self.log(me, k, one, 'morning', 'taken', at(one, 8, 50))
        self.log(me, k, one, 'afternoon', 'skipped')
        self.log(me, k, one, 'night', 'taken', at(one, 20, 40))
        self.log(me, k, two, 'night', 'taken', at(two, 21, 0))
        self.as_user(me)
        self.call('select public.med_note(%s, %s)', k, 'A bit sleepy after the night one. Fine by morning.')
        self.as_user(me)
        self.assertEqual(self.error('select public.med_note(%s, %s)', k, 'x' * 301), ('field_invalid', 'text'))
        self.assertEqual(self.meds(me)['notes'][0]['text'], 'A bit sleepy after the night one. Fine by morning.')
        v2 = self.today_visit(me, d, 12, minutes_ago=5)
        self.as_user(doc)
        brief = self.call('select public.visit_brief(%s)', v2)['medicines']
        self.assertGreaterEqual(brief['due'], 4)
        self.assertEqual((brief['taken'], brief['skipped'], brief['skipped_at']), (3, 1, {'afternoon': 1}))
        self.assertEqual(brief['notes'][0]['text'], 'A bit sleepy after the night one. Fine by morning.')
        # another doctor's brief carries none of it
        other, od = self.doctor('Bela Iyer', practice=(400, 'Iyer Clinic', '7 Lake Road', 'Ahmedabad', '380015', None,
                                                       ['Hindi'], 15))
        v3 = self.today_visit(me, od, 4, minutes_ago=5)
        self.as_user(other)
        self.assertIsNone(self.call('select public.visit_brief(%s)', v3)['medicines'])

    # ---- MD-14 · course done -------------------------------------------------------------------
    def test_md_14_a_finished_course_stays_14_days_then_moves_to_history(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [ORS], days_ago=10)
        ors = next(m for m in self.meds(me)['medicines'] if m['item']['name'] == 'ORS sachet')
        self.assertEqual(ors['end_day'], (today() - datetime.timedelta(days=8)).isoformat())
        self.assertEqual(self.log_error(me, ors['key'], today(), 'night')[0], 'not_in_course')
        self.as_owner()
        self.q("update public.prescriptions set signed_at = signed_at - interval '10 days'")
        self.assertEqual(self.meds(me)['medicines'], [])


if __name__ == '__main__':
    unittest.main()
