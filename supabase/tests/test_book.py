"""Find and book (docs/product/specs/book.md, FB-01–FB-20, PR-52–PR-56): finding verified doctors, their free times,
booking for yourself or someone else, changing and cancelling, and the doctor's day.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest

from test_getting_in import IST, GettingIn, today
from test_practice import PRACTICE

WEEK = [{'weekday': d, 'starts': '09:00', 'ends': '13:00'} for d in range(1, 8)]


def at(day, hh, mm=0):
    return datetime.datetime.combine(day, datetime.time(hh, mm), tzinfo=IST)


class Book(GettingIn):
    # ---- helpers -------------------------------------------------------------------------------
    def doctor(self, name='Asha Rao', speciality='General physician', practice=PRACTICE, hours=WEEK):
        u = self.adult()
        self.as_owner()
        d = self.one("insert into public.doctors (user_id, full_name, speciality, council, registration_number, "
                     "verified_at) values (%s, %s, %s, 'Gujarat Medical Council', %s, now()) returning id",
                     u, name, speciality, f'G-{str(u)[:6]}')
        if practice:
            self.as_user(u)
            self.call('select public.save_my_practice(%s, %s, %s, %s, %s, %s, %s, %s)', *practice)
        if hours is not None:
            self.as_user(u)
            self.call('select public.save_my_hours(%s)', json.dumps(hours))
        return u, d

    def patient(self):
        u = self.adult()
        self.agreed(u, gender=None)
        return u

    def book(self, u, d, when, for_self=True, name=None, age=None, reason=None):
        self.as_user(u)
        return self.call('select public.book_visit(%s, %s, %s, %s, %s, %s)', d, when, for_self, name, age, reason)

    def book_error(self, u, d, when, for_self=True, name=None, age=None, reason=None):
        self.as_user(u)
        return self.error('select public.book_visit(%s, %s, %s, %s, %s, %s)', d, when, for_self, name, age, reason)

    def free(self, u, d, day):
        self.as_user(u)
        return [datetime.datetime.fromisoformat(t) for t in self.call('select public.doctor_free_times(%s, %s)', d, day)]

    def find(self, u, q=None, city=None):
        self.as_user(u)
        return self.call('select public.find_doctors(%s, %s)', q, city)

    # ---- FB1 · find a doctor -------------------------------------------------------------------
    def test_fb_01_only_verified_active_doctors_with_a_practice_and_hours(self):
        _, ready = self.doctor('Asha Rao')
        self.doctor('Ravi Mehta', practice=None, hours=None)        # nothing saved
        self.doctor('Neha Shah', hours=[])                         # no hours
        held, _ = self.doctor('Imran Khan')
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", held)
        self.q("insert into public.doctors (full_name, hpr_id) values ('Not Verified', '12345678901234')")
        me = self.patient()
        found = self.find(me)
        self.assertEqual([f['full_name'] for f in found], ['Asha Rao'])
        f = found[0]
        self.assertEqual((f['id'], f['fee_rupees'], f['clinic_name'], f['city'], f['speciality'], f['online']),
                         (str(ready), 500, 'Rao Clinic', 'Ahmedabad', 'General physician', False))
        self.assertEqual(f['languages'], ['English', 'Gujarati', 'Hindi'])
        self.assertIsNotNone(f['next_free'])

    def test_fb_02_search_by_name_speciality_or_clinic_and_by_city(self):
        self.doctor('Asha Rao', 'General physician')
        self.doctor('Kiran Desai', 'Skin', practice=(300, 'Desai Skin Care', '4 MG Road, Camp', 'Pune', '411001', None,
                                                     ['Marathi'], 20))
        me = self.patient()
        self.assertEqual([f['full_name'] for f in self.find(me, 'skin')], ['Kiran Desai'])
        self.assertEqual([f['full_name'] for f in self.find(me, 'rao')], ['Asha Rao'])
        self.assertEqual([f['full_name'] for f in self.find(me, 'desai skin')], ['Kiran Desai'])
        self.assertEqual([f['full_name'] for f in self.find(me, None, ' pune ')], ['Kiran Desai'])
        self.assertEqual(self.find(me, 'heart'), [])
        self.assertEqual(len(self.find(me, '  ')), 2)

    def test_fb_03_the_soonest_free_first_and_never_yourself(self):
        u, _ = self.doctor('Asha Rao', hours=[{'weekday': (today() + datetime.timedelta(days=5)).isoweekday(),
                                               'starts': '09:00', 'ends': '10:00'}])
        self.doctor('Bela Iyer')
        me = self.patient()
        self.assertEqual([f['full_name'] for f in self.find(me)], ['Bela Iyer', 'Asha Rao'])
        self.assertNotIn('Asha Rao', [f['full_name'] for f in self.find(u)])

    def test_fb_04_a_doctor_online_shows_as_online(self):
        u, d = self.doctor()
        self.as_user(u)
        self.call('select public.set_doctor_presence(true)')
        me = self.patient()
        self.assertTrue(self.find(me)[0]['online'])

    # ---- FB2 · the doctor ----------------------------------------------------------------------
    def test_fb_05_the_doctors_page_shows_who_they_are_and_their_week(self):
        _, d = self.doctor()
        me = self.patient()
        self.as_user(me)
        page = self.call('select public.doctor_page(%s)', d)
        self.assertEqual((page['full_name'], page['council'], page['own'], page['online']),
                         ('Asha Rao', 'Gujarat Medical Council', False, False))
        self.assertTrue(page['registration_number'].startswith('G-'))
        self.assertEqual(page['practice']['visit_minutes'], 15)
        self.assertEqual(page['practice']['about'], 'General physician. I listen first.')
        self.assertEqual(len(page['hours']), 7)
        self.assertEqual(page['hours'][0], {'weekday': 1, 'starts': '09:00', 'ends': '13:00'})

    def test_fb_06_a_doctor_who_cant_be_booked_has_no_page(self):
        u, d = self.doctor()
        self.as_owner()
        self.q("update public.profiles set account_status = 'deletion_scheduled', "
               "deletion_scheduled_for = now() + interval '30 days' where id = %s", u)
        me = self.patient()
        self.as_user(me)
        self.assertIsNone(self.call('select public.doctor_page(%s)', d))
        self.assertEqual(self.free(me, d, today() + datetime.timedelta(days=2)), [])

    def test_fb_07_free_times_follow_their_hours_and_visit_length(self):
        _, d = self.doctor(hours=[{'weekday': w, 'starts': '09:00', 'ends': '10:00'} for w in range(1, 8)] +
                           [{'weekday': w, 'starts': '17:00', 'ends': '17:45'} for w in range(1, 8)])
        me = self.patient()
        day = today() + datetime.timedelta(days=2)
        self.assertEqual(self.free(me, d, day),
                         [at(day, 9), at(day, 9, 15), at(day, 9, 30), at(day, 9, 45),
                          at(day, 17), at(day, 17, 15), at(day, 17, 30)])

    def test_fb_08_only_the_next_14_days_and_never_the_past(self):
        _, d = self.doctor()
        me = self.patient()
        self.assertEqual(self.free(me, d, today() - datetime.timedelta(days=1)), [])
        self.assertEqual(self.free(me, d, today() + datetime.timedelta(days=14)), [])
        self.assertEqual(len(self.free(me, d, today() + datetime.timedelta(days=13))), 16)
        self.as_owner()
        soonest = self.one('select now() + interval \'30 minutes\'')
        for t in self.free(me, d, today()):
            self.assertGreaterEqual(t, soonest)

    # ---- FB3 · book ----------------------------------------------------------------------------
    def test_fb_10_booking_needs_the_yes_to_care(self):
        _, d = self.doctor()
        me = self.adult()
        self.assertEqual(self.book_error(me, d, at(today() + datetime.timedelta(days=2), 9))[0], 'consent_needed')

    def test_fb_11_booking_for_yourself_carries_your_name_and_age(self):
        _, d = self.doctor()
        me = self.patient()
        day = today() + datetime.timedelta(days=2)
        v = self.book(me, d, at(day, 9, 30), reason='  Fever for three days  ')
        self.assertEqual((v['status'], v['for_self'], v['visitor_name'], v['visitor_age'], v['fee_rupees'], v['reason']),
                         ('booked', True, 'Priya Sharma', 30, 500, 'Fever for three days'))
        self.assertEqual(datetime.datetime.fromisoformat(v['ends_at']), at(day, 9, 45))
        self.assertEqual(v['doctor']['clinic_name'], 'Rao Clinic')
        self.assertEqual(v['doctor']['address'], '12 Station Road, Navrangpura')
        # the time is no longer free
        self.assertNotIn(at(day, 9, 30), self.free(me, d, day))

    def test_fb_12_two_people_cant_have_the_same_time(self):
        _, d = self.doctor()
        a, b = self.patient(), self.patient()
        when = at(today() + datetime.timedelta(days=2), 10)
        self.book(a, d, when)
        self.assertEqual(self.book_error(b, d, when)[0], 'time_taken')
        # and the table itself won't take a second one
        self.as_owner()
        self.assertEqual(self.error("insert into public.appointments (patient_id, doctor_id, starts_at, ends_at, "
                                    "visitor_name, fee_rupees) values (%s, %s, %s, %s + interval '15 minutes', "
                                    "'Someone', 0)", b, d, when, when)[0][:9], 'duplicate')

    def test_fb_13_only_a_time_they_keep(self):
        _, d = self.doctor()
        me = self.patient()
        day = today() + datetime.timedelta(days=2)
        for bad in (at(day, 8, 45), at(day, 9, 5), at(day, 13), at(today() + datetime.timedelta(days=20), 9),
                    at(today() - datetime.timedelta(days=1), 9)):
            self.assertEqual(self.book_error(me, d, bad)[0], 'time_invalid', bad)

    def test_fb_14_for_someone_else_their_name_and_age_are_needed(self):
        _, d = self.doctor()
        me = self.patient()
        when = at(today() + datetime.timedelta(days=3), 11)
        self.assertEqual(self.book_error(me, d, when, False, None, 60), ('field_invalid', 'visitor_name'))
        self.assertEqual(self.book_error(me, d, when, False, 'K', 60), ('field_invalid', 'visitor_name'))
        self.assertEqual(self.book_error(me, d, when, False, 'Kamla Sharma', None), ('field_invalid', 'visitor_age'))
        self.assertEqual(self.book_error(me, d, when, False, 'Kamla Sharma', 121), ('field_invalid', 'visitor_age'))
        self.assertEqual(self.book_error(me, d, when, True, None, None, 'x' * 201), ('field_invalid', 'reason'))
        v = self.book(me, d, when, False, ' Kamla Sharma ', 62)
        self.assertEqual((v['for_self'], v['visitor_name'], v['visitor_age']), (False, 'Kamla Sharma', 62))

    def test_fb_15_one_visit_a_day_with_a_doctor_and_five_coming_up_at_most(self):
        _, d = self.doctor()
        me = self.patient()
        day = today() + datetime.timedelta(days=2)
        self.book(me, d, at(day, 9))
        self.assertEqual(self.book_error(me, d, at(day, 11))[0], 'already_booked')
        for n in range(3, 7):
            self.book(me, d, at(today() + datetime.timedelta(days=n), 9))
        self.assertEqual(self.book_error(me, d, at(today() + datetime.timedelta(days=7), 9))[0], 'too_many')

    def test_fb_16_not_with_your_own_practice_or_a_doctor_who_cant_be_booked(self):
        u, d = self.doctor()
        self.agreed(u, gender=None)
        when = at(today() + datetime.timedelta(days=2), 9)
        self.assertEqual(self.book_error(u, d, when)[0], 'own_practice')
        _, half = self.doctor('Ravi Mehta', practice=None, hours=None)
        me = self.patient()
        self.assertEqual(self.book_error(me, half, when)[0], 'doctor_unavailable')

    # ---- FB5 · your visits ---------------------------------------------------------------------
    def test_fb_17_your_visits_coming_up_first_soonest_first(self):
        _, d = self.doctor()
        _, e = self.doctor('Bela Iyer')
        me = self.patient()
        later = self.book(me, d, at(today() + datetime.timedelta(days=4), 9))
        sooner = self.book(me, e, at(today() + datetime.timedelta(days=2), 9))
        self.as_owner()
        past = self.one("insert into public.appointments (patient_id, doctor_id, starts_at, ends_at, visitor_name, "
                        "fee_rupees, status) values (%s, %s, now() - interval '3 days', now() - interval '3 days' + "
                        "interval '15 minutes', 'Priya Sharma', 500, 'done') returning id", me, d)
        self.as_user(me)
        got = self.call('select public.my_visits()')
        self.assertEqual([v['id'] for v in got], [sooner['id'], later['id'], str(past)])
        # nobody else sees them
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.call('select public.my_visits()'), [])
        self.as_user(other)
        self.assertIsNotNone(self.denied('select * from public.appointments'))

    def test_fb_18_cancel_a_visit_that_hasnt_started_and_its_time_frees_up(self):
        _, d = self.doctor()
        me = self.patient()
        day = today() + datetime.timedelta(days=2)
        v = self.book(me, d, at(day, 12))
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error('select public.cancel_visit(%s)', v['id'])[0], 'visit_not_open')
        self.as_user(me)
        got = self.call('select public.cancel_visit(%s)', v['id'])
        self.assertEqual((got['status'], got['cancelled_by']), ('cancelled', 'patient'))
        self.assertIn(at(day, 12), self.free(me, d, day))
        self.as_user(me)
        self.assertEqual(self.error('select public.cancel_visit(%s)', v['id'])[0], 'visit_not_open')
        # someone else can take it now
        self.book(other, d, at(day, 12))

    def test_fb_19_move_a_visit_to_another_free_time(self):
        _, d = self.doctor()
        me, other = self.patient(), self.patient()
        day = today() + datetime.timedelta(days=2)
        v = self.book(me, d, at(day, 9))
        self.book(other, d, at(day, 10))
        self.as_user(me)
        self.assertEqual(self.error('select public.move_visit(%s, %s)', v['id'], at(day, 10))[0], 'time_taken')
        self.as_user(other)
        self.assertEqual(self.error('select public.move_visit(%s, %s)', v['id'], at(day, 11))[0], 'visit_not_open')
        self.as_user(me)
        moved = self.call('select public.move_visit(%s, %s)', v['id'], at(day + datetime.timedelta(days=1), 11, 15))
        self.assertEqual(datetime.datetime.fromisoformat(moved['starts_at']), at(day + datetime.timedelta(days=1), 11, 15))
        self.assertEqual(datetime.datetime.fromisoformat(moved['ends_at']), at(day + datetime.timedelta(days=1), 11, 30))
        self.assertIn(at(day, 9), self.free(me, d, day))
        # not onto a day with another visit to the same doctor
        w = self.book(me, d, at(day, 9))
        self.as_user(me)
        self.assertEqual(self.error('select public.move_visit(%s, %s)', w['id'],
                                    at(day + datetime.timedelta(days=1), 12))[0], 'already_booked')

    def test_fb_20_an_account_that_leaves_gives_up_its_visits_to_come(self):
        doc, d = self.doctor()
        me, other = self.patient(), self.patient()
        day = today() + datetime.timedelta(days=2)
        mine = self.book(me, d, at(day, 9))
        theirs = self.book(other, d, at(day, 9, 15))
        self.as_user(me)
        self.call('select public.request_account_deletion()')
        self.as_owner()
        self.assertEqual(self.q('select status, cancelled_by from public.appointments where id = %s', mine['id']),
                         [('cancelled', 'patient')])
        self.q("update public.profiles set account_status = 'suspended' where id = %s", doc)
        self.assertEqual(self.q('select status, cancelled_by from public.appointments where id = %s', theirs['id']),
                         [('cancelled', 'doctor')])

    # ---- PR10 · the doctor's day ---------------------------------------------------------------
    def test_pr_52_the_doctor_sees_only_their_own_day(self):
        doc, d = self.doctor()
        _, e = self.doctor('Bela Iyer')
        me = self.patient()
        day = today() + datetime.timedelta(days=2)
        self.book(me, d, at(day, 9, 45), reason='Cough')
        self.book(self.patient(), e, at(day, 9))
        self.as_user(doc)
        got = self.call('select public.my_day(%s)', day)
        self.assertEqual([(v['visitor_name'], v['visitor_age'], v['reason'], v['status']) for v in got],
                         [('Priya Sharma', 30, 'Cough', 'booked')])
        self.as_user(me)
        self.assertEqual(self.error('select public.my_day(%s)', day)[0], 'not_a_verified_doctor')

    def visit_now(self, patient, d):
        """A visit that has just started, today in India (booking can't make one: it's under 30 minutes away). Each
        one a microsecond earlier than the last, so they never share a time."""
        self.as_owner()
        self._now = getattr(self, '_now', 0) + 1
        return self.one("insert into public.appointments (patient_id, doctor_id, starts_at, ends_at, visitor_name, "
                        "fee_rupees) values (%s, %s, now() - make_interval(secs => %s / 1e6), now() + interval "
                        "'15 minutes', 'Priya Sharma', 500) returning id", patient, d, self._now)

    def test_pr_53_here_then_seen_on_the_day(self):
        doc, d = self.doctor()
        v = self.visit_now(self.patient(), d)
        self.as_user(doc)
        self.assertEqual(self.call("select public.mark_visit(%s, 'arrived')", v)['status'], 'arrived')
        self.as_user(doc)
        self.assertEqual(self.call("select public.mark_visit(%s, 'done')", v)['status'], 'done')
        self.as_user(doc)
        self.assertEqual(self.error("select public.mark_visit(%s, 'arrived')", v)[0], 'visit_not_open')
        w = self.visit_now(self.patient(), d)
        self.as_user(doc)
        self.assertEqual(self.error("select public.mark_visit(%s, 'gone')", w)[0], 'status_unknown')

    def test_pr_54_didnt_come_only_after_its_time_and_never_ahead(self):
        doc, d = self.doctor()
        me = self.patient()
        later = self.book(me, d, at(today() + datetime.timedelta(days=2), 9))
        self.as_user(doc)
        self.assertEqual(self.error("select public.mark_visit(%s, 'arrived')", later['id'])[0], 'not_today')
        self.as_user(doc)
        self.assertEqual(self.error("select public.mark_visit(%s, 'missed')", later['id'])[0], 'not_yet')
        v = self.visit_now(self.patient(), d)
        self.as_user(doc)
        self.assertEqual(self.call("select public.mark_visit(%s, 'missed')", v)['status'], 'missed')
        # they came after all
        self.as_user(doc)
        self.assertEqual(self.call("select public.mark_visit(%s, 'arrived')", v)['status'], 'arrived')

    def test_pr_55_only_their_own_visits(self):
        _, d = self.doctor()
        other, _ = self.doctor('Bela Iyer')
        v = self.visit_now(self.patient(), d)
        self.as_user(other)
        self.assertEqual(self.error("select public.mark_visit(%s, 'arrived')", v)[0], 'visit_not_open')

    def test_pr_56_a_cancelled_visit_shows_who_cancelled_and_cant_be_marked(self):
        doc, d = self.doctor()
        me = self.patient()
        day = today() + datetime.timedelta(days=2)
        v = self.book(me, d, at(day, 9))
        self.as_user(me)
        self.call('select public.cancel_visit(%s)', v['id'])
        self.as_user(doc)
        got = self.call('select public.my_day(%s)', day)
        self.assertEqual((got[0]['status'], got[0]['cancelled_by']), ('cancelled', 'patient'))
        self.as_user(doc)
        self.assertEqual(self.error("select public.mark_visit(%s, 'missed')", v['id'])[0], 'visit_not_open')


if __name__ == '__main__':
    unittest.main()
