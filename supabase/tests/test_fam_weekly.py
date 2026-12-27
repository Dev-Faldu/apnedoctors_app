"""WEEKLY, the weekly fam brief (plan/deep/07-fam.md; FW-01 … FW-07): each person's last seven days, only what they
share with you, each look written in their "who looked"; someone you manage from your own account; counts only; a
note on Sunday evening.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest
import uuid

from test_getting_in import GettingIn, today

VIT = {'name': 'Vitamin D3 tablet', 'amount': 1, 'unit': 'tablet', 'schedule': 'fixed', 'morning': True, 'food': 'after'}


def sunday():
    d = today()
    return d + datetime.timedelta(days=(7 - d.isoweekday()) % 7)


class FamWeekly(GettingIn):
    def person(self, first='Priya'):
        u = self.new_user()
        self.basics(u, *self.years_ago(30), first=first)
        self.agreed(u, gender=None)
        return u

    def joined(self, shares=('visits', 'medicines', 'records', 'okay')):
        priya = self.person('Priya')
        self.as_user(priya)
        code = self.call("select public.fam_invite('Papa', 'father')")['code']
        papa = self.person('Rakesh')
        self.call('select public.fam_join(%s, %s::text[])', code, list(shares))
        link = self.call('select public.my_fam()')['look_out_for_me'][0]['id']
        return priya, papa, link

    def week(self, u):
        self.as_user(u)
        return self.call('select public.fam_weekly()')

    # ---- FW-01 · only what they share, each look written down --------------------------------------------------------
    def test_fw_01_only_what_they_share_and_every_look_is_in_their_who_looked(self):
        priya, papa, _ = self.joined(shares=('okay', 'records', 'hospital'))
        self.as_user(papa)
        self.call('select public.okay_today()')
        self.call("select public.save_record(%s, null, 'report', 'ECG', 'City Heart', null, %s)", uuid.uuid4(), today())
        w = self.week(priya)
        self.assertEqual((w['today'], w['from']), (today().isoformat(), (today() - datetime.timedelta(days=6)).isoformat()))
        p = w['people'][0]
        self.assertEqual((p['kind'], p['name'], p['okay_days'], p['records']['added']), ('shares', 'Papa', 1, 1))
        self.assertIsNone(p['visits'])
        self.assertIsNone(p['medicines'])
        self.assertNotIn('ECG', json.dumps(w), 'a count, never what a paper says')
        self.as_user(papa)
        looked = self.call('select public.who_looked()')
        self.assertEqual(sorted((x['who'], x['what']) for x in looked), [('Priya', 'okay'), ('Priya', 'records')],
                         'a hospital stay isn’t in the week, so no look at it is logged')

    # ---- FW-02 · their medicines' week, as marked -------------------------------------------------------------------
    def test_fw_02_their_doses_of_the_last_seven_days_as_marked(self):
        priya, papa, _ = self.joined(shares=('medicines',))
        self.as_user(papa)
        k = self.call('select public.add_own_medicine(null, %s)', json.dumps(VIT))['key']
        self.call('select public.log_dose(%s, %s, %s, %s, %s)', k, today(), 'morning', 'taken', None)
        own = k.split(':', 1)[1]
        self.as_owner()
        self.q("insert into public.med_doses (owner_id, own_id, day, slot, status) values (%s, %s, %s, 'morning', 'taken')",
               papa, own, today() - datetime.timedelta(days=8))
        m = self.week(priya)['people'][0]['medicines']
        self.assertEqual([x['item']['name'] for x in m['medicines']], ['Vitamin D3 tablet'])
        self.assertEqual([(x['day'], x['status']) for x in m['doses']], [(today().isoformat(), 'taken')],
                         'only the last seven days')

    # ---- FW-03 · someone you manage, from your own account ----------------------------------------------------------
    def test_fw_03_someone_you_manage_from_your_own_account_and_nobodys_look_is_logged(self):
        me = self.person('Priya')
        self.as_user(me)
        ba = self.call("select public.save_person('Ba', 'grandmother', 1950)")['id']
        k = self.call('select public.add_own_medicine(%s, %s)', ba, json.dumps(VIT))['key']
        self.call('select public.log_dose(%s, %s, %s, %s, %s)', k, today(), 'morning', 'skipped', None)
        p = self.week(me)['people'][0]
        self.assertEqual((p['kind'], p['name'], p['records']['added'], p['visits']['seen']), ('managed', 'Ba', 0, 0))
        self.assertEqual([x['status'] for x in p['medicines']['doses']], ['skipped'])
        self.assertNotIn('okay_days', p)
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.access_log'), 0)

    # ---- FW-04 · only your own links, only while they last ----------------------------------------------------------
    def test_fw_04_only_your_own_active_links(self):
        priya, papa, link = self.joined(shares=('okay',))
        stranger = self.person('Kiran')
        self.assertEqual(self.week(stranger)['people'], [])
        self.assertEqual(self.week(papa)['people'], [], 'the one who shares sees nobody of Priya’s')
        self.as_user(papa)
        self.call('select public.fam_leave(%s)', link)
        self.assertEqual(self.week(priya)['people'], [], 'stopped means stopped')

    # ---- FW-05 · the walls ------------------------------------------------------------------------------------------
    def test_fw_05_signed_in_and_cared_only(self):
        self.as_anon()
        self.assertIn('permission denied', self.error('select public.fam_weekly()')[0])
        u = self.new_user()
        self.basics(u, *self.years_ago(30), first='Asha')
        self.as_user(u)
        self.assertEqual(self.error('select public.fam_weekly()')[0], 'consent_needed')
        self.as_user(u)
        for f in ("private.fam_week_meds(%s, null, current_date, current_date)",
                  "private.fam_week_visits(%s, null, current_date)", "private.fam_week_records(%s, null, current_date)"):
            self.as_user(u)
            self.assertIn('permission denied', self.error('select ' + f, u)[0])

    # ---- FW-06 · the Sunday note ------------------------------------------------------------------------------------
    def test_fw_06_one_note_on_sunday_for_anyone_who_looks_out_for_someone(self):
        priya, papa, _ = self.joined(shares=('okay',))
        manager = self.person('Meera')
        self.as_user(manager)
        self.call("select public.save_person('Ba', 'grandmother', 1950)")
        self.person('Kiran')  # looks out for nobody
        self.as_owner()
        monday = sunday() + datetime.timedelta(days=1)
        self.assertEqual(self.one('select private.fam_weekly_notes(%s)', monday), 0, 'only on Sunday')
        self.assertEqual(self.one('select private.fam_weekly_notes(%s)', sunday()), 2)
        self.assertEqual(self.one('select private.fam_weekly_notes(%s)', sunday()), 0, 'once a week')
        notes = self.q("select user_id, title, body from public.moments where kind = 'fam_weekly' order by user_id")
        self.assertEqual(sorted(str(n[0]) for n in notes), sorted([str(priya), str(manager)]))
        self.assertTrue(all(n[1] == 'Your fam’s week' and 'Papa' not in n[2] and 'Ba' not in n[2] for n in notes))
        self.assertIsNotNone(papa)

    def test_fw_06_nobody_on_hold_gets_a_note(self):
        priya, _, _ = self.joined(shares=('okay',))
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", priya)
        self.assertEqual(self.one('select private.fam_weekly_notes(%s)', sunday()), 0)

    # ---- FW-07 · goes with the account ------------------------------------------------------------------------------
    def test_fw_07_the_note_goes_with_the_account(self):
        priya, _, _ = self.joined(shares=('okay',))
        self.as_owner()
        self.one('select private.fam_weekly_notes(%s)', sunday())
        self.q('delete from auth.users where id = %s', priya)
        self.assertEqual(self.one("select count(*) from public.moments where kind = 'fam_weekly'"), 0)


if __name__ == '__main__':
    unittest.main()
