"""The network (docs/product/plan/deep/20-network-machines-ai.md, sections 1 and 2; NET-01–NET-15): everyone verified,
one thread per pair, groups, the patient-identity screen, and referrals that wait for the patient's yes.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest

from test_book import IYER, BookHelpers, at, soon
from test_consult import Consult


class Network(BookHelpers):
    # the consult helpers, without running its tests again
    card = Consult.card
    in_room = Consult.in_room

    # ---- helpers -------------------------------------------------------------------------------
    tokens_used = 0

    def next_token(self):
        Network.tokens_used += 1
        return 2 + Network.tokens_used
    def two_doctors(self):
        asha_u, asha = self.doctor('Asha Rao')
        bela_u, bela = self.doctor('Bela Iyer', practice=IYER)
        return asha_u, asha, bela_u, bela

    def pharmacist(self, name='Shree Medicals'):
        u = self.adult()
        self.as_owner()
        self.q("insert into public.pro_applications (user_id, kind, details, status) values (%s, 'pharmacy', %s, "
               "'approved')", u, json.dumps({'store_name': name, 'city': 'Ahmedabad'}))
        self.q("insert into public.user_roles (user_id, role) values (%s, 'pharmacy')", u)
        return u

    def pair(self, me, other):
        self.as_user(me)
        return self.call('select public.net_open_pair(%s)', other)

    def send(self, me, thread, body):
        self.as_user(me)
        return self.call('select public.net_send(%s, %s)', thread, body)

    def send_error(self, me, thread, body):
        self.as_user(me)
        return self.error('select public.net_send(%s, %s)', thread, body)

    def read(self, me, thread):
        self.as_user(me)
        return self.call('select public.net_read(%s)', thread)

    def seen_visit(self, doc_u, d, patient):
        """A visit that has happened: in the room, then seen."""
        v = self.in_room(doc_u, d, patient, token=self.next_token())
        self.as_user(doc_u)
        self.call("select public.advance_visit(%s, 'done')", v)
        return v

    def refer(self, doc_u, v, to, why='Ear pain for two weeks; please see her.', share=(), urgent=False):
        self.as_user(doc_u)
        return self.call('select public.refer(%s, %s, %s, %s, %s)', v, to, why, list(share), urgent)

    def refer_error(self, doc_u, v, to, why='Please see her.', share=()):
        self.as_user(doc_u)
        return self.error('select public.refer(%s, %s, %s, %s, false)', v, to, why, list(share))

    def answer(self, patient, r, yes):
        self.as_user(patient)
        return self.call('select public.referral_answer(%s, %s)', r, yes)

    def incoming(self, doc_u):
        self.as_user(doc_u)
        return self.call('select public.pro_referrals()')['in']

    def referral(self, r):
        self.as_owner()
        return self.q('select status, patient_answered_at is not null, booked_visit_id from public.referrals '
                      'where id = %s', r)[0]

    # ---- NET1 · everyone verified, one search --------------------------------------------------
    def test_net_01_only_verified_people_are_in_it(self):
        asha_u, _, bela_u, _ = self.two_doctors()
        patient = self.patient()
        # a patient is never in the network: can't search, can't open a thread, can't be reached
        for sql, args in (('select public.net_people()', ()), ('select public.net_threads_mine()', ()),
                          ('select public.net_open_pair(%s)', (asha_u,))):
            self.as_user(patient)
            self.assertEqual(self.error(sql, *args)[0], 'not_in_network', sql)
        self.as_user(asha_u)
        self.assertEqual(self.error('select public.net_open_pair(%s)', patient)[0], 'not_in_network')
        # an applicant not yet approved isn't either
        self.as_owner()
        unverified = self.new_user()
        self.basics(unverified, *self.years_ago(35))
        self.as_owner()
        self.q("insert into public.doctors (user_id, full_name, council, registration_number) values "
               "(%s, 'Kiran Shah', 'Gujarat Medical Council', 'G-99999')", unverified)
        self.as_user(asha_u)
        names = [p['name'] for p in self.call('select public.net_people()')]
        self.assertEqual(names, ['Bela Iyer'])
        self.as_user(asha_u)
        self.assertEqual(self.error('select public.net_open_pair(%s)', unverified)[0], 'not_in_network')
        # nobody reads the tables directly
        for t in ('net_threads', 'net_members', 'net_messages', 'referrals'):
            self.as_user(asha_u)
            self.assertIsNotNone(self.denied(f'select * from public.{t}'), t)
            self.as_anon()
            self.assertIsNotNone(self.denied(f'select * from public.{t}'), t)
        self.as_anon()
        self.assertIsNotNone(self.denied('select public.net_people()'))

    def test_net1_search_by_name_specialty_city_and_kind(self):
        asha_u, _, bela_u, _ = self.two_doctors()
        ph = self.pharmacist()
        self.as_user(asha_u)
        people = self.call('select public.net_people()')
        self.assertEqual([(p['name'], p['kind']) for p in people],
                         [('Bela Iyer', 'doctor'), ('Shree Medicals', 'pharmacy')])
        bela = people[0]
        self.assertEqual((bela['council'], bela['place'], bela['city'], bela['referrals']),
                         ('Gujarat Medical Council', 'Iyer Clinic', 'Ahmedabad', True))
        self.as_user(asha_u)
        self.assertEqual([p['name'] for p in self.call("select public.net_people('iyer')")], ['Bela Iyer'])
        self.as_user(asha_u)
        self.assertEqual([p['name'] for p in self.call("select public.net_people('general phys')")], ['Bela Iyer'])
        self.as_user(asha_u)
        self.assertEqual([p['name'] for p in self.call("select public.net_people(null, 'pharmacy')")],
                         ['Shree Medicals'])
        self.as_user(asha_u)
        self.assertEqual(self.call("select public.net_people(null, null, 'Surat')"), [])
        # the pharmacist is in it too, and sees the doctors
        self.as_user(ph)
        self.assertEqual([p['name'] for p in self.call('select public.net_people()')], ['Asha Rao', 'Bela Iyer'])

    def test_net_16_a_doctor_found_in_the_network_can_be_referred_to_by_their_card(self):
        """NET5 from NET1: the card carries the doctor's own id, which refer() takes; partners have none."""
        asha_u, asha, bela_u, bela = self.two_doctors()
        self.pharmacist()
        self.as_user(asha_u)
        people = self.call('select public.net_people()')
        card = next(p for p in people if p['name'] == 'Bela Iyer')
        self.assertEqual(card['doctor_id'], str(bela))
        self.assertNotEqual(card['id'], card['doctor_id'])
        self.assertIsNone(next(p for p in people if p['kind'] == 'pharmacy')['doctor_id'])
        v = self.seen_visit(asha_u, asha, self.patient())
        r = self.refer(asha_u, v, card['doctor_id'])
        self.assertEqual((r['status'], r['to']['id']), ('waiting_patient', str(bela)))
        # the account id is not a doctor: refused, never sent somewhere else
        v2 = self.seen_visit(asha_u, asha, self.patient())
        self.assertEqual(self.refer_error(asha_u, v2, card['id'])[0], 'doctor_unavailable')

    def test_net_02_a_suspended_account_leaves_the_network_that_day(self):
        asha_u, _, bela_u, _ = self.two_doctors()
        t = self.pair(asha_u, bela_u)
        self.send(asha_u, t['id'], 'Are you taking referrals this week?')
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", bela_u)
        self.as_user(asha_u)
        self.assertEqual(self.call('select public.net_people()'), [])
        # NET-04: the thread stays, read-only
        got = self.read(asha_u, t['id'])
        self.assertTrue(got['read_only'])
        self.assertEqual([m['body'] for m in got['messages']], ['Are you taking referrals this week?'])
        self.assertEqual(self.send_error(asha_u, t['id'], 'Hello?')[0], 'read_only')
        # and they can't use it themselves
        self.as_user(bela_u)
        self.assertEqual(self.error('select public.net_threads_mine()')[0], 'not_in_network')

    # ---- NET2 · messages -----------------------------------------------------------------------
    def test_net2_one_thread_per_pair_sent_delivered_read(self):
        asha_u, _, bela_u, _ = self.two_doctors()
        t = self.pair(asha_u, bela_u)
        self.assertEqual(self.pair(bela_u, asha_u)['id'], t['id'])   # the same thread from either side
        self.assertEqual((t['kind'], t['title'], t['read_only']), ('pair', 'Bela Iyer', False))
        self.send(asha_u, t['id'], 'Are you taking ENT referrals this week?')
        self.as_user(bela_u)
        mine = self.call('select public.net_threads_mine()')
        self.assertEqual((mine[0]['title'], mine[0]['unread'], mine[0]['last']['mine']), ('Asha Rao', 1, False))
        got = self.read(bela_u, t['id'])
        self.assertEqual([(m['from'], m['body'], m['mine']) for m in got['messages']],
                         [('Asha Rao', 'Are you taking ENT referrals this week?', False)])
        self.as_user(bela_u)
        self.assertEqual(self.call('select public.net_threads_mine()')[0]['unread'], 0)
        # read marks: Asha sees when Bela read
        self.assertIsNotNone(self.read(asha_u, t['id'])['read_by_them_at'])
        # someone outside the pair can't read or send
        cara_u, _ = self.doctor('Cara Das', practice=IYER)
        self.as_user(cara_u)
        self.assertEqual(self.error('select public.net_read(%s)', t['id'])[0], 'thread_not_open')
        self.assertEqual(self.send_error(cara_u, t['id'], 'hi')[0], 'thread_not_open')
        # empty or too long
        self.assertEqual(self.send_error(asha_u, t['id'], '   ')[0], 'message_invalid')
        self.assertEqual(self.send_error(asha_u, t['id'], 'x' * 2001)[0], 'message_invalid')

    def test_net2_hidden_by_its_sender_only_and_kept(self):
        asha_u, _, bela_u, _ = self.two_doctors()
        t = self.pair(asha_u, bela_u)
        m = self.send(asha_u, t['id'], 'Wrong thread, sorry')
        self.as_user(bela_u)
        self.assertEqual(self.error('select public.net_hide(%s)', m['id'])[0], 'message_not_yours')
        self.as_user(asha_u)
        self.call('select public.net_hide(%s)', m['id'])
        got = self.read(bela_u, t['id'])['messages'][0]
        self.assertEqual((got['body'], got['hidden']), (None, True))
        self.as_owner()   # still in the record
        self.assertEqual(self.q('select body from public.net_messages where id = %s', m['id'])[0][0],
                         'Wrong thread, sorry')

    def test_net_03_a_patients_identity_is_stopped_outside_a_referral(self):
        asha_u, asha, bela_u, _ = self.two_doctors()
        self.today_visit(self.patient(), asha, 3)      # Asha's patient: Kamla Sharma
        t = self.pair(asha_u, bela_u)
        old = datetime.date.today().year - 30
        for body, what in (('Call her on 98765 43210', 'phone'), ('+91-98765-43210 is her number', 'phone'),
                           ('Aadhaar 2345 6789 0123', 'aadhaar'), ('ABHA 91-2345-6789-0123', 'abha'),
                           ('kamla.s@example.com', 'email'), (f'DOB 04/07/{old}', 'birth_date'),
                           ('Can you see Kamla Sharma tomorrow?', 'name'), ('kamla sharma, 52, ear pain', 'name')):
            self.assertEqual(self.send_error(asha_u, t['id'], body), ('looks_like_patient', what), body)
        # a case without who it is goes through; so does a visit date this year
        self.send(asha_u, t['id'], 'A woman in her 50s with ear pain for 2 weeks, token 3 today. Free on '
                                   f'12/01/{datetime.date.today().year}?')
        self.send(asha_u, t['id'], 'Kamla is a lovely name for a clinic cat')   # a first name alone isn't caught
        self.as_owner()
        self.assertEqual(self.q('select count(*) from public.net_messages where thread_id = %s', t['id'])[0][0], 2)

    # ---- NET3 · groups -------------------------------------------------------------------------
    def test_net3_groups_for_some_kinds_made_and_run_by_their_makers(self):
        asha_u, _, bela_u, _ = self.two_doctors()
        cara_u, _ = self.doctor('Cara Das', practice=IYER)
        ph = self.pharmacist()
        self.as_user(asha_u)
        g = self.call("select public.net_group_make('ENT in Ahmedabad', 'city', '{doctor}')")
        self.assertEqual((g['kind'], g['title'], g['maker'], g['members']), ('group', 'ENT in Ahmedabad', True, 1))
        # NET-05: a pharmacist can't be in a doctors-only group
        self.as_user(asha_u)
        self.assertEqual(self.error('select public.net_group_add(%s, %s)', g['id'], ph)[0], 'not_for_this_group')
        self.as_user(asha_u)
        self.call('select public.net_group_add(%s, %s)', g['id'], bela_u)
        # only makers add
        self.as_user(bela_u)
        self.assertEqual(self.error('select public.net_group_add(%s, %s)', g['id'], cara_u)[0], 'not_a_maker')
        self.send(asha_u, g['id'], 'Welcome, Bela.')
        self.send(bela_u, g['id'], 'Thanks!')
        # NET-06: removed from every future message, not the past
        self.as_user(asha_u)
        self.assertTrue(self.call('select public.net_group_remove(%s, %s)', g['id'], bela_u)['removed'])
        self.send(asha_u, g['id'], 'After Bela left.')
        got = self.read(bela_u, g['id'])
        self.assertTrue(got['read_only'])
        self.assertEqual([m['body'] for m in got['messages']], ['Welcome, Bela.', 'Thanks!'])
        self.assertEqual(self.send_error(bela_u, g['id'], 'Hello?')[0], 'read_only')
        # who's in it, for anyone in it; nobody outside
        self.as_user(asha_u)
        self.assertEqual([(x['name'], x['maker']) for x in self.call('select public.net_group_members(%s)', g['id'])],
                         [('Asha Rao', True)])
        self.as_user(cara_u)
        self.assertEqual(self.error('select public.net_group_members(%s)', g['id'])[0], 'thread_not_open')
        # added back, they see what's sent from then on
        self.as_user(asha_u)
        self.call('select public.net_group_add(%s, %s)', g['id'], bela_u)
        self.send(bela_u, g['id'], 'Back.')
        self.assertEqual(self.read(bela_u, g['id'])['messages'][-1]['body'], 'Back.')
        self.as_user(bela_u)
        self.assertEqual([(x['name'], x['maker'], x['me']) for x in self.call('select public.net_group_members(%s)',
                                                                             g['id'])],
                         [('Asha Rao', True, False), ('Bela Iyer', False, True)])
        # the maker must be one of the kinds; nonsense groups are refused
        self.as_user(ph)
        self.assertEqual(self.error("select public.net_group_make('Docs', 'open', '{doctor}')")[0],
                         'not_for_this_group')
        self.as_user(ph)
        self.assertEqual(self.error("select public.net_group_make('x', 'open', '{pharmacy}')")[0], 'group_invalid')
        self.as_user(ph)
        self.assertEqual(self.error("select public.net_group_make('Chemists', 'open', '{patient}')")[0],
                         'group_invalid')
        self.as_user(ph)
        mixed = self.call("select public.net_group_make('Dermatology orders', 'specialty', '{doctor,pharmacy}')")
        self.as_user(ph)
        self.call('select public.net_group_add(%s, %s)', mixed['id'], asha_u)
        # leaving
        self.as_user(asha_u)
        self.call('select public.net_group_leave(%s)', mixed['id'])
        self.assertEqual(self.send_error(asha_u, mixed['id'], 'hi')[0], 'read_only')

    # ---- NET5 / NET6 / REFYES / REF · referrals -------------------------------------------------
    def test_net_08_a_referral_reaches_nobody_before_the_patients_yes(self):
        asha_u, asha, bela_u, bela = self.two_doctors()
        me = self.patient()
        self.card(me)
        v = self.seen_visit(asha_u, asha, me)
        r = self.refer(asha_u, v, bela, share=('reason', 'card'))
        self.assertEqual(r['status'], 'waiting_patient')
        self.assertEqual(self.incoming(bela_u), [])
        # the patient sees who, why, exactly what goes and to whom (NET-15), but never the case
        self.as_user(me)
        mine = self.call('select public.my_referrals()')[0]
        self.assertEqual((mine['from']['full_name'], mine['to']['full_name'], mine['to']['place'], mine['why'],
                          mine['share'], mine['case']),
                         ('Asha Rao', 'Bela Iyer', 'Iyer Clinic', 'Ear pain for two weeks; please see her.',
                          ['card', 'reason'], None))
        self.answer(me, r['id'], True)
        got = self.incoming(bela_u)[0]
        self.assertEqual(got['status'], 'waiting_doctor')
        # only what was shown: the card, the reason (none was typed); not the plan
        self.assertEqual(got['case']['card'], {'allergies': ['penicillin'], 'conditions': ['asthma']})
        self.assertIsNone(got['case']['plan'])

    def test_net5_only_your_own_patient_once_seen_to_an_active_doctor(self):
        asha_u, asha, bela_u, bela = self.two_doctors()
        me = self.patient()
        waiting = self.today_visit(me, asha, 3)
        self.assertEqual(self.refer_error(asha_u, waiting, bela)[0], 'not_your_patient')
        v = self.seen_visit(asha_u, asha, self.patient())
        self.assertEqual(self.refer_error(bela_u, v, asha)[0], 'not_your_patient')
        self.assertEqual(self.refer_error(asha_u, v, asha)[0], 'self_referral')
        self.assertEqual(self.refer_error(asha_u, v, bela, why='')[0], 'referral_invalid')
        self.assertEqual(self.refer_error(asha_u, v, bela, share=('records',))[0], 'referral_invalid')
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", bela_u)
        self.assertEqual(self.refer_error(asha_u, v, bela)[0], 'doctor_unavailable')
        self.as_owner()
        self.q("update public.profiles set account_status = 'active' where id = %s", bela_u)
        self.refer(asha_u, v, bela)
        self.assertEqual(self.refer_error(asha_u, v, bela)[0], 'already_referred')
        # a patient isn't a doctor
        self.as_user(me)
        self.assertEqual(self.error('select public.refer(%s, %s, %s)', v, bela, 'x y')[0], 'not_a_verified_doctor')

    def test_ba_visit_never_shares_the_bookers_card(self):
        asha_u, asha, _, bela = self.two_doctors()
        me = self.patient()
        self.card(me)
        ba = self.person(me)
        v = self.seen_visit(asha_u, asha, me)
        self.as_owner()
        self.q('update public.visits set person_id = %s, for_self = false where id = %s', ba['id'], v)
        self.assertEqual(self.refer_error(asha_u, v, bela, share=('card',))[0], 'card_only_for_self')

    def test_net_10_urgent_still_waits_for_the_yes(self):
        asha_u, asha, bela_u, bela = self.two_doctors()
        me = self.patient()
        v = self.seen_visit(asha_u, asha, me)
        r = self.refer(asha_u, v, bela, urgent=True)
        self.assertEqual((r['urgent'], r['status']), (True, 'waiting_patient'))
        self.assertEqual(self.incoming(bela_u), [])

    def test_referral_every_step_to_the_letter_back(self):
        asha_u, asha, bela_u, bela = self.two_doctors()
        me = self.patient()
        v = self.seen_visit(asha_u, asha, me)
        r = self.refer(asha_u, v, bela, share=('plan',))
        self.answer(me, r['id'], True)
        # accept with times from the next 14 days
        self.as_user(bela_u)
        for bad in ([], [datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(hours=1)],
                    [at(soon(20), 9)]):
            self.as_user(bela_u)
            self.assertEqual(self.error('select public.referral_accept(%s, %s)', r['id'], bad)[0], 'times_invalid')
        self.as_user(bela_u)
        got = self.call('select public.referral_accept(%s, %s)', r['id'], [at(soon(3), 10), at(soon(2), 9)])
        self.assertEqual(got['status'], 'accepted')
        self.assertEqual(len(got['times']), 2)
        # Asha sees it moved; the patient sees the times
        self.as_user(asha_u)
        self.assertEqual(self.call('select public.pro_referrals()')['out'][0]['status'], 'accepted')
        self.as_user(me)
        self.assertEqual(len(self.call('select public.my_referrals()')[0]['times']), 2)
        # booked: only a token with that doctor
        wrong = self.book(me, asha, at(soon(2), 10))
        self.as_user(me)
        self.assertEqual(self.error('select public.referral_booked(%s, %s)', r['id'], wrong['id'])[0],
                         'visit_not_for_this_referral')
        token = self.book(me, bela, at(soon(2), 9))
        self.as_user(me)
        self.assertEqual(self.call('select public.referral_booked(%s, %s)', r['id'], token['id'])['status'], 'booked')
        # a letter only once seen
        self.as_user(bela_u)
        self.assertEqual(self.error('select public.referral_letter(%s, %s)', r['id'], 'Seen.')[0],
                         'referral_not_open')
        self.as_owner()
        self.q("update public.visits set status = 'done', seen_at = now() where id = %s", token['id'])
        self.assertEqual(self.referral(r['id'])[0], 'seen')
        # only the doctor who saw them signs it
        self.as_user(asha_u)
        self.assertEqual(self.error('select public.referral_letter(%s, %s)', r['id'], 'Seen.')[0],
                         'referral_not_open')
        self.as_user(bela_u)
        self.call('select public.referral_letter(%s, %s)', r['id'],
                  'Seen today. Wax cleared; no further tests needed. Back to Dr Rao.')
        self.as_user(asha_u)
        out = self.call('select public.pro_referrals()')['out'][0]
        self.assertEqual((out['status'], out['letter']),
                         ('letter', 'Seen today. Wax cleared; no further tests needed. Back to Dr Rao.'))
        self.as_user(me)
        self.assertEqual(self.call('select public.my_referrals()')[0]['letter'],
                         'Seen today. Wax cleared; no further tests needed. Back to Dr Rao.')

    def test_referral_off_paths(self):
        asha_u, asha, bela_u, bela = self.two_doctors()
        me = self.patient()
        v = self.seen_visit(asha_u, asha, me)
        # not now: nothing reaches Bela; it can't be answered twice
        r = self.refer(asha_u, v, bela)
        self.assertEqual(self.answer(me, r['id'], False)['status'], 'not_now')
        self.assertEqual(self.incoming(bela_u), [])
        self.as_user(me)
        self.assertEqual(self.error('select public.referral_answer(%s, true)', r['id'])[0], 'referral_not_open')
        # asked again later; declined always with a reason
        r = self.refer(asha_u, v, bela)
        self.answer(me, r['id'], True)
        self.as_user(bela_u)
        self.assertEqual(self.error('select public.referral_decline(%s, %s)', r['id'], ' ')[0], 'reason_needed')
        self.as_user(bela_u)
        got = self.call('select public.referral_decline(%s, %s)', r['id'], 'I do not see children; try Dr Das.')
        self.assertEqual((got['status'], got['decline_reason']), ('declined', 'I do not see children; try Dr Das.'))
        # withdrawn before acceptance, not after
        r = self.refer(asha_u, v, bela)
        self.as_user(asha_u)
        self.assertEqual(self.call('select public.referral_withdraw(%s)', r['id'])['status'], 'withdrawn')
        self.as_user(me)
        self.assertEqual(self.error('select public.referral_answer(%s, true)', r['id'])[0], 'referral_not_open')
        r = self.refer(asha_u, v, bela)
        self.answer(me, r['id'], True)
        self.as_user(bela_u)
        self.call('select public.referral_accept(%s, %s)', r['id'], [at(soon(2), 9)])
        self.as_user(asha_u)
        self.assertEqual(self.error('select public.referral_withdraw(%s)', r['id'])[0], 'referral_not_open')
        # someone else's referral can't be answered or accepted
        other = self.patient()
        r2 = self.refer(asha_u, self.seen_visit(asha_u, asha, other), bela)
        self.as_user(me)
        self.assertEqual(self.error('select public.referral_answer(%s, true)', r2['id'])[0], 'referral_not_open')
        self.as_user(bela_u)
        self.assertEqual(self.error('select public.referral_accept(%s, %s)', r2['id'], [at(soon(2), 9)])[0],
                         'referral_not_open')

    def test_net_11_not_answered_in_seven_days_it_expires(self):
        asha_u, asha, bela_u, bela = self.two_doctors()
        me = self.patient()
        r = self.refer(asha_u, self.seen_visit(asha_u, asha, me), bela)
        self.as_owner()
        self.assertEqual(self.one("select private.expire_referrals(now() + interval '6 days')"), 0)
        self.assertEqual(self.one("select private.expire_referrals(now() + interval '8 days')"), 1)
        self.assertEqual(self.referral(r['id'])[0], 'expired')
        self.as_user(me)
        self.assertEqual(self.call('select public.my_referrals()')[0]['status'], 'expired')
        # after the patient's yes the doctor gets their own 7 days
        r = self.refer(asha_u, self.seen_visit(asha_u, asha, self.patient()), bela)
        self.as_owner()
        self.q("update public.referrals set expires_at = now() + interval '1 hour' where id = %s", r['id'])
        self.as_owner()
        pat = self.one('select patient_id from public.referrals where id = %s', r['id'])
        self.answer(pat, r['id'], True)
        self.as_owner()
        self.assertEqual(self.one("select private.expire_referrals(now() + interval '2 days')"), 0)
        self.assertEqual(self.one("select private.expire_referrals(now() + interval '8 days')"), 1)
        # nobody runs the sweep from the app
        self.as_user(asha_u)
        self.assertIsNotNone(self.denied('select private.expire_referrals()'))

    def test_the_receiving_doctor_suspended_before_the_yes(self):
        asha_u, asha, bela_u, bela = self.two_doctors()
        me = self.patient()
        r = self.refer(asha_u, self.seen_visit(asha_u, asha, me), bela)
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", bela_u)
        self.as_user(me)
        self.assertEqual(self.error('select public.referral_answer(%s, true)', r['id'])[0], 'doctor_unavailable')
        self.assertEqual(self.referral(r['id'])[0], 'waiting_patient')

    def test_net_09_a_teen_needs_their_parents_yes(self):
        asha_u, asha, _, bela = self.two_doctors()
        teen = self.teen()
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted' where id = %s", teen)
        self.agreed(teen, gender=None)
        r = self.refer(asha_u, self.seen_visit(asha_u, asha, teen), bela)
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'expired' where id = %s", teen)
        self.as_user(teen)
        self.assertEqual(self.error('select public.referral_answer(%s, true)', r['id'])[0], 'parent_needed')
        # saying not now needs nobody
        self.assertEqual(self.answer(teen, r['id'], False)['status'], 'not_now')

    def test_patients_never_reach_each_other(self):
        """P → P: never, in any form. No function here takes a patient as sender or receiver."""
        a, b = self.patient(), self.patient()
        for sql, args in (('select public.net_open_pair(%s)', (b,)),
                          ("select public.net_group_make('Friends', 'open', '{doctor}')", ()),
                          ('select public.net_people()', ())):
            self.as_user(a)
            self.assertEqual(self.error(sql, *args)[0], 'not_in_network', sql)


if __name__ == '__main__':
    unittest.main()
