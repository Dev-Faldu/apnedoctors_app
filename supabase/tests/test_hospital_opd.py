"""OPD tokens and queues at a hospital on the server (deep 15 OS3 reception, OS4 the queue balancer; HOP-01 … HOP-12):
who sits in OPD, a token at the desk with its slip code, the queue's steps by the doctor's own hand, the patient
following their place on their own phone with their yes, and a move to a shorter queue of the same department only with
the patient's yes and the receiving doctor's.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
from test_hospital_os import HospitalOs


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(HospitalOpd):
        if name.startswith('test_hop_'):
            suite.addTest(HospitalOpd(name))
    return suite


class HospitalOpd(HospitalOs):
    def opd(self):
        """A hospital with two general medicine doctors and an orthopaedic one in OPD, and its desk."""
        owner, o = self.hospital()
        t = {r: self.member(owner, o, role, n) for r, role, n in [
            ('mehta', 'doctor', 'Dr Anjali Mehta'), ('shah', 'doctor', 'Dr Karan Shah'),
            ('desai', 'doctor', 'Dr Vikram Desai'), ('reception', 'reception', 'Pooja'), ('nurse', 'nurse', 'Sunita'),
            ('lab', 'lab', 'Ravi'), ('er', 'er', 'Imran')]}
        self.as_user(owner)
        gm = self.call('select public.hos_dept_save(%s, %s)', o, 'General medicine')
        ortho = self.call('select public.hos_dept_save(%s, %s)', o, 'Orthopaedics')
        d = {
            'mehta': self.call('select public.hos_opd_doctor_save(%s, %s, %s, %s, %s)', o, t['mehta'], gm, 10, 'Room 4'),
            'shah': self.call('select public.hos_opd_doctor_save(%s, %s, %s, %s, %s)', o, t['shah'], gm, 10, 'Room 5'),
            'desai': self.call('select public.hos_opd_doctor_save(%s, %s, %s, %s, %s)', o, t['desai'], ortho, 12, None),
        }
        return owner, o, t, d

    def token(self, u, o, d, name='Ravi Kumar', age=42, words='Fever since Monday'):
        self.as_user(u)
        return self.call('select public.hos_opd_token(%s, %s, %s, %s, %s)', o, d, name, age, words)

    def step(self, u, o, tok, to):
        self.as_user(u)
        return self.call('select public.hos_opd_step(%s, %s, %s)', o, tok, to)

    def work(self, u, o):
        self.as_user(u)
        return self.call('select public.hos_opd_work(%s)', o)

    def ask(self, u, o, tok, to):
        self.as_user(u)
        return self.call('select public.hos_opd_move_ask(%s, %s, %s)', o, tok, to)

    def mine(self, p):
        self.as_user(p)
        return self.call('select public.my_opd_tokens()')

    def queue_of(self, o, n, d, who='reception', t=None):
        return [self.token(t[who], o, d, name=f'Patient {i}') for i in range(n)]

    # ---- HOP-01 · who sits in OPD --------------------------------------------------------------------------------
    def test_hop_01_the_admin_names_a_doctor_in_the_team_their_department_minutes_and_room(self):
        owner, o, t, d = self.opd()
        self.as_user(owner)
        self.assertEqual(self.err('select public.hos_opd_doctor_save(%s, %s, null, 10, null)', o, t['nurse']),
                         'not_a_doctor')
        self.assertEqual(self.err('select public.hos_opd_doctor_save(%s, %s, null, 90, null)', o, t['mehta']),
                         'field_invalid')
        again = self.call('select public.hos_opd_doctor_save(%s, %s, null, 15, %s)', o, t['mehta'], 'Room 9')
        self.assertEqual(again, d['mehta'], 'saving again changes the same doctor')
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_opd_doctor_save(%s, %s, null, 10, null)', o, t['shah']),
                         'not_your_part')
        stranger = self.patient()
        self.as_user(stranger)
        self.assertEqual(self.err('select public.hos_opd_work(%s)', o), 'not_in_org')
        w = self.work(t['reception'], o)
        self.assertEqual([x['name'] for x in w['departments']], ['General medicine', 'Orthopaedics'])
        self.assertEqual([(x['name'], x['minutes'], x['room'], x['department_name']) for x in w['doctors']], [
            ('Dr Anjali Mehta', 15, 'Room 9', None), ('Dr Karan Shah', 10, 'Room 5', 'General medicine'),
            ('Dr Vikram Desai', 12, None, 'Orthopaedics')])

    # ---- HOP-02 · a token at the desk ----------------------------------------------------------------------------
    def test_hop_02_the_desk_gives_the_next_number_and_a_slip_code_never_for_a_paused_doctor(self):
        owner, o, t, d = self.opd()
        a = self.token(t['reception'], o, d['mehta'])
        b = self.token(t['er'], o, d['mehta'], name='Pooja Patel', age=None, words=None)
        c = self.token(t['reception'], o, d['shah'], name='Hasmukh Modi')
        self.assertEqual((a['token'], b['token'], c['token']), (1, 2, 1))
        self.assertRegex(a['code'], r'^[A-HJ-NP-Z2-9]{6}$')
        self.assertEqual((a['doctor'], a['room'], b['ahead'], b['minutes']), ('Dr Anjali Mehta', 'Room 4', 1, 10))
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_opd_token(%s, %s, %s, 40, null)', o, d['mehta'], 'R'),
                         'field_invalid')
        self.as_user(t['lab'])
        self.assertEqual(self.err('select public.hos_opd_token(%s, %s, %s, 40, null)', o, d['mehta'], 'Ravi'),
                         'not_your_part')
        self.as_user(t['mehta'])
        self.assertFalse(self.call('select public.hos_opd_pause(%s, %s, true)', o, d['mehta']) is None)
        self.assertEqual(self.err('select public.hos_opd_pause(%s, %s, true)', o, d['shah']), 'not_your_part')
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_opd_token(%s, %s, %s, 40, null)', o, d['mehta'], 'Ravi Kumar'),
                         'opd_paused')
        self.call('select public.hos_opd_pause(%s, %s, false)', o, d['mehta'])
        self.assertEqual(self.token(t['reception'], o, d['mehta'])['token'], 3)

    # ---- HOP-03 · the queue's steps ------------------------------------------------------------------------------
    def test_hop_03_the_doctor_moves_their_own_queue_in_order_the_desk_calls_and_marks_who_didnt_come(self):
        owner, o, t, d = self.opd()
        a = self.token(t['reception'], o, d['mehta'])
        b = self.token(t['reception'], o, d['mehta'], name='Pooja Patel')
        self.as_user(t['mehta'])
        self.assertEqual(self.err('select public.hos_opd_step(%s, %s, %s)', o, a['id'], 'seen'), 'step_invalid')
        self.assertEqual(self.step(t['reception'], o, a['id'], 'called'), 'called')
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_opd_step(%s, %s, %s)', o, a['id'], 'in_room'), 'not_your_part')
        self.step(t['mehta'], o, a['id'], 'in_room')
        w = self.work(t['nurse'], o)
        self.assertEqual(w['doctors'][0]['now_seeing'], 1)
        self.step(t['mehta'], o, a['id'], 'seen')
        self.step(t['reception'], o, b['id'], 'missed')
        self.assertEqual(self.step(t['reception'], o, b['id'], 'waiting'), 'waiting', 'they turned up after all')
        self.step(t['reception'], o, b['id'], 'cancelled')
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_opd_step(%s, %s, %s)', o, b['id'], 'waiting'), 'step_invalid')
        w = self.work(t['reception'], o)
        self.assertEqual([(x['token'], x['status']) for x in w['tokens']], [(1, 'seen'), (2, 'cancelled')])
        self.assertEqual((w['doctors'][0]['seen'], w['doctors'][0]['waiting']), (1, 0))

    # ---- HOP-04 · only their own queue ---------------------------------------------------------------------------
    def test_hop_04_a_doctor_never_moves_another_doctors_queue_and_a_nurse_moves_none(self):
        owner, o, t, d = self.opd()
        a = self.token(t['reception'], o, d['mehta'])
        self.as_user(t['shah'])
        self.assertEqual(self.err('select public.hos_opd_step(%s, %s, %s)', o, a['id'], 'called'), 'not_your_queue')
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_opd_step(%s, %s, %s)', o, a['id'], 'called'), 'not_your_part')
        self.assertEqual(self.step(owner, o, a['id'], 'in_room'), 'in_room', 'the admin may do every step')

    # ---- HOP-05 · OPD today, by part -----------------------------------------------------------------------------
    def test_hop_05_why_in_their_words_only_for_the_desk_the_er_the_admin_and_that_doctor_none_for_the_lab(self):
        owner, o, t, d = self.opd()
        a = self.token(t['reception'], o, d['mehta'])
        words = lambda u: [x['words'] for x in self.work(u, o)['tokens']]
        self.assertEqual(words(t['reception']), ['Fever since Monday'])
        self.assertEqual(words(t['er']), ['Fever since Monday'])
        self.assertEqual(words(owner), ['Fever since Monday'])
        self.assertEqual(words(t['mehta']), ['Fever since Monday'])
        self.assertEqual(words(t['shah']), [None])
        self.assertEqual(words(t['nurse']), [None])
        self.assertIsNone(self.work(t['lab'], o))
        self.assertEqual([x['code'] for x in self.work(t['reception'], o)['tokens']], [a['code']])
        self.assertEqual([x['code'] for x in self.work(t['mehta'], o)['tokens']], [None], 'the slip code is the desk’s')
        self.assertIsNone(self.work(t['mehta'], o)['suggestions'])

    # ---- HOP-06 · the desk asks to move someone ------------------------------------------------------------------
    def test_hop_06_a_move_only_to_a_shorter_queue_of_the_same_department_one_ask_at_a_time(self):
        owner, o, t, d = self.opd()
        q = self.queue_of(o, 5, d['mehta'], t=t)
        last = q[-1]
        w = self.work(t['reception'], o)
        self.assertEqual([(s['token'], s['from'], s['to'], s['minutes_now'], s['minutes_then'])
                          for s in w['suggestions']], [(5, 'Dr Anjali Mehta', 'Dr Karan Shah', 40, 0)])
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_opd_move_ask(%s, %s, %s)', o, last['id'], d['desai']),
                         'not_same_department')
        self.assertEqual(self.err('select public.hos_opd_move_ask(%s, %s, %s)', o, last['id'], d['mehta']),
                         'same_doctor')
        self.assertEqual(self.err('select public.hos_opd_move_ask(%s, %s, %s)', o, q[0]['id'], d['shah']),
                         'not_sooner', 'the first in line waits no longer than an empty queue')
        m = self.ask(t['reception'], o, last['id'], d['shah'])
        self.assertEqual((m['minutes_now'], m['minutes_then'], m['on_phone']), (40, 0, False))
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_opd_move_ask(%s, %s, %s)', o, last['id'], d['shah']),
                         'already_asked')
        self.as_user(t['nurse'])
        self.assertEqual(self.err('select public.hos_opd_move_ask(%s, %s, %s)', o, q[3]['id'], d['shah']),
                         'not_your_part')
        self.assertEqual([s['token'] for s in self.work(t['reception'], o)['suggestions']], [4],
                         'the one already asked is never suggested again')

    # ---- HOP-07 · both yeses ------------------------------------------------------------------------------------
    def test_hop_07_the_patients_yes_then_the_receiving_doctors_moves_the_token_with_its_code_and_follower(self):
        owner, o, t, d = self.opd()
        q = self.queue_of(o, 4, d['mehta'], t=t)
        self.token(t['reception'], o, d['shah'], name='Hasmukh Modi')
        p = self.patient()
        self.as_user(p)
        self.call('select public.opd_join(%s)', q[-1]['code'])
        m = self.ask(t['reception'], o, q[-1]['id'], d['shah'])
        self.assertEqual((m['minutes_now'], m['minutes_then'], m['on_phone']), (30, 10, True))
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_opd_move_desk(%s, %s, true)', o, m['id']), 'ask_on_phone')
        self.as_user(t['shah'])
        self.assertEqual(self.err('select public.hos_opd_move_decide(%s, %s, true)', o, m['id']), 'patient_not_yet')
        ask = self.mine(p)[0]['move']
        self.assertEqual((ask['to'], ask['room'], ask['minutes_now'], ask['minutes_then'], ask['state']),
                         ('Dr Karan Shah', 'Room 5', 30, 10, 'asked'))
        self.as_user(p)
        self.assertEqual(self.call('select public.opd_move_answer(%s, true)', m['id']), 'patient_yes')
        self.assertEqual(self.err('select public.opd_move_answer(%s, false)', m['id']), 'already_answered')
        self.as_user(t['mehta'])
        self.assertEqual(self.err('select public.hos_opd_move_decide(%s, %s, true)', o, m['id']), 'not_your_queue')
        self.as_user(t['shah'])
        moved = self.call('select public.hos_opd_move_decide(%s, %s, true)', o, m['id'])
        self.assertEqual((moved['state'], moved['token']), ('accepted', 2))
        mine = self.mine(p)
        self.assertEqual([(x['doctor'], x['token'], x['moved_from'], x['ahead']) for x in mine],
                         [('Dr Karan Shah', 2, 4, 1)])
        self.as_user(p)
        self.assertEqual(self.call('select public.opd_preview(%s)', q[-1]['code'])['doctor'], 'Dr Karan Shah',
                         'the slip code goes with the token')
        w = self.work(t['reception'], o)
        self.assertEqual(sorted((x['doctor'] == str(d['mehta']), x['token'], x['status']) for x in w['tokens']
                                if x['name'] == 'Patient 3'), [(False, 2, 'waiting'), (True, 4, 'moved')])

    def test_hop_07_someone_without_the_app_says_yes_at_the_desk(self):
        owner, o, t, d = self.opd()
        q = self.queue_of(o, 4, d['mehta'], t=t)
        m = self.ask(t['reception'], o, q[-1]['id'], d['shah'])
        self.as_user(t['reception'])
        self.assertEqual(self.call('select public.hos_opd_move_desk(%s, %s, true)', o, m['id']), 'patient_yes')
        self.as_user(t['shah'])
        self.assertEqual(self.call('select public.hos_opd_move_decide(%s, %s, true)', o, m['id'])['token'], 1)
        mv = [x for x in self.work(t['reception'], o)['moves'] if x['id'] == m['id']][0]
        self.assertEqual((mv['state'], mv['patient_by']), ('accepted', 'desk'))

    # ---- HOP-08 · a no keeps the place ---------------------------------------------------------------------------
    def test_hop_08_a_patients_no_keeps_their_place_and_is_never_asked_again_a_doctors_no_too(self):
        owner, o, t, d = self.opd()
        q = self.queue_of(o, 4, d['mehta'], t=t)
        m = self.ask(t['reception'], o, q[-1]['id'], d['shah'])
        self.as_user(t['reception'])
        self.call('select public.hos_opd_move_desk(%s, %s, false)', o, m['id'])
        self.assertEqual(self.err('select public.hos_opd_move_ask(%s, %s, %s)', o, q[-1]['id'], d['shah']), 'said_no')
        m2 = self.ask(t['reception'], o, q[-2]['id'], d['shah'])
        self.as_user(t['shah'])
        self.assertEqual(self.call('select public.hos_opd_move_decide(%s, %s, false)', o, m2['id'])['state'],
                         'declined')
        w = self.work(t['reception'], o)
        self.assertEqual([(x['token'], x['status']) for x in w['tokens'] if x['doctor'] == str(d['mehta'])],
                         [(1, 'waiting'), (2, 'waiting'), (3, 'waiting'), (4, 'waiting')])
        m3 = self.ask(t['reception'], o, q[-2]['id'], d['shah'])
        self.as_user(t['reception'])
        self.assertTrue(self.call('select public.hos_opd_move_withdraw(%s, %s)', o, m3['id']))
        self.assertEqual(self.err('select public.hos_opd_move_withdraw(%s, %s)', o, m3['id']), 'already_answered')

    # ---- HOP-09 · a step ends an open ask ------------------------------------------------------------------------
    def test_hop_09_a_token_that_leaves_the_queue_ends_its_open_ask(self):
        owner, o, t, d = self.opd()
        q = self.queue_of(o, 4, d['mehta'], t=t)
        m = self.ask(t['reception'], o, q[-1]['id'], d['shah'])
        self.step(t['reception'], o, q[-1]['id'], 'missed')
        mv = [x for x in self.work(t['reception'], o)['moves'] if x['id'] == m['id']][0]
        self.assertEqual(mv['state'], 'withdrawn')
        self.as_user(t['shah'])
        self.assertEqual(self.err('select public.hos_opd_move_decide(%s, %s, true)', o, m['id']), 'already_answered')

    # ---- HOP-10 · the patient follows their place ----------------------------------------------------------------
    def test_hop_10_the_patient_types_the_slip_code_any_way_sees_who_and_follows_their_place_live(self):
        owner, o, t, d = self.opd()
        a = self.token(t['reception'], o, d['mehta'], name='Asha Verma')
        b = self.token(t['reception'], o, d['mehta'])
        fresh = self.adult()
        self.as_user(fresh)
        self.assertEqual(self.err('select public.opd_preview(%s)', b['code']), 'consent_needed')
        p = self.patient()
        self.as_user(p)
        typed = b['code'][:3].lower() + ' - ' + b['code'][3:].lower()
        pv = self.call('select public.opd_preview(%s)', typed)
        self.assertEqual(pv, {'hospital': pv['hospital'], 'city': pv['city'], 'doctor': 'Dr Anjali Mehta',
                              'room': 'Room 4', 'token': 2, 'status': 'waiting', 'yours': False})
        self.assertNotIn('name', pv, 'never the name before the yes')
        self.assertEqual(self.err('select public.opd_preview(%s)', 'ZZZZZZ'), 'code_wrong')
        tid = self.call('select public.opd_join(%s)', typed)
        self.assertEqual(self.call('select public.opd_join(%s)', b['code']), tid, 'a second tap changes nothing')
        self.step(t['mehta'], o, a['id'], 'in_room')
        mine = self.mine(p)
        self.assertEqual([(x['token'], x['name'], x['now_seeing'], x['ahead'], x['wait_minutes'],
                           [(y['token'], y['state']) for y in x['beads']]) for x in mine],
                         [(2, 'Ravi Kumar', 1, 1, 10, [(1, 'now'), (2, 'you')])])
        other = self.patient()
        self.as_user(other)
        self.assertEqual(self.err('select public.opd_preview(%s)', b['code']), 'code_used')
        self.assertEqual(self.err('select public.opd_join(%s)', b['code']), 'code_used')
        self.as_user(p)
        self.assertTrue(self.call('select public.opd_leave(%s)', tid))
        self.assertEqual(self.mine(p), [])
        self.as_user(other)
        self.assertEqual(self.call('select public.opd_join(%s)', b['code']), tid, 'the code works again for them')
        self.step(t['mehta'], o, a['id'], 'seen')
        self.step(t['mehta'], o, b['id'], 'in_room')
        self.step(t['mehta'], o, b['id'], 'seen')
        self.assertEqual([x['status'] for x in self.mine(other)], ['seen'])
        self.as_user(p)
        self.assertEqual(self.err('select public.opd_preview(%s)', b['code']), 'code_wrong', 'a seen token closes')

    def test_hop_10_yesterdays_slip_opens_nothing(self):
        owner, o, t, d = self.opd()
        b = self.token(t['reception'], o, d['mehta'])
        self.as_owner()
        self.q("update public.hos_opd_tokens set day = day - 1 where id = %s", b['id'])
        p = self.patient()
        self.as_user(p)
        self.assertEqual(self.err('select public.opd_preview(%s)', b['code']), 'code_wrong')
        self.as_user(t['mehta'])
        self.assertEqual(self.err('select public.hos_opd_step(%s, %s, %s)', o, b['id'], 'called'), 'token_closed')

    # ---- HOP-11 · nothing open to the public ---------------------------------------------------------------------
    def test_hop_11_the_public_runs_nothing_and_nobody_reads_the_tables(self):
        owner, o, t, d = self.opd()
        b = self.token(t['reception'], o, d['mehta'])
        self.as_anon()
        for sql, args in [('select public.opd_preview(%s)', (b['code'],)), ('select public.my_opd_tokens()', ()),
                          ('select public.hos_opd_work(%s)', (o,))]:
            self.assertIsNotNone(self.error(sql, *args))
        p = self.patient()
        self.as_user(p)
        for table in ('hos_opd_doctors', 'hos_opd_tokens', 'hos_opd_moves'):
            self.assertIsNotNone(self.error(f'select * from public.{table}'))

    # ---- HOP-12 · what goes with an account ----------------------------------------------------------------------
    def test_hop_12_a_deleted_account_stops_following_and_a_doctor_with_people_waiting_stays_on_the_list(self):
        owner, o, t, d = self.opd()
        b = self.token(t['reception'], o, d['mehta'])
        p = self.patient()
        self.as_user(p)
        self.call('select public.opd_join(%s)', b['code'])
        self.as_owner()
        self.q('delete from auth.users where id = %s', p)
        self.assertEqual(self.work(t['reception'], o)['tokens'][0]['on_phone'], False)
        self.as_user(owner)
        self.assertEqual(self.err('select public.hos_opd_doctor_remove(%s, %s)', o, d['mehta']), 'tokens_waiting')
        self.assertTrue(self.call('select public.hos_opd_doctor_remove(%s, %s)', o, d['desai']))
        self.as_user(t['reception'])
        self.assertEqual(self.err('select public.hos_opd_doctor_remove(%s, %s)', o, d['shah']), 'not_your_part')
