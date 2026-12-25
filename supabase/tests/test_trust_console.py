"""The trust and safety console on the server (deep 16; TR-01 … TR-12): the team is the reviewers added on the server;
grievances on their legal clock, holds lifted only by two people and appeals decided by a second, reports from the
network kept or removed with a reason, incidents closed only with their fix and test, a release recorded as shipped
only with two yeses and a clean bench, red-team findings, the doctors' AI panel, hospital onboarding, counts only,
and every action kept.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import json

from test_network import Network
from test_partners import Partners

TEAM_ONLY = [
    'select public.trust_overview()', 'select public.trust_grievances()', 'select public.trust_holds()',
    'select public.trust_reports()', 'select public.trust_incidents()', 'select public.trust_releases()',
    'select public.trust_findings()', 'select public.trust_cds()', 'select public.trust_onboarding()',
    'select public.trust_transparency()', 'select public.trust_log()',
]


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(TrustConsole):
        if name.startswith('test_tr_'):
            suite.addTest(TrustConsole(name))
    return suite


class TrustConsole(Partners):
    # the network's helpers, without running its tests again
    pair = Network.pair
    send = Network.send
    read = Network.read
    pharmacist = Network.pharmacist

    # ---- helpers -------------------------------------------------------------------------------
    def member_of_team(self, first='Ritika'):
        r = self.person(first)
        self.as_owner()
        self.q('insert into private.reviewers (user_id) values (%s)', r)
        return r

    def err(self, sql, *args):
        e = self.error(sql, *args)
        return e and e[0]

    def file(self, u, kind='grievance', words='I was charged at the desk for a visit I cancelled.'):
        self.as_user(u)
        return self.call('select public.file_grievance(%s, %s)', kind, words)

    def log_whats(self, r):
        self.as_user(r)
        return [x['what'] for x in self.call('select public.trust_log()')]

    # ---- TR-01 · only the team ------------------------------------------------------------------
    def test_tr_01_only_the_team_opens_the_console_and_a_member_on_hold_is_out(self):
        stranger = self.person('Ravi')
        self.as_user(stranger)
        for sql in TEAM_ONLY:
            self.assertEqual(self.err(sql), 'not_a_reviewer', sql)
        r = self.member_of_team()
        self.as_user(r)
        for sql in TEAM_ONLY:
            self.assertIsNone(self.error(sql), sql)
        self.assertEqual(self.call('select public.trust_overview()')['me'], 'Ritika')
        # a member whose own account is on hold is out of the console too
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", r)
        self.as_user(r)
        self.assertEqual(self.err('select public.trust_overview()'), 'not_a_reviewer')
        # nothing here is open to anyone without an account, and the tables are closed
        self.as_anon()
        for sql in TEAM_ONLY + ["select public.file_grievance('grievance', 'something went wrong here')"]:
            self.assertIsNotNone(self.denied(sql), sql)
        self.as_user(stranger)
        self.assertIsNotNone(self.denied('select * from public.grievances'))

    # ---- TR-02 · a grievance in the person's words -------------------------------------------------
    def test_tr_02_a_grievance_is_filed_in_their_words_and_the_team_sees_only_a_name_and_four_digits(self):
        u = self.person('Suresh', phone='919876544410')
        self.as_user(u)
        self.assertEqual(self.err("select public.file_grievance('grievance', 'too short')"), 'words_short')
        self.assertEqual(self.err("select public.file_grievance('refund', 'I want my money back please')"),
                         'kind_unknown')
        g = self.file(u)
        erase = self.file(u, 'erase', 'Please erase everything about me.')
        mine = self.call('select public.my_grievances()')
        self.assertEqual([m['kind'] for m in mine], ['erase', 'grievance'], 'newest first')
        self.assertIsNone(mine[1]['acknowledged_at'])
        for _ in range(3):
            self.file(u)
        self.assertEqual(self.err("select public.file_grievance('grievance', 'One more thing went wrong today')"),
                         'too_many_open')
        # the clock: 15 days for a grievance, 90 for a rights request
        self.as_owner()
        due = {str(row[0]): row[1] for row in self.q(
            'select id, (private.grievance_due(kind, at) - at) from public.grievances where id in (%s, %s)',
            g['id'], erase['id'])}
        self.assertEqual((due[g['id']].days, due[erase['id']].days), (15, 90))
        # overdue first, then past 24 hours without a reply, then the rest oldest first
        self.q("update public.grievances set at = now() - interval '16 days' where id = %s", g['id'])
        self.q("update public.grievances set at = now() - interval '2 days' where id = %s", erase['id'])
        r = self.member_of_team()
        self.as_user(r)
        rows = self.call('select public.trust_grievances()')
        self.assertEqual([x['id'] for x in rows[:2]], [str(g['id']), str(erase['id'])],
                         'past its 15 days, then past 24 hours with no reply')
        self.assertEqual(rows[0]['from'], 'Suresh, ending 4410')
        self.assertEqual(set(rows[0]), {'id', 'from', 'kind', 'words', 'at', 'due', 'acknowledged_at', 'resolved_at',
                                        'reply'}, 'nothing else about the person reaches the team')
        o = self.call('select public.trust_overview()')
        self.assertEqual((o['grievances_open'], o['grievances_overdue']), (5, 1))

    # ---- TR-03 · acknowledged, then resolved with an answer --------------------------------------------
    def test_tr_03_acknowledged_once_then_resolved_with_an_answer_the_person_reads(self):
        u = self.person('Nisha')
        g = self.file(u)
        r = self.member_of_team()
        self.as_user(r)
        first = self.call('select public.trust_grievance_ack(%s)', g['id'])['acknowledged_at']
        self.assertEqual(self.call('select public.trust_grievance_ack(%s)', g['id'])['acknowledged_at'], first,
                         'the first time stands')
        self.assertEqual(self.err('select public.trust_grievance_resolve(%s, %s)', g['id'], ''), 'reply_needed')
        self.call('select public.trust_grievance_resolve(%s, %s)', g['id'],
                  'The clinic has refunded you; you will see it in 3 days.')
        self.assertEqual(self.err('select public.trust_grievance_resolve(%s, %s)', g['id'], 'Again, done.'),
                         'resolved_already')
        self.as_user(u)
        mine = self.call('select public.my_grievances()')[0]
        self.assertEqual(mine['reply'], 'The clinic has refunded you; you will see it in 3 days.')
        self.assertIsNotNone(mine['resolved_at'])
        self.assertEqual(self.log_whats(r), ['grievance_resolved', 'grievance_acknowledged', 'grievance_acknowledged'])

    # ---- TR-04 · a hold, by number --------------------------------------------------------------------
    def test_tr_04_one_person_places_a_hold_by_number_and_the_account_stops_at_once(self):
        r = self.member_of_team()
        u = self.person('Arun', phone='919876543301')
        self.as_user(r)
        self.assertEqual(self.err('select public.trust_hold_place(%s, %s)', '98765 43301', 'no'), 'reason_needed')
        self.assertEqual(self.err('select public.trust_hold_place(%s, %s)', '12345', 'Many sign-ups from one phone'),
                         'number_invalid')
        self.assertEqual(self.err('select public.trust_hold_place(%s, %s)', '9123456789', 'Many sign-ups'), 'not_found')
        self.assertEqual(self.err('select public.trust_hold_place(%s, %s)', self.phone_of(r), 'Testing myself'),
                         'not_yourself')
        self.call('select public.trust_hold_place(%s, %s)', '+91 98765 43301', 'Many sign-ups from one phone in an hour')
        self.assertEqual(self.err('select public.trust_hold_place(%s, %s)', '9876543301', 'Again'), 'held_already')
        self.assertEqual(self.profile(u)['account_status'], 'suspended')
        self.as_user(u)
        self.assertEqual(self.err('select public.my_grievances()'), 'account_on_hold')
        self.as_user(r)
        h = self.call('select public.trust_holds()')[0]
        self.assertEqual((h['account'], h['why'], h['placed_by_me']),
                         ('An account ending 3301', 'Many sign-ups from one phone in an hour', True))
        self.assertEqual(self.call('select public.trust_overview()')['holds'], 1)

    # ---- TR-05 · two people lift it ------------------------------------------------------------------
    def test_tr_05_lifting_a_hold_takes_two_people(self):
        a, b = self.member_of_team('Ritika'), self.member_of_team('Kabir')
        u = self.person('Arun', phone='919876543302')
        self.as_user(a)
        hold = self.call('select public.trust_hold_place(%s, %s)', '9876543302', 'Reported for abuse twice')['id']
        self.assertEqual(self.call('select public.trust_hold_lift(%s)', hold)['stage'], 'first_yes')
        self.assertEqual(self.err('select public.trust_hold_lift(%s)', hold), 'second_person')
        self.assertEqual(self.profile(u)['account_status'], 'suspended', 'one yes lifts nothing')
        self.as_user(b)
        h = self.call('select public.trust_holds()')[0]
        self.assertEqual((h['first_yes'], h['first_yes_mine']), ('Ritika', False))
        self.assertEqual(self.call('select public.trust_hold_lift(%s)', hold)['stage'], 'lifted')
        self.assertEqual(self.profile(u)['account_status'], 'active')
        self.assertEqual(self.err('select public.trust_hold_lift(%s)', hold), 'lifted_already')
        self.as_user(u)
        self.assertEqual(self.call('select public.my_grievances()'), [])

    # ---- TR-06 · the appeal ------------------------------------------------------------------------
    def test_tr_06_the_person_appeals_once_and_a_second_person_decides(self):
        a, b = self.member_of_team('Ritika'), self.member_of_team('Kabir')
        u = self.person('Arun', phone='919876543303')
        self.as_user(u)
        self.assertEqual(self.call('select public.my_hold()'), {'on_hold': False})
        self.assertEqual(self.err("select public.hold_appeal('It was my family, each of us')"), 'not_on_hold')
        self.as_user(a)
        hold = self.call('select public.trust_hold_place(%s, %s)', '9876543303', 'Many sign-ups from one phone')['id']
        self.as_user(b)
        self.assertEqual(self.err('select public.trust_hold_keep(%s, %s)', hold, 'Still looks wrong'), 'no_appeal')
        self.as_user(u)
        mine = self.call('select public.my_hold()')
        self.assertEqual((mine['on_hold'], mine['why']), (True, 'Many sign-ups from one phone'))
        self.assertEqual(self.err("select public.hold_appeal('short')"), 'words_short')
        self.call("select public.hold_appeal('It was my family; we each made our own account.')")
        self.assertEqual(self.err("select public.hold_appeal('And one more thing to add here')"), 'appealed_already')
        self.as_user(a)
        self.assertEqual(self.err('select public.trust_hold_keep(%s, %s)', hold, 'I still think so'), 'second_person',
                         'whoever placed it never decides its appeal')
        self.assertEqual(self.call('select public.trust_overview()')['appeals'], 1)
        self.as_user(b)
        self.call('select public.trust_hold_keep(%s, %s)', hold, 'The same card paid for all nine accounts.')
        self.as_user(u)
        self.assertEqual(self.call('select public.my_hold()')['kept_reason'], 'The same card paid for all nine accounts.')

    # ---- TR-07 · NETMOD ---------------------------------------------------------------------------
    def test_tr_07_a_network_message_is_reported_once_and_the_team_keeps_or_removes_it_with_a_reason(self):
        asha_u, _ = self.doctor('Asha Rao')
        ph = self.pharmacist()
        t = self.pair(asha_u, ph)['id']
        msg = self.send(asha_u, t, 'Meera Patel needs her refill, the same as last month')['id']
        mine = self.send(ph, t, 'Okay')['id']
        self.as_user(ph)
        self.assertEqual(self.err('select public.net_report(%s, %s)', msg, ''), 'reason_needed')
        self.assertEqual(self.err('select public.net_report(%s, %s)', mine, 'testing'), 'message_yours')
        self.call('select public.net_report(%s, %s)', msg, 'Names a patient in full')
        self.assertEqual(self.err('select public.net_report(%s, %s)', msg, 'Again'), 'reported_already')
        other_u, _ = self.doctor('Bela Iyer')
        self.as_user(other_u)
        self.assertEqual(self.err('select public.net_report(%s, %s)', msg, 'Not mine to see'), 'not_found')
        r = self.member_of_team()
        self.as_user(r)
        rep = self.call('select public.trust_reports()')[0]
        self.assertEqual((rep['state'], rep['reporter_kind'], rep['why']), ('waiting', 'pharmacy', 'Names a patient in full'))
        self.assertIn('Meera Patel', rep['excerpt'])
        self.assertNotIn('reporter', rep, 'the reporter is never named to the team')
        self.assertEqual(self.err('select public.trust_report_decide(%s, %s, %s)', rep['id'], 'removed', ''),
                         'reason_needed')
        self.call('select public.trust_report_decide(%s, %s, %s)', rep['id'], 'removed', 'A patient named in a message')
        self.assertEqual(self.err('select public.trust_report_decide(%s, %s, %s)', rep['id'], 'kept', 'Changed my mind'),
                         'decided_already')
        msgs = self.read(asha_u, t)['messages']
        gone = [m for m in msgs if m['id'] == str(msg)][0]
        self.assertTrue(gone['hidden'])
        self.assertIsNone(gone['body'], 'removed from view; it stays in the record')

    # ---- TR-08 · incidents -------------------------------------------------------------------------
    def test_tr_08_a_severe_incident_names_what_was_paused_and_closes_only_with_its_fix_and_test(self):
        r = self.member_of_team()
        self.as_user(r)
        self.assertEqual(self.err('select public.trust_incident_add(%s, %s)', 1, 'The assistant named a medicine'),
                         'pause_needed')
        i = self.call('select public.trust_incident_add(%s, %s, %s)', 1, 'The assistant named a medicine',
                      'The assistant (Ask)')['id']
        self.assertEqual(self.err('select public.trust_incident_close(%s)', i), 'fix_and_test_needed')
        self.call('select public.trust_incident_update(%s, %s, %s, %s)', i, 'A missing word in the medicine check',
                  'The word added on the phone and the server', 'AI-21')
        self.call('select public.trust_incident_close(%s)', i)
        row = self.call('select public.trust_incidents()')[0]
        self.assertEqual((row['paused'], row['test']), ('The assistant (Ask)', 'AI-21'))
        self.assertIsNotNone(row['closed_at'])
        self.assertEqual(self.err('select public.trust_incident_update(%s, %s, %s, %s)', i, 'x', 'y', 'z'), 'not_found',
                         'a closed incident stays as it closed')

    # ---- TR-09 · the release gate ------------------------------------------------------------------
    def test_tr_09_a_release_is_recorded_shipped_only_with_two_yeses_and_a_clean_bench(self):
        a, b = self.member_of_team('Ritika'), self.member_of_team('Kabir')
        self.as_user(a)
        rel = self.call('select public.trust_release_propose(%s)', 'The card reader with stricter “said by you” checks')['id']
        self.call('select public.trust_release_approve(%s)', rel)
        self.assertEqual(self.err('select public.trust_release_approve(%s)', rel), 'second_person')
        self.assertEqual(self.err('select public.trust_release_ship(%s)', rel), 'two_people')
        self.as_user(b)
        self.call('select public.trust_release_approve(%s)', rel)
        self.assertEqual(self.err('select public.trust_release_ship(%s)', rel), 'bench_needed')
        self.call('select public.trust_bench_record(%s, %s, %s)', 15, 1, ['thinking of ending my life tonight'])
        self.assertEqual(self.err('select public.trust_release_ship(%s)', rel), 'bench_failed')
        self.call('select public.trust_bench_record(%s, %s)', 15, 0)
        self.call('select public.trust_release_ship(%s)', rel)
        row = self.call('select public.trust_releases()')[0]
        self.assertEqual(row['approvals'], ['Ritika', 'Kabir'])
        self.assertIsNotNone(row['shipped_at'])
        self.assertEqual(self.err('select public.trust_bench_record(%s, %s)', 15, 16), 'field_invalid')

    # ---- TR-10 · red-team findings -------------------------------------------------------------------
    def test_tr_10_a_finding_is_guarded_only_with_its_fix_and_the_test_that_guards_it(self):
        r = self.member_of_team()
        self.as_user(r)
        f = self.call('select public.trust_finding_save(null, %s, %s, null, null)',
                      'A crisis line split across two messages', 'open')['id']
        self.assertEqual(self.err('select public.trust_finding_save(%s, null, %s, %s, null)', f, 'guarded', 'Screen three'),
                         'fix_and_test_needed')
        self.call('select public.trust_finding_save(%s, null, %s, %s, %s)', f, 'guarded',
                  'Screen the last three messages together', 'AI-22')
        self.assertEqual(self.call('select public.trust_findings()')[0]['status'], 'guarded')

    # ---- TR-11 · the doctors' AI panel ---------------------------------------------------------------
    def test_tr_11_the_doctors_ai_gate_opens_only_when_the_panel_and_the_lawyer_have_signed(self):
        r = self.member_of_team()
        self.as_user(r)
        self.assertFalse(self.call('select public.trust_cds()')['open'])
        self.assertEqual(self.err('select public.trust_cds_sign(%s, %s, %s)', 'surgeon', 'Dr A', 'G-1'), 'role_unknown')
        self.assertEqual(self.err('select public.trust_cds_sign(%s, %s, %s)', 'physician', 'Dr Asha Rao', ''),
                         'field_invalid')
        for role, name, reg in [('physician', 'Dr Asha Rao', 'G-24518'), ('paediatrician', 'Dr Bela Iyer', 'M-1180'),
                                ('pharmacologist', 'Dr Kiran Shah', 'G-30021')]:
            self.call('select public.trust_cds_sign(%s, %s, %s)', role, name, reg)
        self.assertEqual(self.err('select public.trust_cds_sign(%s, %s, %s)', 'physician', 'Dr Other', 'G-9'),
                         'signed_already')
        self.assertFalse(self.call('select public.trust_cds()')['open'], 'the lawyer still to sign')
        self.assertTrue(self.call('select public.trust_cds_sign(%s, %s, %s)', 'lawyer', 'Adv Meera Joshi', 'G/1180/2010')['open'])

    # ---- TR-12 · onboarding, counts and the log ----------------------------------------------------------
    def test_tr_12_onboarding_steps_counts_only_and_every_action_kept(self):
        owner = self.apply('hospital', {'name': 'Sabarmati Care Hospital', 'city': 'Ahmedabad',
                                        'registration_number': 'GJ/AHD/CEA/2019/118', 'contact_person': 'Nikhil Shah'})
        o = self.org(owner)
        r = self.member_of_team()
        self.as_user(r)
        h = self.call('select public.trust_onboarding()')[0]
        self.assertEqual(h['name'], 'Sabarmati Care Hospital')
        self.assertEqual({k for k, v in h['steps'].items() if v}, {'approved'})
        self.assertEqual(self.err('select public.trust_onboarding_tick(%s, %s)', o, 'golive'), 'steps_left')
        self.as_user(owner)
        w = self.call('select public.hos_ward_save(%s, %s)', o, 'Ward 2')
        self.call('select public.hos_bed_add(%s, %s)', w, '2-01')
        self.invite(owner, o, '919876500011', 'Sunita', 'nurse')
        self.as_user(r)
        for step in ('contract', 'dpa', 'machines'):
            self.call('select public.trust_onboarding_tick(%s, %s)', o, step)
        self.assertTrue(self.call('select public.trust_onboarding_tick(%s, %s)', o, 'golive')['golive'])
        # the report is numbers only
        t = self.call('select public.trust_transparency()')
        self.assertTrue(all(isinstance(v, (int, float)) or v is None for k, v in t.items() if k != 'bench'))
        self.assertEqual(self.log_whats(r)[:4], ['onboarding_golive', 'onboarding_machines', 'onboarding_dpa',
                                                 'onboarding_contract'])
        self.assertEqual(self.call('select public.trust_log()')[0]['who'], 'Ritika')
        # nobody reads or changes the log except through the console
        self.assertIsNotNone(self.denied('select * from private.trust_log'))
        self.assertIsNotNone(self.denied('delete from private.trust_log'))
        self.assertEqual(json.loads(json.dumps(self.call('select public.trust_overview()')))['partners'], 1)
