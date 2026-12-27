"""The visit day's queue notes (20261228090000_queue_notes; plan/deep/03 F2-01, deep 04 V6-01, V6-02): when a doctor's
day starts, and the two notes a doctor sets that everyone waiting reads: stepped out, an emergency came in.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import unittest

from test_book import BookHelpers


class QueueNotes(BookHelpers):

    def live(self, p, visit):
        self.as_user(p)
        return self.call('select public.visit_live(%s)', visit)['live']

    def test_f2_01_a_doctors_day_says_when_it_starts(self):
        du, d = self.doctor(hours=[{'weekday': w, 'starts': '10:00', 'ends': '13:00'} for w in range(1, 8)]
                            + [{'weekday': w, 'starts': '17:00', 'ends': '19:00'} for w in range(1, 8)])
        p = self.patient()
        self.as_user(p)
        page = self.call('select public.doctor_page(%s)', d)
        today = page['today'] if 'today' in page else page['doctor']['today']
        self.assertEqual((today['in_from'], today['in_till']), ('10:00', '19:00'))
        self.assertIsNone(today['now_seeing'])

    def test_v6_01_stepped_out_is_read_by_everyone_waiting_until_they_are_back(self):
        du, d = self.doctor()
        a, b = self.patient(), self.patient()
        self.today_visit(a, d, 1, status='in_room', minutes_ago=20)
        mine = self.today_visit(b, d, 2, status='checked_in', minutes_ago=10)
        self.assertIsNone(self.live(b, mine)['note'])
        self.as_user(du)
        note = self.call("select public.set_queue_note('stepped_out')")
        self.assertEqual(note['note'], 'stepped_out')
        live = self.live(b, mine)
        self.assertEqual(live['note']['note'], 'stepped_out')
        self.assertIsNotNone(live['note']['at'])
        # the doctor's own day says it's on
        self.as_user(du)
        self.assertEqual(self.call('select public.my_day(current_date)')['note']['note'], 'stepped_out')
        # back: calling someone in after it ends it by itself
        self.as_owner()
        self.q("update public.visits set status = 'called', called_at = clock_timestamp() where id = %s", mine)
        self.as_user(du)
        self.assertIsNone(self.call('select public.my_day(current_date)')['note'])
        # or they say they're back
        self.call("select public.set_queue_note('stepped_out')")
        self.assertIsNone(self.call('select public.set_queue_note(null)'))
        self.assertIsNone(self.call('select public.my_day(current_date)')['note'])

    def test_v6_02_an_emergency_came_in_never_says_who_and_ends_on_its_own(self):
        du, d = self.doctor()
        p = self.patient()
        mine = self.today_visit(p, d, 3, status='checked_in', minutes_ago=5)
        self.as_user(du)
        self.call("select public.set_queue_note('emergency')")
        live = self.live(p, mine)
        self.assertEqual(live['note']['note'], 'emergency')
        self.assertEqual(set(live['note']), {'note', 'at'})
        # 90 minutes on, it's over
        self.as_owner()
        self.q("update public.doctor_practices set queue_note_at = now() - interval '91 minutes' where doctor_id = %s", d)
        self.assertIsNone(self.live(p, mine)['note'])

    def test_v6_notes_only_the_doctor_sets_them_for_their_own_practice(self):
        du, d = self.doctor()
        p = self.patient()
        self.as_user(p)
        self.assertEqual(self.error("select public.set_queue_note('stepped_out')")[0], 'not_a_verified_doctor')
        self.as_user(du)
        self.assertEqual(self.error("select public.set_queue_note('lunch')"), ('field_invalid', 'note'))
        nu, _ = self.doctor(name='No Practice', practice=None, hours=None)
        self.as_user(nu)
        self.assertEqual(self.error("select public.set_queue_note('emergency')")[0], 'practice_needed')
        self.as_anon()
        self.assertIsNotNone(self.error("select public.set_queue_note('emergency')"))


if __name__ == '__main__':
    unittest.main()
