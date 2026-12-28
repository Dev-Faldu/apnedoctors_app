"""Care in India, from abroad, part 2 (plan deep 18; AB-16 … AB-25): the trip after the person's yes. Their papers
and flights as they type them (never a passport number), the hospital's signed invitation letter for exactly those
names, the case manager's pickup and stay, "I've landed" and one check-in a day (not okay goes to the case manager at
once), the treating doctor's fit-to-fly note and records for home (the doctor's alone), follow-ups the hospital dates,
and "I'm home", which is the person's own.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import json

from test_abroad import Abroad, day


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(AbroadTrip):
        if name.startswith('test_ab_') and name in AbroadTrip.__dict__:
            suite.addTest(AbroadTrip(name))
    return suite


INVITE = ('Sabarmati Care Hospital invites the people named here to Ahmedabad for treatment planned by Dr Kavya '
          'Desai, from the first day of the plan, as the hospital writes it.')
PACK = {'procedure_on': day(0), 'op_note': 'Eight implants placed on both jaws under local anaesthesia, as written.',
        'implants': [{'name': 'Dental implant 4.1 x 10 mm', 'maker': 'As printed on the card', 'model': 'BL 4.1',
                      'lot': 'L2391'}],
        'imaging': [{'what': 'OPG after the implants', 'link': 'https://pacs.example/study/1.2.3'}],
        'medicines': [{'generic': 'Amoxicillin', 'how': '500 mg three times a day after food', 'days': '5 days'}],
        'warn_if': ['Bleeding that doesn’t stop with pressure', ' ', 'A fever above 101°F']}


class AbroadTrip(Abroad):
    def going(self, attendants=()):
        """A case agreed with Sabarmati Care Hospital: the person, their manager, the hospital's owner and doctor."""
        self.fees()
        m = self.manager('Ritika')
        owner, o = self.desk()
        doctor = self.member(owner, o, 'doctor', 'Kavya')
        u = self.patient()
        c = self.open_case(u)
        self.send(u, c, [o])
        req = self.request_of(u, o)['id']
        q = self.quote(owner, o, req)
        self.as_user(u)
        self.call('select public.abroad_choose(%s)', q)
        self.as_user(doctor)
        pl = self.call('select public.desk_abroad_plan_sign(%s, %s, %s)', o, q, json.dumps(self.plan(first_day=day(0))))
        self.as_user(u)
        self.call('select public.abroad_plan_answer(%s, true)', pl)
        return {'u': u, 'c': c, 'm': m, 'owner': owner, 'o': o, 'doctor': doctor, 'req': req}

    def travel(self, t, fields):
        self.as_user(t['u'])
        return self.call('select public.abroad_travel_set(%s, %s)', t['c'], json.dumps(fields))

    def desk_view(self, who, t):
        self.as_user(who)
        return self.call('select public.desk_abroad_request(%s, %s)', t['o'], t['req'])

    # ---- AB-16 · visa and papers, as typed -------------------------------------------------------------------
    def test_ab_16_papers_and_flights_as_the_person_types_them(self):
        t = self.going()
        self.travel(t, {'passport_name': '  MAYA SHARMA ', 'passport_until': day(400), 'attendants': ['RAVI SHARMA', ''],
                        'visa': 'applied', 'visa_on': day(-3), 'fly_in_at': '2027-01-10T02:30:00Z',
                        'fly_in_words': 'AI 102 from New York', 'fly_home_at': '2027-01-26T20:00:00Z'})
        tr = self.mine(t['u'])['travel']
        self.assertEqual((tr['passport_name'], tr['attendants'], tr['visa'], tr['fly_in_words']),
                         ('MAYA SHARMA', ['RAVI SHARMA'], 'applied', 'AI 102 from New York'))
        self.assertNotIn('passport_number', tr, 'a passport number is never kept')
        # a key sent as null clears it; keys not sent stay
        self.travel(t, {'fly_home_at': None})
        tr = self.mine(t['u'])['travel']
        self.assertEqual((tr['fly_home_at'], tr['passport_name']), (None, 'MAYA SHARMA'))
        for fields in [{'passport_number': 'Z1234567'}, {'visa': 'maybe'}, {'attendants': ['A', 'B', 'C']},
                       {'attendants': ['RAVI SHARMA', 'ASHA SHARMA', 'MEERA SHARMA']}, {'passport_name': 'MS'},
                       {'fly_in_at': '2027-01-10T02:30:00Z', 'fly_home_at': '2027-01-09T02:30:00Z'},
                       {'visa': 'not_yet'}, {'visa_on': 'soon'}]:
            self.as_user(t['u'])
            self.assertEqual(self.err('select public.abroad_travel_set(%s, %s)', t['c'], json.dumps(fields)),
                             'field_invalid', fields)
        self.travel(t, {'visa': 'granted', 'visa_on': day(-1), 'visa_until': day(59)})
        self.assertEqual(self.mine(t['u'])['travel']['visa'], 'granted')

    # ---- AB-17 · the invitation letter -------------------------------------------------------------------------
    def test_ab_17_the_invitation_is_signed_for_the_names_as_printed(self):
        t = self.going()
        self.as_user(t['doctor'])
        self.assertEqual(self.err('select public.desk_abroad_invite(%s, %s, %s, %s)', t['o'], t['req'], INVITE,
                                  'Dr Kavya Desai'), 'passport_name_needed')
        self.travel(t, {'passport_name': 'MAYA SHARMA', 'attendants': ['RAVI SHARMA']})
        billing = self.member(t['owner'], t['o'], 'billing', 'Jay')
        self.as_user(billing)
        self.assertEqual(self.err('select public.desk_abroad_invite(%s, %s, %s, %s)', t['o'], t['req'], INVITE,
                                  'Jay Patel'), 'not_your_part')
        self.as_user(t['doctor'])
        self.assertEqual(self.err('select public.desk_abroad_invite(%s, %s, %s, %s)', t['o'], t['req'], 'Too short.',
                                  'Dr Kavya Desai'), 'field_invalid')
        self.call('select public.desk_abroad_invite(%s, %s, %s, %s)', t['o'], t['req'], INVITE, 'Dr Kavya Desai')
        inv = self.mine(t['u'])['invitation']
        self.assertEqual((inv['for_names'], inv['hospital'], inv['signed_name']),
                         (['MAYA SHARMA', 'RAVI SHARMA'], 'Sabarmati Care Hospital', 'Dr Kavya Desai'))
        # a name changed later needs a new letter: the signed one keeps the names it was signed for
        self.travel(t, {'attendants': []})
        self.assertEqual(self.mine(t['u'])['invitation']['for_names'], ['MAYA SHARMA', 'RAVI SHARMA'])

    # ---- AB-18 · only an agreed plan's hospital, while the case is open -----------------------------------------
    def test_ab_18_only_the_agreed_hospital_writes_the_trip_and_only_while_open(self):
        self.fees()
        owner, o = self.desk()
        doctor = self.member(owner, o, 'doctor', 'Kavya')
        u = self.patient()
        c = self.open_case(u)
        self.send(u, c, [o])
        req = self.request_of(u, o)['id']
        q = self.quote(owner, o, req)
        self.as_user(u)
        self.call('select public.abroad_choose(%s)', q)
        self.as_user(doctor)
        self.assertEqual(self.err('select public.desk_abroad_fit(%s, %s, %s, %s, %s)', o, req, day(10),
                                  'Fit to fly from this day.', 'Dr Kavya Desai'), 'not_agreed')
        self.as_user(u)
        self.assertEqual(self.err('select public.abroad_landed(%s)', c), 'not_agreed')
        self.assertNotIn('fit', self.desk_view(doctor, {'o': o, 'req': req}), 'no trip until the plan is agreed')
        # another hospital never writes it
        other_owner, o2 = self.desk('Narmada Multispeciality', 'Mumbai')
        other_doctor = self.member(other_owner, o2, 'doctor', 'Arjun')
        self.as_user(other_doctor)
        self.assertEqual(self.err('select public.desk_abroad_fit(%s, %s, %s, %s, %s)', o2, req, day(10),
                                  'Fit to fly from this day.', 'Dr Arjun Rao'), 'not_found')
        t = self.going()
        self.as_user(t['u'])
        self.call('select public.abroad_case_close(%s)', t['c'])
        self.as_user(t['doctor'])
        self.assertEqual(self.err('select public.desk_abroad_fit(%s, %s, %s, %s, %s)', t['o'], t['req'], day(10),
                                  'Fit to fly from this day.', 'Dr Kavya Desai'), 'not_agreed')
        self.as_user(t['u'])
        self.assertEqual(self.err('select public.abroad_travel_set(%s, %s)', t['c'], '{}'), 'case_closed')

    # ---- AB-19 · landing: the pickup, the stay, "I've landed" ----------------------------------------------------
    def test_ab_19_the_case_manager_writes_the_pickup_and_the_person_says_they_landed(self):
        t = self.going()
        self.as_user(t['m'])
        self.call('select public.cm_landing_set(%s, %s, %s)', t['c'], 'Suresh meets you at Arrivals gate 4.',
                  'Hotel Riverfront, Ashram Road, 10 minutes from the hospital')
        stranger = self.manager('Neha')
        self.as_user(stranger)
        self.assertEqual(self.err('select public.cm_landing_set(%s, %s, %s)', t['c'], 'Someone meets you.', 'A hotel'),
                         'not_found')
        tr = self.mine(t['u'])['travel']
        self.assertEqual(tr['pickup_words'], 'Suresh meets you at Arrivals gate 4.')
        self.assertEqual(self.mine(t['u'])['stage'], 'going')
        self.as_user(t['u'])
        self.assertEqual(self.err('select public.abroad_check_in(%s, true, null)', t['c']), 'not_landed')
        self.call('select public.abroad_landed(%s)', t['c'])
        self.assertEqual(self.err('select public.abroad_landed(%s)', t['c']), 'already_landed')
        self.assertEqual(self.mine(t['u'])['stage'], 'in_india')
        self.as_user(t['m'])
        mine = self.call('select public.cm_cases()')['mine'][0]
        self.assertEqual((mine['stage'], mine['not_okay'], mine['missed']), ('in_india', False, False),
                         'landed today: nothing is missed yet')

    # ---- AB-20 · one check-in a day; not okay reaches the case manager ------------------------------------------
    def test_ab_20_a_check_in_a_day_and_not_okay_goes_to_the_case_manager_once(self):
        t = self.going()
        self.as_user(t['m'])
        self.as_user(t['u'])
        self.call('select public.abroad_landed(%s)', t['c'])
        self.call('select public.abroad_check_in(%s, true, null)', t['c'])
        self.call('select public.abroad_check_in(%s, false, %s)', t['c'], 'The stitches hurt more today.')
        self.call('select public.abroad_check_in(%s, false, %s)', t['c'], 'Still sore.')
        case = self.mine(t['u'])
        self.assertEqual(len(case['checkins']), 1, 'one a day; a later one changes it')
        self.assertEqual((case['checkins'][0]['okay'], case['checkins'][0]['words']), (False, 'Still sore.'))
        said = [x['words'] for x in case['messages'] if not x['from_manager']]
        self.assertEqual(said, ['Today’s check-in: not okay. The stitches hurt more today.'],
                         'told once, in their words')
        self.as_user(t['m'])
        self.assertTrue(self.call('select public.cm_cases()')['mine'][0]['not_okay'])
        self.assertEqual(self.desk_view(t['doctor'], t)['checkins'][0]['words'], 'Still sore.',
                         'the treating team sees it too')
        self.as_user(t['u'])
        for args in [(None, None), (True, 'x' * 301)]:
            self.assertEqual(self.err('select public.abroad_check_in(%s, %s, %s)', t['c'], *args), 'field_invalid')
        # a check-in missed after noon, the day after landing
        self.as_owner()
        self.q("update public.abroad_travel set landed_at = now() - interval '2 days' where case_id = %s", t['c'])
        self.q('delete from public.abroad_checkins where case_id = %s', t['c'])
        self.as_user(t['m'])
        hour = self.one("select extract(hour from (clock_timestamp() at time zone 'Asia/Kolkata'))")
        self.assertEqual(self.call('select public.cm_cases()')['mine'][0]['missed'], hour >= 12)

    # ---- AB-21 · fit to fly, the treating doctor's own ----------------------------------------------------------
    def test_ab_21_fit_to_fly_is_the_treating_doctors_and_never_before_the_plan(self):
        t = self.going()
        self.as_user(t['owner'])
        self.assertEqual(self.err('select public.desk_abroad_fit(%s, %s, %s, %s, %s)', t['o'], t['req'], day(12),
                                  'Fit to fly from this day.', 'Nikhil Shah'), 'not_your_part')
        self.as_user(t['doctor'])
        self.assertEqual(self.err('select public.desk_abroad_fit(%s, %s, %s, %s, %s)', t['o'], t['req'], day(-1),
                                  'Fit to fly from this day.', 'Dr Kavya Desai'), 'field_invalid')
        self.call('select public.desk_abroad_fit(%s, %s, %s, %s, %s)', t['o'], t['req'], day(12),
                  'Healing well at the check today; fit to fly from this day.', 'Dr Kavya Desai')
        self.call('select public.desk_abroad_fit(%s, %s, %s, %s, %s)', t['o'], t['req'], day(14),
                  'One more check needed; fit to fly from this day.', 'Dr Kavya Desai')
        fit = self.mine(t['u'])['fit']
        self.assertEqual((fit['earliest'], fit['signed_name']), (day(14), 'Dr Kavya Desai'), 'the newest note shows')
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.abroad_fit'), 2, 'every note kept')

    # ---- AB-22 · records for home, as the doctor writes them ----------------------------------------------------
    def test_ab_22_records_for_home_are_the_doctors_pack_every_word_as_written(self):
        t = self.going()
        self.as_user(t['doctor'])
        self.call('select public.desk_abroad_records(%s, %s, %s, %s)', t['o'], t['req'], json.dumps(PACK),
                  'Dr Kavya Desai')
        r = self.mine(t['u'])['records']
        self.assertEqual((r['op_note'], r['implants'][0]['lot'], r['medicines'][0]['generic'], r['warn_if']),
                         (PACK['op_note'], 'L2391', 'Amoxicillin',
                          ['Bleeding that doesn’t stop with pressure', 'A fever above 101°F']))
        bad = [{'imaging': [{'what': 'OPG', 'link': 'http://pacs.example/x'}]},
               {'implants': [{'maker': 'No name'}]}, {'medicines': [{'generic': 'Amoxicillin'}]},
               {'procedure_on': day(1)}, {'op_note': 'Too short'}, {'warn_if': ['x' * 201]}, {'implants': 'one'}]
        self.as_user(t['doctor'])
        for change in bad:
            self.assertEqual(self.err('select public.desk_abroad_records(%s, %s, %s, %s)', t['o'], t['req'],
                                      json.dumps({**PACK, **change}), 'Dr Kavya Desai'), 'field_invalid', change)
        nurse = self.member(t['owner'], t['o'], 'nurse', 'Rina')
        self.as_user(nurse)
        self.assertEqual(self.err('select public.desk_abroad_records(%s, %s, %s, %s)', t['o'], t['req'],
                                  json.dumps(PACK), 'Rina'), 'not_your_part')

    # ---- AB-23 · follow-ups the hospital dates, done by the person -------------------------------------------------
    def test_ab_23_follow_ups_dated_by_the_hospital_and_marked_done_by_the_person(self):
        t = self.going()
        self.as_user(t['doctor'])
        f1 = self.call('select public.desk_abroad_followup_add(%s, %s, %s, %s, %s)', t['o'], t['req'], day(30), 'video',
                       'A video check of the healing')
        f2 = self.call('select public.desk_abroad_followup_add(%s, %s, %s, %s, %s)', t['o'], t['req'], day(90),
                       'home_doctor', 'An X-ray with your dentist at home')
        for args in [(day(-1), 'video', 'A video check'), (day(5), 'dance', 'Something else'),
                     (day(5), 'video', 'Hi')]:
            self.assertEqual(self.err('select public.desk_abroad_followup_add(%s, %s, %s, %s, %s)', t['o'], t['req'],
                                      *args), 'field_invalid', args)
        self.assertEqual([f['kind'] for f in self.mine(t['u'])['followups']], ['video', 'home_doctor'])
        self.as_user(t['u'])
        self.call('select public.abroad_followup_done(%s, true)', f1)
        self.as_user(t['doctor'])
        self.assertEqual(self.err('select public.desk_abroad_followup_remove(%s, %s)', t['o'], f1), 'already_done')
        self.call('select public.desk_abroad_followup_remove(%s, %s)', t['o'], f2)
        self.assertEqual(len(self.mine(t['u'])['followups']), 1)
        stranger = self.patient('Ben')
        self.as_user(stranger)
        self.assertEqual(self.err('select public.abroad_followup_done(%s, true)', f1), 'not_found')

    # ---- AB-24 · home again is the person's own ------------------------------------------------------------
    def test_ab_24_im_home_is_the_persons_own_after_landing_once(self):
        t = self.going()
        self.as_user(t['u'])
        self.assertEqual(self.err('select public.abroad_home_again(%s)', t['c']), 'not_landed')
        self.call('select public.abroad_landed(%s)', t['c'])
        self.call('select public.abroad_home_again(%s)', t['c'])
        self.assertEqual(self.err('select public.abroad_home_again(%s)', t['c']), 'already_home')
        self.assertEqual(self.mine(t['u'])['stage'], 'home')
        self.as_user(t['u'])
        self.call('select public.abroad_check_in(%s, true, null)', t['c'])
        self.assertTrue(self.mine(t['u'])['checkins'][0]['okay'], 'check-ins go on at home')
        self.assertEqual(self.desk_view(t['doctor'], t)['stage'], 'home')

    # ---- AB-25 · nobody else reads it, and it goes with the account --------------------------------------------------
    def test_ab_25_nobody_else_reads_the_trip_and_it_goes_with_the_account(self):
        t = self.going()
        self.travel(t, {'passport_name': 'MAYA SHARMA'})
        stranger = self.patient('Ben')
        self.as_user(stranger)
        for sql, args in [('select public.abroad_travel_set(%s, %s)', (t['c'], '{}')),
                          ('select public.abroad_landed(%s)', (t['c'],)),
                          ('select public.abroad_check_in(%s, true, null)', (t['c'],)),
                          ('select public.abroad_home_again(%s)', (t['c'],))]:
            self.assertEqual(self.err(sql, *args), 'not_found', sql)
        self.assertEqual(self.err('select public.cm_landing_set(%s, %s, %s)', t['c'], 'Someone meets you.', 'A hotel'),
                         'not_a_case_manager')
        self.as_anon()
        self.assertIsNotNone(self.denied('select public.abroad_travel_set(%s, %s)', t['c'], '{}'))
        self.as_user(t['doctor'])
        self.call('select public.desk_abroad_records(%s, %s, %s, %s)', t['o'], t['req'], json.dumps(PACK),
                  'Dr Kavya Desai')
        self.as_owner()
        self.q('delete from storage.objects where owner = %s', t['u'])
        self.q('delete from auth.users where id = %s', t['u'])
        for table in ('abroad_travel', 'abroad_invitations', 'abroad_checkins', 'abroad_fit', 'abroad_records',
                      'abroad_followups'):
            self.assertEqual(self.one(f'select count(*) from public.{table}'), 0, table)
