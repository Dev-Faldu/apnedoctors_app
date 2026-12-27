"""Find care, book, the visit day and the doctor's Today, as the canvas has them (docs/product/specs/book.md: FC, BK,
VD, CR, PT, AC): places, kinds of doctor, tokens, the live queue, people I manage.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest

from test_getting_in import IST, GettingIn, today
from test_practice import PRACTICE

WEEK = [{'weekday': d, 'starts': '09:00', 'ends': '13:00'} for d in range(1, 8)]
IYER = (400, 'Iyer Clinic', '7 Lake Road', 'Ahmedabad', '380015', None, ['Hindi'], 15)


def at(day, hh, mm=0):
    return datetime.datetime.combine(day, datetime.time(hh, mm), tzinfo=IST)


def soon(n):
    return today() + datetime.timedelta(days=n)


class BookHelpers(GettingIn):
    """Doctors with practices and hours, patients, tokens: shared with test_consult."""

    # ---- helpers -------------------------------------------------------------------------------
    def doctor(self, name='Asha Rao', department='general', practice=PRACTICE, hours=WEEK, follow=0,
               facilities=('lab',), woman=True):
        u = self.new_user()
        self.basics(u, *self.years_ago(40), first=name.split()[0], gender='woman' if woman else 'man')
        self.as_owner()
        app = self.one("insert into public.pro_applications (user_id, kind, details, status) values "
                       "(%s, 'doctor', %s, 'approved') returning id", u, json.dumps({'registration_year': '2012'}))
        d = self.one("insert into public.doctors (user_id, full_name, speciality, council, registration_number, "
                     "verified_at, application_id) values (%s, %s, 'General physician', 'Gujarat Medical Council', "
                     "%s, now(), %s) returning id", u, name, f'G-{str(u)[:6]}', app)
        if practice:
            self.as_user(u)
            self.call('select public.save_my_practice(%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)', *practice,
                      department, follow, 'Room 2', list(facilities))
        if hours is not None:
            self.as_user(u)
            self.call('select public.save_my_hours(%s)', json.dumps(hours))
        return u, d

    def place_of(self, d):
        self.as_owner()
        return self.one('select place_id from public.doctor_practices where doctor_id = %s', d)

    def code_of(self, d):
        self.as_owner()
        return self.one('select pl.desk_code from public.places pl join public.doctor_practices dp '
                        'on dp.place_id = pl.id where dp.doctor_id = %s', d)

    def patient(self):
        u = self.adult()
        self.agreed(u, gender=None)
        return u

    def book(self, u, d, when, person=None, reason=None):
        self.as_user(u)
        return self.call('select public.book_visit(%s, %s, %s, %s)', d, when, person, reason)

    def book_error(self, u, d, when, person=None, reason=None):
        self.as_user(u)
        return self.error('select public.book_visit(%s, %s, %s, %s)', d, when, person, reason)

    def tokens(self, u, d, day):
        self.as_user(u)
        return [(t['token'], datetime.datetime.fromisoformat(t['at']), t['free'])
                for t in self.call('select public.doctor_tokens(%s, %s)', d, day)]

    def person(self, u, name='Savitaben Shah', relation='grandmother', year=1948):
        self.as_user(u)
        return self.call('select public.save_person(%s, %s, %s)', name, relation, year)

    def today_visit(self, patient, d, token, status='booked', minutes_ago=0):
        """A token today that has started (booking can't make one in the past), as the doctor's day would have it."""
        place = self.place_of(d)
        self.as_owner()
        return self.one(
            "insert into public.visits (patient_id, doctor_id, place_id, day, token, starts_at, ends_at, visitor_name, "
            "fee_rupees, status) values (%s, %s, %s, (now() at time zone 'Asia/Kolkata')::date, %s, "
            "now() - make_interval(mins => %s) - make_interval(secs => %s / 1e3), "
            "now() - make_interval(mins => %s) + interval '15 minutes', 'Kamla Sharma', 500, %s) returning id",
            patient, d, place, token, minutes_ago, token, minutes_ago, status)

class Book(BookHelpers):
    # ---- FC · find care ------------------------------------------------------------------------
    def test_fc_01_kinds_of_doctor_with_how_many(self):
        self.doctor('Asha Rao', 'general')
        self.doctor('Kiran Desai', 'skin', practice=(300, 'Desai Skin Care', '4 MG Road, Camp', 'Pune', '411001', None,
                                                     ['Marathi'], 20))
        self.doctor('Ravi Mehta', 'skin', practice=None, hours=None)
        me = self.patient()
        self.as_user(me)
        got = {k['key']: k['doctors'] for k in self.call('select public.care_departments()')}
        self.assertEqual(list(got)[:3], ['general', 'children', 'women'])
        self.assertEqual((got['general'], got['skin'], got['eyes']), (1, 1, 0))

    def test_fc_02_places_with_a_bookable_doctor_of_that_kind_never_yourself(self):
        u, d = self.doctor('Asha Rao', 'general')
        self.doctor('Kiran Desai', 'skin', practice=(300, 'Desai Skin Care', '4 MG Road, Camp', 'Pune', '411001', None,
                                                     ['Marathi'], 20))
        held, _ = self.doctor('Imran Khan', 'general', practice=(400, 'Khan Clinic', '9 Ring Road', 'Rajkot', '360001',
                                                                 None, ['Hindi'], 15))
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", held)
        me = self.patient()
        self.as_user(me)
        self.assertEqual([p['name'] for p in self.call('select public.find_places(null, null)')],
                         ['Desai Skin Care', 'Rao Clinic'])
        self.as_user(me)
        general = self.call("select public.find_places('general', null)")
        self.assertEqual([p['name'] for p in general], ['Rao Clinic'])
        place = general[0]
        self.assertEqual((place['city'], place['facilities'], place['lat']), ('Ahmedabad', ['lab'], None))
        doc = place['doctors'][0]
        self.assertEqual((doc['id'], doc['fee_rupees'], doc['woman'], doc['since'], doc['department']),
                         (str(d), 500, True, 2012, 'general'))
        self.assertIsNotNone(doc['next_free'])
        self.assertIn('wait_minutes', doc['today'])
        self.as_user(me)
        self.assertEqual([p['name'] for p in self.call("select public.find_places(null, 'pune')")], ['Desai Skin Care'])
        # a doctor never finds their own place
        self.as_user(u)
        self.assertEqual([p['name'] for p in self.call('select public.find_places(null, null)')], ['Desai Skin Care'])

    # ---- BK · book -----------------------------------------------------------------------------
    def test_bk_01_the_place_and_its_doctors(self):
        _, d = self.doctor()
        me = self.patient()
        self.as_user(me)
        page = self.call('select public.place_page(%s)', self.place_of(d))
        self.assertEqual((page['name'], page['address'], [x['full_name'] for x in page['doctors']]),
                         ('Rao Clinic', '12 Station Road, Navrangpura', ['Asha Rao']))
        self.as_user(me)
        self.assertIsNone(self.call('select public.place_page(gen_random_uuid())'))

    def test_bk_02_the_doctor_as_verified(self):
        _, d = self.doctor(follow=7)
        me = self.patient()
        self.as_user(me)
        page = self.call('select public.doctor_page(%s)', d)
        self.assertEqual((page['council'], page['since'], page['follow_up_days'], page['room'], page['own']),
                         ('Gujarat Medical Council', 2012, 7, 'Room 2', False))
        self.assertEqual(page['place']['name'], 'Rao Clinic')
        self.assertEqual(len(page['hours']), 7)

    def test_bk_03_tokens_numbered_through_the_day_taken_ones_not_free(self):
        _, d = self.doctor()
        me = self.patient()
        day = soon(2)
        toks = self.tokens(me, d, day)
        self.assertEqual(toks[0], (1, at(day, 9), True))
        self.assertEqual(toks[-1], (16, at(day, 12, 45), True))
        self.book(self.patient(), d, at(day, 9, 30))
        self.assertEqual(self.tokens(me, d, day)[2], (3, at(day, 9, 30), False))
        self.assertEqual(self.tokens(me, d, soon(14)), [])
        self.assertEqual(self.tokens(me, d, soon(-1)), [])

    def test_bk_04_people_i_manage(self):
        me = self.patient()
        ba = self.person(me)
        self.assertEqual((ba['name'], ba['relation'], ba['age']), ('Savitaben Shah', 'grandmother', today().year - 1948))
        self.as_user(me)
        self.assertEqual([p['id'] for p in self.call('select public.my_people()')], [ba['id']])
        for args, field in ((('K', 'mother', 1960), 'name'), (('Kamla', 'aunt-ish', 1960), 'relation'),
                            (('Kamla', 'mother', 1800), 'birth_year')):
            self.as_user(me)
            self.assertEqual(self.error('select public.save_person(%s, %s, %s)', *args), ('field_invalid', field))
        # only adults manage people; nobody else sees mine
        teen = self.teen()
        self.as_user(teen)
        self.assertEqual(self.error("select public.save_person('Kamla', 'mother', 1960)")[0], 'adults_only')
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.call('select public.my_people()'), [])
        self.as_user(other)
        self.assertIsNotNone(self.denied('select * from public.people_i_manage'))
        self.as_user(me)
        self.call('select public.remove_person(%s)', ba['id'])
        self.as_user(me)
        self.assertEqual(self.call('select public.my_people()'), [])

    def test_f6_02_a_child_under_13_is_booked_only_by_their_parent_as_someone_they_manage(self):
        _, d = self.doctor()
        parent = self.patient()
        child = self.person(parent, name='Aarav Sharma', relation='child', year=today().year - 6)
        self.assertEqual((child['relation'], child['age']), ('child', 6))
        token = self.book(parent, d, at(soon(2), 9, 30), person=child['id'])
        self.assertEqual((token['for_self'], token['visitor_name'], token['visitor_age']), (False, 'Aarav Sharma', 6))
        # a teen can't manage anyone, so can't book for a child either
        teen = self.teen()
        self.as_user(teen)
        self.assertEqual(self.error("select public.save_person('Aarav', 'child', %s)", today().year - 6)[0],
                         'adults_only')
        # someone else can't book for the parent's child
        other = self.patient()
        self.assertIsNotNone(self.book_error(other, d, at(soon(2), 10), person=child['id']))

    def test_bk_05_a_token_for_me_and_one_for_ba(self):
        _, d = self.doctor()
        me = self.patient()
        day = soon(2)
        mine = self.book(me, d, at(day, 9, 30), reason='  Fever for three days  ')
        self.assertEqual((mine['token'], mine['for_self'], mine['visitor_name'], mine['visitor_age'], mine['fee_rupees'],
                          mine['reason'], mine['status'], mine['live']),
                         (3, True, 'Priya Sharma', 30, 500, 'Fever for three days', 'booked', None))
        self.assertEqual((mine['place']['name'], mine['doctor']['room']), ('Rao Clinic', 'Room 2'))
        ba = self.person(me)
        hers = self.book(me, d, at(day, 10), person=ba['id'])
        self.assertEqual((hers['token'], hers['for_self'], hers['visitor_name'], hers['visitor_age']),
                         (5, False, 'Savitaben Shah', today().year - 1948))
        # someone else's person can't be booked
        other = self.patient()
        self.assertEqual(self.book_error(other, d, at(day, 11), person=ba['id'])[0], 'not_found')

    def test_bk_07_one_person_per_token(self):
        _, d = self.doctor()
        a, b = self.patient(), self.patient()
        when = at(soon(2), 10)
        self.book(a, d, when)
        self.assertEqual(self.book_error(b, d, when)[0], 'time_taken')
        place = self.place_of(d)
        self.as_owner()
        self.assertEqual(self.error("insert into public.visits (patient_id, doctor_id, place_id, day, token, starts_at, "
                                    "ends_at, visitor_name, fee_rupees) values (%s, %s, %s, %s, 5, %s, "
                                    "%s + interval '15 minutes', 'Someone', 0)",
                                    b, d, place, soon(2), when, when)[0][:9], 'duplicate')

    def test_bk_08_a_paused_doctor_takes_no_tokens_before_they_are_back(self):
        u, d = self.doctor()
        me = self.patient()
        self.as_user(u)
        self.call("select public.set_bookings_paused(now() + interval '20 hours')")
        self.as_owner()
        back = self.one('select paused_until from public.doctor_practices where doctor_id = %s', d)
        day = soon(1)
        before = [t for t in self.tokens(me, d, day) if t[1] < back]
        self.assertTrue(all(not t[2] for t in before))
        if before:
            self.assertEqual(self.book_error(me, d, before[-1][1])[0], 'doctor_paused')
        self.as_user(me)
        self.assertIsNotNone(self.call('select public.doctor_page(%s)', d)['paused_until'])
        # after the pause, tokens are free again
        self.assertTrue(all(t[2] for t in self.tokens(me, d, soon(3))))

    def test_bk_09_the_rules(self):
        u, d = self.doctor()
        day = soon(2)
        newcomer = self.adult()
        self.assertEqual(self.book_error(newcomer, d, at(day, 9))[0], 'consent_needed')
        self.agreed(u, gender=None)
        self.assertEqual(self.book_error(u, d, at(day, 9))[0], 'own_practice')
        me = self.patient()
        for bad in (at(day, 8, 45), at(day, 9, 5), at(day, 13), at(soon(20), 9), at(soon(-1), 9)):
            self.assertEqual(self.book_error(me, d, bad)[0], 'time_invalid', bad)
        self.book(me, d, at(day, 9))
        self.assertEqual(self.book_error(me, d, at(day, 11))[0], 'already_booked')
        # Ba can still see the same doctor that day
        ba = self.person(me)
        self.book(me, d, at(day, 11), person=ba['id'])
        for n in range(3, 6):
            self.book(me, d, at(soon(n), 9))
        self.assertEqual(self.book_error(me, d, at(soon(6), 9))[0], 'too_many')
        _, half = self.doctor('Ravi Mehta', practice=None, hours=None)
        self.assertEqual(self.book_error(self.patient(), half, at(day, 9))[0], 'doctor_unavailable')

    def test_bk_10_a_follow_up_within_the_window_is_free(self):
        _, d = self.doctor(follow=7)
        me = self.patient()
        self.today_visit(me, d, 1, status='done', minutes_ago=60)
        again = self.book(me, d, at(soon(3), 9))
        self.assertEqual((again['follow_up'], again['fee_rupees']), (True, 0))
        # Ba never saw this doctor: she pays
        ba = self.person(me)
        self.assertEqual(self.book(me, d, at(soon(3), 10), person=ba['id'])['fee_rupees'], 500)

    # ---- VD · the visit day --------------------------------------------------------------------
    def test_vd_02_check_in_with_the_desk_code(self):
        _, d = self.doctor()
        me = self.patient()
        v = self.today_visit(me, d, 3)
        code = self.code_of(d)
        self.as_user(me)
        self.assertEqual(self.error("select public.check_in(%s, 'WRONG1')", v)[0], 'wrong_code')
        self.as_user(me)
        got = self.call('select public.check_in(%s, %s)', v, f' {code[:3].lower()} {code[3:]} ')
        self.assertEqual(got['status'], 'checked_in')
        self.as_user(me)
        self.assertEqual(self.error('select public.check_in(%s, %s)', v, code)[0], 'visit_not_open')
        later = self.book(me, d, at(soon(2), 9))
        self.as_user(me)
        self.assertEqual(self.error('select public.check_in(%s, %s)', later['id'], code)[0], 'not_today')
        self.as_user(me)
        self.assertEqual(self.call('select public.place_by_code(%s)', code.lower())['name'], 'Rao Clinic')
        self.as_user(me)
        self.assertIsNone(self.call("select public.place_by_code('ZZZZ99')"))

    def test_vd_03_your_place_live(self):
        _, d = self.doctor()
        me = self.patient()
        self.today_visit(self.patient(), d, 1, status='done', minutes_ago=50)
        self.today_visit(self.patient(), d, 2, status='in_room', minutes_ago=40)
        self.today_visit(self.patient(), d, 3, status='checked_in', minutes_ago=30)
        self.today_visit(self.patient(), d, 4, status='missed', minutes_ago=20)
        v = self.today_visit(me, d, 5, minutes_ago=10)
        self.as_user(me)
        live = self.call('select public.visit_live(%s)', v)['live']
        self.assertEqual((live['now_seeing'], live['ahead'], live['wait_minutes']), (2, 2, 30))
        self.assertEqual([b['state'] for b in live['beads']], ['seen', 'now', 'waiting', 'gone', 'you'])
        self.assertLess(datetime.datetime.fromisoformat(live['be_there_by']),
                        datetime.datetime.fromisoformat(live['turn_at']))
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.error('select public.visit_live(%s)', v)[0], 'not_found')

    def test_vd_01_running_late_shows_on_the_doctors_day(self):
        u, d = self.doctor()
        me = self.patient()
        v = self.today_visit(me, d, 3)
        self.as_user(me)
        self.assertTrue(self.call('select public.running_late(%s)', v)['running_late'])
        self.as_user(u)
        day = self.call("select public.my_day((now() at time zone 'Asia/Kolkata')::date)")
        self.assertTrue(day['visits'][0]['running_late'])

    # ---- CR · your care ------------------------------------------------------------------------
    def test_cr_01_my_visits_coming_up_first_only_mine(self):
        _, d = self.doctor()
        _, e = self.doctor('Bela Iyer', practice=IYER)
        me = self.patient()
        later = self.book(me, d, at(soon(4), 9))
        sooner = self.book(me, e, at(soon(2), 9))
        past = self.today_visit(me, d, 1, status='done', minutes_ago=90)
        self.as_user(me)
        self.assertEqual([v['id'] for v in self.call('select public.my_visits()')],
                         [sooner['id'], later['id'], str(past)])
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.call('select public.my_visits()'), [])
        self.as_user(other)
        self.assertIsNotNone(self.denied('select * from public.visits'))

    def test_cr_02_cancel_and_move(self):
        _, d = self.doctor()
        me, other = self.patient(), self.patient()
        day = soon(2)
        v = self.book(me, d, at(day, 9))
        self.book(other, d, at(day, 10))
        self.as_user(me)
        self.assertEqual(self.error('select public.move_visit(%s, %s)', v['id'], at(day, 10))[0], 'time_taken')
        self.as_user(other)
        self.assertEqual(self.error('select public.move_visit(%s, %s)', v['id'], at(day, 11))[0], 'visit_not_open')
        self.as_user(me)
        moved = self.call('select public.move_visit(%s, %s)', v['id'], at(soon(3), 11, 15))
        self.assertEqual((moved['token'], datetime.datetime.fromisoformat(moved['starts_at'])), (10, at(soon(3), 11, 15)))
        self.assertTrue(self.tokens(me, d, day)[0][2])
        self.as_user(me)
        gone = self.call('select public.cancel_visit(%s)', v['id'])
        self.assertEqual((gone['status'], gone['cancelled_by']), ('cancelled', 'patient'))
        self.as_user(me)
        self.assertEqual(self.error('select public.cancel_visit(%s)', v['id'])[0], 'visit_not_open')
        self.assertTrue(self.tokens(me, d, soon(3))[9][2])

    # ---- PT · the doctor's Today ---------------------------------------------------------------
    def test_pt_01_the_doctors_day_with_the_desk_code(self):
        u, d = self.doctor()
        me = self.patient()
        self.book(me, d, at(soon(2), 9, 45), reason='Cough')
        _, e = self.doctor('Bela Iyer', practice=IYER)
        self.book(self.patient(), e, at(soon(2), 9))
        self.as_user(u)
        got = self.call('select public.my_day(%s)', soon(2))
        self.assertEqual(got['place']['desk_code'], self.code_of(d))
        self.assertEqual([(v['token'], v['visitor_name'], v['visitor_age'], v['reason']) for v in got['visits']],
                         [(4, 'Priya Sharma', 30, 'Cough')])
        self.as_user(me)
        self.assertEqual(self.error('select public.my_day(%s)', soon(2))[0], 'not_a_verified_doctor')

    def test_pt_03_call_in_start_seen_and_the_patient_sees_their_turn(self):
        u, d = self.doctor()
        me = self.patient()
        v = self.today_visit(me, d, 3)
        self.as_user(u)
        self.assertEqual(self.call("select public.advance_visit(%s, 'called')", v)['status'], 'called')
        self.as_user(me)
        self.assertEqual(self.call('select public.visit_live(%s)', v)['status'], 'called')
        self.as_user(u)
        self.assertEqual(self.call("select public.advance_visit(%s, 'in_room')", v)['status'], 'in_room')
        self.as_user(u)
        self.assertEqual(self.call("select public.advance_visit(%s, 'done')", v)['status'], 'done')
        self.as_user(u)
        self.assertEqual(self.error("select public.advance_visit(%s, 'called')", v)[0], 'visit_not_open')
        w = self.today_visit(self.patient(), d, 4)
        self.as_user(u)
        self.assertEqual(self.error("select public.advance_visit(%s, 'gone')", w)[0], 'status_unknown')

    def test_pt_03_didnt_come_only_once_its_time_has_come(self):
        u, d = self.doctor()
        me = self.patient()
        later = self.book(me, d, at(soon(2), 9))
        self.as_user(u)
        self.assertEqual(self.error("select public.advance_visit(%s, 'called')", later['id'])[0], 'not_today')
        self.as_user(u)
        self.assertEqual(self.error("select public.advance_visit(%s, 'missed')", later['id'])[0], 'not_yet')
        v = self.today_visit(self.patient(), d, 3, minutes_ago=5)
        self.as_user(u)
        self.assertEqual(self.call("select public.advance_visit(%s, 'missed')", v)['status'], 'missed')
        # they came after all
        self.as_user(u)
        self.assertEqual(self.call("select public.advance_visit(%s, 'called')", v)['status'], 'called')

    def test_pt_06_only_their_own(self):
        _, d = self.doctor()
        other, _ = self.doctor('Bela Iyer', practice=IYER)
        v = self.today_visit(self.patient(), d, 3)
        self.as_user(other)
        self.assertEqual(self.error("select public.advance_visit(%s, 'called')", v)[0], 'visit_not_open')

    # ---- AC ------------------------------------------------------------------------------------
    def test_ac_01_an_account_that_leaves_gives_up_its_tokens_to_come(self):
        doc, d = self.doctor()
        me, other = self.patient(), self.patient()
        day = soon(2)
        mine = self.book(me, d, at(day, 9))
        theirs = self.book(other, d, at(day, 9, 15))
        self.as_user(me)
        self.call('select public.request_account_deletion()')
        self.as_owner()
        self.assertEqual(self.q('select status, cancelled_by from public.visits where id = %s', mine['id']),
                         [('cancelled', 'patient')])
        self.q("update public.profiles set account_status = 'suspended' where id = %s", doc)
        self.assertEqual(self.q('select status, cancelled_by from public.visits where id = %s', theirs['id']),
                         [('cancelled', 'doctor')])


if __name__ == '__main__':
    unittest.main()
