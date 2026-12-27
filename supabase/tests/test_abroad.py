"""Care in India, from abroad, part 1 (plan deep 18; AB-01 … AB-15): where you live, a case in your words, its file in
your own folder, a named case manager, the hospitals that take cases from abroad (the metros you chose first, then
every other city, each group by name, never by who pays), the case sent only where you say with only the files you
tick, quotes written line by line with both of ApneDoctors' fees stamped on every one, choosing, the signed plan and
your yes, the care pass at the desk, messages and who looked.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json

from test_hospital_os import HospitalOs
from test_partners import ist_today

FEES = {'case_fee_paise': 4000000, 'hospital_share': 0.1}  # test numbers only; the real ones are set by SQL


def load_tests(loader, tests, pattern):
    suite = tests.__class__()
    for name in loader.getTestCaseNames(Abroad):
        if name.startswith('test_ab_'):
            suite.addTest(Abroad(name))
    return suite


def day(n):
    return (ist_today() + datetime.timedelta(days=n)).isoformat()


QUOTE = {'doctor_name': 'Dr Kavya Desai', 'doctor_reg': 'Gujarat State Dental Council A-11223',
         'package_words': 'Implants and fixed teeth on both jaws, as the hospital writes it', 'first_day': day(20),
         'first_time': '10:30', 'nights_hospital': 0, 'nights_city': 14, 'implant': 'As named by the hospital',
         'not_included': 'A bone graft, if the in-person check finds it is needed',
         'complication_rule': 'Any problem from the treatment within 90 days is cared for at no cost, as written',
         'valid_until': day(40)}
LINES = [{'what': 'Implants, 8, with the surgeon’s fee', 'paise': 40000000},
         {'what': 'Fixed teeth, both jaws', 'paise': 20000000},
         {'what': 'Medicines after you fly home', 'paise': 300000, 'included': False}]


class Abroad(HospitalOs):
    # ---- helpers -------------------------------------------------------------------------------
    def patient(self, first='Maya', country='US'):
        u = self.person(first)
        self.agreed(u, None)
        self.as_user(u)
        self.call('select public.abroad_home_set(%s)', country)
        return u

    def open_case(self, u, treatment='dental_full_mouth', cities=('ahmedabad',), ticks=True):
        self.as_user(u)
        c = self.call('select public.abroad_case_open(%s, %s, %s, %s, %s)', treatment,
                      'My dentist says I need work on most of my teeth.', list(cities), day(15), day(45))
        if ticks:
            self.call('select public.abroad_case_update(%s, %s)', c, json.dumps({'passport_ok': True, 'away_ok': True}))
        return c

    def manager(self, first='Ritika'):
        u = self.person(first)
        self.as_owner()
        self.q('insert into private.case_managers (user_id, name) values (%s, %s)', u, first)
        return u

    def desk(self, name='Sabarmati Care Hospital', city='Ahmedabad', takes=True, acc=('NABH',), treatments=()):
        owner = self.apply('hospital', {'name': name, 'city': city, 'registration_number': 'GJ/AHD/CEA/2019/118',
                                        'contact_person': 'Nikhil Shah'})
        o = self.org(owner)
        self.as_user(owner)
        self.call('select public.desk_abroad_set(%s, %s, %s, %s, %s)', o, takes, list(acc), list(treatments), 72)
        return owner, o

    def fees(self, value=None):
        self.as_owner()
        self.q("insert into private.app_config (key, value) values ('abroad', %s) "
               "on conflict (key) do update set value = excluded.value", json.dumps(value or FEES))

    def file(self, u, c, name='Dental X-ray (OPG)', kind='xray'):
        path = f'{u}/abroad/{c}/{name[:6].replace(" ", "")}.pdf'
        self.as_owner()
        self.q("insert into storage.objects (bucket_id, name, owner) values ('records', %s, %s)", path, u)
        self.as_user(u)
        return self.call('select public.abroad_file_add(%s, %s, %s, %s)', c, kind, name, path), path

    def mine(self, u):
        self.as_user(u)
        return self.call('select public.my_abroad()')['case']

    def send(self, u, c, orgs, files=()):
        self.as_user(u)
        return self.call('select public.abroad_send(%s, %s, %s)', c, list(orgs), list(files))

    def request_of(self, u, o):
        return next(r for r in self.mine(u)['requests'] if r['org_id'] == str(o))

    def quote(self, owner, o, req, quote=None, lines=None, send=True):
        self.as_user(owner)
        q = self.call('select public.desk_abroad_quote_save(%s, %s, %s, %s)', o, req, json.dumps(quote or QUOTE),
                      json.dumps(lines or LINES))
        if send:
            self.call('select public.desk_abroad_quote_send(%s, %s)', o, q)
        return q

    def sees(self, u, path):
        self.as_user(u)
        return self.one('select count(*) from storage.objects where bucket_id = %s and name = %s', 'records', path)

    # ---- AB-01 · where you live, and a case in your words --------------------------------------------
    def test_ab_01_a_case_opens_in_your_words_for_an_adult_who_lives_abroad(self):
        u = self.person('Maya')
        self.as_user(u)
        self.assertEqual(self.call('select public.abroad_home_set(%s)', ' us '), {'country': 'US'})
        self.assertEqual(self.call('select public.my_abroad()')['home'], 'US')
        self.assertEqual(self.err('select public.abroad_case_open(%s, %s, %s, null, null)', 'knee_replacement',
                                  'My doctor says a new knee.', []), 'consent_needed')
        self.agreed(u, None)
        c = self.open_case(u, 'knee_replacement', cities=())
        case = self.mine(u)
        self.assertEqual((case['treatment'], case['country'], case['stage'], case['status']),
                         ('knee_replacement', 'US', 'file', 'open'))
        self.as_user(u)
        self.assertEqual(self.err('select public.abroad_case_open(%s, %s, %s, null, null)', 'hip_replacement',
                                  'And my hip as well, please.', []), 'case_open')
        self.call('select public.abroad_case_close(%s)', c)
        for args, word in [(('a_new_heart', 'My doctor said so, in words.', []), 'field_invalid'),
                           (('knee_replacement', 'Too short', []), 'field_invalid'),
                           (('knee_replacement', 'My doctor says a new knee.', ['indore']), 'field_invalid')]:
            self.assertEqual(self.err('select public.abroad_case_open(%s, %s, %s, null, null)', *args), word)
        self.assertEqual(self.err('select public.abroad_case_open(%s, %s, %s, %s, null)', 'knee_replacement',
                                  'My doctor says a new knee.', [], day(-1)), 'field_invalid')
        # living in India: the booking everyone in India has, not this
        indian = self.person('Priya')
        self.agreed(indian, None)
        self.as_user(indian)
        self.assertEqual(self.err('select public.abroad_case_open(%s, %s, %s, null, null)', 'cataract',
                                  'My eye doctor says cataract surgery.', []), 'home_needed')
        self.call('select public.abroad_home_set(%s)', 'IN')
        self.assertEqual(self.err('select public.abroad_case_open(%s, %s, %s, null, null)', 'cataract',
                                  'My eye doctor says cataract surgery.', []), 'home_needed')
        # adults only for now
        t = self.teen()
        self.as_user(t)
        self.call('select public.abroad_home_set(%s)', 'GB')
        self.assertEqual(self.err('select public.abroad_case_open(%s, %s, %s, null, null)', 'dental_other',
                                  'My dentist says braces.', []), 'adults_only')

    def test_ab0_02_ab0_07_they_choose_their_home_and_changing_it_later_deletes_nothing(self):
        u = self.person('Maya')
        self.agreed(u, None)
        self.as_user(u)
        self.call('select public.abroad_home_set(%s)', 'US')
        c = self.open_case(u, 'knee_replacement', cities=())
        # home to India (they moved back): the case and its file stay, only the home changes
        self.as_user(u)
        self.assertEqual(self.call('select public.abroad_home_set(%s)', 'IN'), {'country': 'IN'})
        self.assertEqual(self.call('select public.my_abroad()')['home'], 'IN')
        self.as_owner()
        self.assertEqual(self.q('select count(*) from public.abroad_cases where id = %s', c)[0][0], 1)
        # and back abroad: the same case, still theirs
        self.as_user(u)
        self.call('select public.abroad_home_set(%s)', 'GB')
        self.assertEqual(self.mine(u)['treatment'], 'knee_replacement')

    # ---- AB-02 · a named person on every case ---------------------------------------------------------
    def test_ab_02_the_case_manager_with_fewest_open_cases_takes_it(self):
        nobody = self.patient('Ana')
        c0 = self.open_case(nobody)
        self.assertIsNone(self.mine(nobody)['manager'], 'no case manager yet: it waits, said so')
        r = self.manager('Ritika')
        s = self.manager('Sana')
        self.as_user(r)
        cases = self.call('select public.cm_cases()')
        self.assertEqual(cases['waiting'][0]['id'], str(c0))
        self.assertNotIn('words', cases['waiting'][0], 'only what it is and when, until it is taken')
        self.call('select public.cm_take(%s)', c0)
        self.as_user(s)
        self.assertEqual(self.err('select public.cm_take(%s)', c0), 'already_taken')
        self.assertEqual(self.err('select public.cm_case(%s)', c0), 'not_found', 'only your own cases')
        b = self.patient('Ben')
        self.open_case(b)
        self.assertEqual(self.mine(b)['manager']['name'], 'Sana', 'Ritika has one open, Sana none')
        self.assertEqual((self.mine(b)['manager']['from_hour'], self.mine(b)['manager']['to_hour']), (9, 18))
        stranger = self.person('Ravi')
        self.as_user(stranger)
        self.assertEqual(self.err('select public.cm_cases()'), 'not_a_case_manager')

    # ---- AB-03 · the hospitals, never by who pays -------------------------------------------------------
    def test_ab_03_hospitals_in_your_metros_first_then_every_other_city_each_by_name(self):
        self.desk('Sabarmati Care Hospital', 'Ahmedabad')
        self.desk('Narmada Multispeciality', 'Navi Mumbai', acc=('JCI',))
        self.desk('Asha Hospital', 'Indore', acc=())
        self.desk('Not Taking Hospital', 'Ahmedabad', takes=False)
        self.desk('Eyes Only Hospital', 'Pune', treatments=('cataract',))
        ph = self.apply()  # a pharmacy is never in the list
        u = self.patient()
        c = self.open_case(u, cities=('ahmedabad',))
        self.as_user(u)
        got = self.call('select public.abroad_hospitals(%s)', c)
        self.assertEqual([(h['name'], h['first']) for h in got],
                         [('Sabarmati Care Hospital', True), ('Asha Hospital', False),
                          ('Narmada Multispeciality', False)])
        self.assertEqual(got[2]['metro'], 'mumbai')
        self.assertEqual(got[0]['accreditations'], ['NABH'])
        self.call('select public.abroad_case_update(%s, %s)', c, json.dumps({'cities': []}))
        got = self.call('select public.abroad_hospitals(%s)', c)
        self.assertEqual([h['name'] for h in got],
                         ['Narmada Multispeciality', 'Sabarmati Care Hospital', 'Asha Hospital'],
                         'no city chosen: every metro first')
        self.assertIsNotNone(ph)

    # ---- AB-04 · consent for every share ---------------------------------------------------------------
    def test_ab_04_the_case_goes_only_where_you_say_with_only_the_files_you_tick(self):
        owner, o = self.desk()
        doctor = self.member(owner, o, 'doctor', 'Kavya')
        nurse = self.member(owner, o, 'nurse', 'Sunita')
        _, o2 = self.desk('Narmada Multispeciality', 'Mumbai')
        other_owner, o3 = self.desk('Asha Hospital', 'Indore')
        u = self.patient()
        c = self.open_case(u, ticks=False)
        xray, xpath = self.file(u, c)
        letter, lpath = self.file(u, c, 'Your dentist’s letter', 'letter')
        self.as_user(u)
        self.assertEqual(self.err('select public.abroad_send(%s, %s, %s)', c, [o], [xray]), 'travel_first')
        self.call('select public.abroad_case_update(%s, %s)', c, json.dumps({'passport_ok': True, 'away_ok': True}))
        self.assertEqual(self.send(u, c, [o, o2], [xray]), 2)
        self.assertEqual(self.mine(u)['stage'], 'asked')
        self.assertEqual(self.err('select public.abroad_send(%s, %s, %s)', c, [o], []), 'already_asked')
        _, o4 = self.desk('Fourth Hospital', 'Delhi')
        self.as_user(u)
        self.assertEqual(self.err('select public.abroad_send(%s, %s, %s)', c, [o3, o4], []), 'too_many')
        # the hospital sees the case and only the X-ray; the letter stays yours
        req = self.request_of(u, o)['id']
        self.as_user(doctor)
        r = self.call('select public.desk_abroad_request(%s, %s)', o, req)
        self.assertEqual((r['first_name'], r['country'], r['treatment'], [f['name'] for f in r['files']]),
                         ('Maya', 'US', 'dental_full_mouth', ['Dental X-ray (OPG)']))
        self.assertIsNone(r['full_name'], 'the full name only once there is an agreed plan')
        self.assertEqual(self.sees(doctor, xpath), 1)
        self.assertEqual(self.sees(doctor, lpath), 0)
        self.assertEqual(self.sees(other_owner, xpath), 0, 'a hospital not asked sees nothing')
        self.as_user(doctor)
        self.assertEqual(self.call('select public.abroad_file_open(%s)', xray), xpath)
        self.assertEqual(self.err('select public.abroad_file_open(%s)', letter), 'not_found')
        self.as_user(nurse)
        self.assertEqual(self.err('select public.desk_abroad_request(%s, %s)', o, req), 'not_your_part')
        self.as_user(other_owner)
        self.assertEqual(self.err('select public.desk_abroad_request(%s, %s)', o3, req), 'not_found')
        # one more file, with your yes
        self.as_user(u)
        self.call('select public.abroad_share_file(%s, %s)', req, letter)
        self.assertEqual(self.sees(doctor, lpath), 1)
        case = self.mine(u)
        self.assertEqual({f['name']: f['shared_with'] for f in case['files']},
                         {'Dental X-ray (OPG)': ['Sabarmati Care Hospital', 'Narmada Multispeciality'],
                          'Your dentist’s letter': ['Sabarmati Care Hospital']})
        self.assertEqual([l['who'] for l in case['looks']][:2], ['Sabarmati Care Hospital'] * 2,
                         'the X-ray opened and the request opened, kept for her')
        # a hospital that stops taking cases from abroad can't be asked
        self.as_user(other_owner)
        self.call('select public.desk_abroad_set(%s, false, %s, %s, 72)', o3, [], [])
        u2 = self.patient('Ben')
        c2 = self.open_case(u2)
        self.as_user(u2)
        self.assertEqual(self.err('select public.abroad_send(%s, %s, %s)', c2, [o3], []), 'hospital_unavailable')

    # ---- AB-05 · each part at the hospital ---------------------------------------------------------------
    def test_ab_05_only_the_hospitals_desk_answers_and_only_its_admin_sets_it(self):
        owner, o = self.desk()
        doctor = self.member(owner, o, 'doctor', 'Kavya')
        reception = self.member(owner, o, 'reception', 'Pooja')
        self.as_user(doctor)
        self.assertEqual(self.call('select public.desk_abroad(%s)', o)['role'], 'doctor')
        self.assertEqual(self.err('select public.desk_abroad_set(%s, true, %s, %s, 48)', o, ['NABH'], []),
                         'admin_only')
        self.as_user(reception)
        self.assertEqual(self.err('select public.desk_abroad(%s)', o), 'not_your_part')
        ph = self.apply()
        self.as_user(ph)
        self.assertEqual(self.err('select public.desk_abroad(%s)', self.org(ph)), 'not_a_hospital')
        self.as_user(owner)
        self.assertEqual(self.err('select public.desk_abroad_set(%s, true, %s, %s, 48)', o, ['ISO'], []),
                         'field_invalid', 'NABH or JCI, as the hospital states it')
        self.assertEqual(self.err('select public.desk_abroad_set(%s, true, %s, %s, 48)', o, [], ['magic']),
                         'field_invalid')

    # ---- AB-06 · a quote written line by line, both fees on it ------------------------------------------
    def test_ab_06_a_quote_is_complete_and_carries_both_fees_from_the_one_setting(self):
        owner, o = self.desk()
        u = self.patient()
        c = self.open_case(u)
        self.send(u, c, [o])
        req = self.request_of(u, o)['id']
        self.as_user(owner)
        for quote, lines, word in [(QUOTE, [], 'lines_needed'),
                                   (QUOTE, [{'what': 'Only what is not included', 'paise': 5, 'included': False}],
                                    'lines_needed'),
                                   ({**QUOTE, 'nights_city': 0}, LINES, 'field_invalid'),
                                   ({**QUOTE, 'complication_rule': ''}, LINES, 'field_invalid'),
                                   ({**QUOTE, 'first_time': '25:00'}, LINES, 'field_invalid')]:
            self.assertEqual(self.err('select public.desk_abroad_quote_save(%s, %s, %s, %s)', o, req,
                                      json.dumps(quote), json.dumps(lines)), word)
        q = self.quote(owner, o, req, send=False)
        self.assertEqual(self.request_of(u, o)['quotes'], [], 'a draft is never shown to her')
        self.as_user(owner)
        self.assertEqual(self.err('select public.desk_abroad_quote_send(%s, %s)', o, q), 'fees_not_set')
        self.fees({'case_fee_paise': 4000000})
        self.as_user(owner)
        self.assertEqual(self.err('select public.desk_abroad_quote_send(%s, %s)', o, q), 'fees_not_set')
        self.fees()
        self.as_user(owner)
        self.call('select public.desk_abroad_quote_send(%s, %s)', o, q)
        self.assertEqual(self.err('select public.desk_abroad_quote_send(%s, %s)', o, q), 'already_sent')
        [got] = self.request_of(u, o)['quotes']
        self.assertEqual((got['package_paise'], got['case_fee_paise'], got['hospital_share'], got['share_paise']),
                         (60000000, 4000000, 0.1, 6000000))
        self.assertEqual((got['first_day'], got['first_time'], got['nights_city'], got['valid_until']),
                         (QUOTE['first_day'], '10:30', 14, QUOTE['valid_until']))
        self.assertEqual([(l['what'], l['included']) for l in got['lines']][2],
                         ('Medicines after you fly home', False))
        self.assertEqual(self.mine(u)['stage'], 'quotes')
        # a quote whose first day has passed can't go
        owner2, o2 = self.desk('Narmada Multispeciality', 'Mumbai')
        self.send(u, c, [o2])
        req2 = self.request_of(u, o2)['id']
        self.as_user(owner2)
        q2 = self.call('select public.desk_abroad_quote_save(%s, %s, %s, %s)', o2, req2,
                       json.dumps({**QUOTE, 'first_day': day(-1)}), json.dumps(LINES))
        self.as_user(owner2)
        self.assertEqual(self.err('select public.desk_abroad_quote_send(%s, %s)', o2, q2), 'dates_past')

    # ---- AB-07 · the same fees for every hospital, in the order they arrived --------------------------
    def test_ab_07_every_hospitals_quote_carries_the_same_fees_and_comes_in_arrival_order(self):
        self.fees()
        owner, o = self.desk('Zenith Hospital', 'Ahmedabad')
        owner2, o2 = self.desk('Aarogya Hospital', 'Ahmedabad')
        u = self.patient()
        c = self.open_case(u)
        self.send(u, c, [o, o2])
        self.quote(owner2, o2, self.request_of(u, o2)['id'], lines=[{'what': 'Everything, as written',
                                                                     'paise': 90000000}])
        self.quote(owner, o, self.request_of(u, o)['id'])
        quotes = sorted([q for r in self.mine(u)['requests'] for q in r['quotes']], key=lambda q: q['sent_at'])
        self.assertEqual([q['package_paise'] for q in quotes], [90000000, 60000000], 'arrival, never fee or name')
        self.assertEqual({(q['case_fee_paise'], q['hospital_share']) for q in quotes}, {(4000000, 0.1)})

    # ---- AB-08 · a new version never changes the one you chose ------------------------------------------
    def test_ab_08_a_new_quote_replaces_an_unchosen_one_and_waits_beside_a_chosen_one(self):
        self.fees()
        owner, o = self.desk()
        u = self.patient()
        c = self.open_case(u)
        self.send(u, c, [o])
        req = self.request_of(u, o)['id']
        q1 = self.quote(owner, o, req)
        q2 = self.quote(owner, o, req, quote={**QUOTE, 'nights_city': 16})
        self.assertEqual([(q['version'], q['status']) for q in self.request_of(u, o)['quotes']],
                         [(1, 'superseded'), (2, 'sent')])
        self.as_user(u)
        self.assertEqual(self.err('select public.abroad_choose(%s)', q1), 'quote_closed')
        self.call('select public.abroad_choose(%s)', q2)
        self.quote(owner, o, req, quote={**QUOTE, 'nights_city': 18})
        self.assertEqual([(q['version'], q['status']) for q in self.request_of(u, o)['quotes']],
                         [(1, 'superseded'), (2, 'chosen'), (3, 'sent')], 'yours stays until you choose the new one')
        q3 = self.request_of(u, o)['quotes'][2]['id']
        self.as_user(u)
        self.call('select public.abroad_choose(%s)', q3)
        self.assertEqual([q['status'] for q in self.request_of(u, o)['quotes']],
                         ['superseded', 'superseded', 'chosen'])

    # ---- AB-09 · choosing ----------------------------------------------------------------------------
    def test_ab_09_choosing_another_hospital_sets_the_first_back_and_an_expired_quote_cant_be_chosen(self):
        self.fees()
        owner, o = self.desk()
        owner2, o2 = self.desk('Narmada Multispeciality', 'Mumbai')
        u = self.patient()
        c = self.open_case(u)
        self.send(u, c, [o, o2])
        qa = self.quote(owner, o, self.request_of(u, o)['id'])
        qb = self.quote(owner2, o2, self.request_of(u, o2)['id'])
        self.as_user(u)
        self.call('select public.abroad_choose(%s)', qa)
        self.as_user(owner)
        self.call('select public.desk_abroad_plan_sign(%s, %s, %s)', o, qa, json.dumps(self.plan()))
        self.assertEqual(self.mine(u)['stage'], 'plan')
        self.as_user(u)
        self.call('select public.abroad_choose(%s)', qb)
        case = self.mine(u)
        self.assertEqual((case['stage'], case['plan']), ('chosen', None), 'the first plan, unanswered, goes with it')
        self.assertEqual({r['hospital']: r['status'] for r in case['requests']},
                         {'Sabarmati Care Hospital': 'quoted', 'Narmada Multispeciality': 'chosen'})
        self.as_owner()
        self.q('update public.abroad_quotes set valid_until = %s where id = %s', day(-1), qa)
        self.as_user(u)
        self.assertEqual(self.err('select public.abroad_choose(%s)', qa), 'quote_expired')

    def plan(self, **kw):
        return {'words': 'Implants on both jaws in two visits, as Dr Kavya Desai examined and wrote.',
                'may_change': 'A bone graft, if needed after the in-person check', 'first_day': day(20),
                'first_time': '10:30', 'nights_hospital': 0, 'nights_city': 15, 'signed_name': 'Dr Kavya Desai', **kw}

    # ---- AB-10 · the plan, your yes, the pass ----------------------------------------------------------
    def test_ab_10_the_signed_plan_needs_your_yes_and_the_pass_opens_only_at_that_hospital(self):
        self.fees()
        owner, o = self.desk()
        doctor = self.member(owner, o, 'doctor', 'Kavya')
        billing = self.member(owner, o, 'billing', 'Jay')
        other_owner, o2 = self.desk('Narmada Multispeciality', 'Mumbai')
        u = self.patient()
        c = self.open_case(u)
        self.send(u, c, [o])
        q = self.quote(owner, o, self.request_of(u, o)['id'])
        self.as_user(doctor)
        self.assertEqual(self.err('select public.desk_abroad_plan_sign(%s, %s, %s)', o, q, json.dumps(self.plan())),
                         'not_chosen')
        self.as_user(u)
        self.call('select public.abroad_choose(%s)', q)
        self.as_user(billing)
        self.assertEqual(self.err('select public.desk_abroad_plan_sign(%s, %s, %s)', o, q, json.dumps(self.plan())),
                         'not_your_part')
        self.as_user(doctor)
        self.assertEqual(self.err('select public.desk_abroad_plan_sign(%s, %s, %s)', o, q,
                                  json.dumps(self.plan(first_day=day(-2)))), 'dates_past')
        pl = self.call('select public.desk_abroad_plan_sign(%s, %s, %s)', o, q, json.dumps(self.plan()))
        self.as_user(u)
        self.assertIsNone(self.call('select public.abroad_plan_answer(%s, false)', pl))
        self.assertEqual(self.err('select public.abroad_plan_answer(%s, true)', pl), 'already_answered')
        self.as_user(doctor)
        pl2 = self.call('select public.desk_abroad_plan_sign(%s, %s, %s)', o, q,
                        json.dumps(self.plan(nights_city=16)))
        self.as_user(u)
        code = self.call('select public.abroad_plan_answer(%s, true)', pl2)
        self.assertRegex(code, r'^[A-HJ-NP-Z2-9]{6}$')
        case = self.mine(u)
        self.assertEqual((case['stage'], case['agreed_plan']['code'], case['agreed_plan']['nights_city']),
                         ('going', code, 16))
        self.as_user(billing)
        p = self.call('select public.desk_abroad_pass(%s, %s)', o, code[:3].lower() + '-' + code[3:])
        self.assertEqual((p['full_name'], p['plan']['signed_name']), ('Maya Sharma', 'Dr Kavya Desai'))
        req = self.request_of(u, o)['id']
        self.as_user(doctor)
        self.assertEqual(self.call('select public.desk_abroad_request(%s, %s)', o, req)['full_name'], 'Maya Sharma')
        self.as_user(other_owner)
        self.assertEqual(self.err('select public.desk_abroad_pass(%s, %s)', o2, code), 'not_found')
        # agreed: choosing another quote isn't possible; a new plan needs her yes again, the code stays
        self.as_user(u)
        self.assertEqual(self.err('select public.abroad_choose(%s)', q), 'quote_closed')
        self.as_user(doctor)
        pl3 = self.call('select public.desk_abroad_plan_sign(%s, %s, %s)', o, q, json.dumps(self.plan(nights_city=17)))
        self.assertEqual(self.mine(u)['agreed_plan']['nights_city'], 16, 'the agreed plan holds until she says yes')
        self.as_user(u)
        self.assertEqual(self.call('select public.abroad_plan_answer(%s, true)', pl3), code)

    # ---- AB-11 · messages and who looked ----------------------------------------------------------------
    def test_ab_11_messages_with_your_case_manager_and_every_look_kept(self):
        m = self.manager('Ritika')
        u = self.patient()
        c = self.open_case(u)
        self.as_user(u)
        self.call('select public.abroad_say(%s, %s)', c, 'When are the quotes due?')
        self.as_user(m)
        self.assertEqual(self.call('select public.cm_cases()')['mine'][0]['unread'], 1)
        case = self.call('select public.cm_case(%s)', c)
        self.assertEqual((case['first_name'], case['age']), ('Maya', 35))
        self.call('select public.cm_case(%s)', c)
        self.call('select public.cm_reply(%s, %s)', c, 'By Monday. I chase them for you.')
        self.assertEqual(self.call('select public.cm_cases()')['mine'][0]['unread'], 0)
        mine = self.mine(u)
        self.assertEqual([(x['from_manager'], x['words']) for x in mine['messages']],
                         [(False, 'When are the quotes due?'), (True, 'By Monday. I chase them for you.')])
        self.assertEqual([l['who'] for l in mine['looks']], ['Your case manager'], 'two opens in 10 minutes: one look')
        self.as_user(u)
        self.call('select public.abroad_seen(%s)', c)
        self.assertIsNotNone(self.mine(u)['messages'][1]['seen_at'])
        for _ in range(29):
            self.call('select public.abroad_say(%s, %s)', c, 'One more thing')
        self.assertEqual(self.err('select public.abroad_say(%s, %s)', c, 'One too many'), 'too_many')
        self.assertEqual(self.err('select public.abroad_say(%s, %s)', c, '   '), 'field_invalid')

    # ---- AB-12 · withdraw, close, delete ------------------------------------------------------------------
    def test_ab_12_withdrawn_or_closed_the_hospital_opens_nothing_and_a_deleted_case_is_gone(self):
        owner, o = self.desk()
        u = self.patient()
        c = self.open_case(u)
        xray, path = self.file(u, c)
        self.send(u, c, [o], [xray])
        req = self.request_of(u, o)['id']
        self.as_user(u)
        self.call('select public.abroad_withdraw(%s)', req)
        self.assertEqual(self.sees(owner, path), 0)
        self.as_user(owner)
        self.assertEqual(self.err('select public.desk_abroad_request(%s, %s)', o, req), 'not_found')
        self.assertEqual(self.call('select public.desk_abroad(%s)', o)['requests'], [])
        self.as_user(u)
        self.assertEqual(self.err('select public.abroad_withdraw(%s)', req), 'request_closed')
        self.call('select public.abroad_case_close(%s)', c)
        self.assertEqual(self.mine(u)['stage'], 'closed')
        self.assertEqual(self.err('select public.abroad_file_add(%s, %s, %s, %s)', c, 'xray', 'More', path),
                         'case_closed')
        self.assertEqual(self.call('select public.abroad_case_delete(%s)', c), [path])
        self.assertIsNone(self.mine(u))
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.abroad_files'), 0)
        self.assertEqual(self.one('select count(*) from public.abroad_requests'), 0)

    # ---- AB-13 · your own sums -------------------------------------------------------------------------
    def test_ab_13_your_own_sums_and_your_case_managers_estimates_each_apart(self):
        m = self.manager('Ritika')
        u = self.patient()
        c = self.open_case(u)
        self.as_user(u)
        self.call('select public.abroad_trip_add(%s, %s, %s, %s)', c, 'stay', 'A stay near the hospital, 15 nights',
                  9000000)
        self.assertEqual(self.err('select public.abroad_trip_add(%s, %s, %s, %s)', c, 'shopping', 'Gifts', 100),
                         'field_invalid')
        self.as_user(m)
        line = self.call('select public.cm_trip_add(%s, %s, %s, %s)', c, 'flights',
                         'Newark to Ahmedabad and back, your dates, an estimate', 12000000)
        trip = self.mine(u)['trip']
        self.assertEqual([(t['what'], t['by_manager']) for t in trip], [('stay', False), ('flights', True)])
        self.as_user(u)
        self.call('select public.abroad_trip_remove(%s)', line)
        self.assertEqual(len(self.mine(u)['trip']), 1)
        # your quote from home, with the rate your bank gives
        self.as_user(u)
        self.assertEqual(self.err('select public.abroad_case_update(%s, %s)', c, json.dumps({'home_quote': 28400})),
                         'field_invalid', 'an amount needs its currency')
        self.call('select public.abroad_case_update(%s, %s)', c,
                  json.dumps({'home_quote': 28400, 'home_currency': 'usd', 'rate': 86.25}))
        case = self.mine(u)
        self.assertEqual((float(case['home_quote']), case['home_currency'], float(case['rate'])), (28400, 'USD', 86.25))
        self.assertEqual(self.err('select public.abroad_case_update(%s, %s)', c, json.dumps({'patient_id': None})),
                         'field_invalid')
        self.assertEqual(self.err('select public.abroad_case_update(%s, %s)', c, json.dumps({'from_date': 'soon'})),
                         'field_invalid')

    # ---- AB-14 · nothing for anyone else --------------------------------------------------------------
    def test_ab_14_nobody_else_reads_or_changes_a_case(self):
        owner, o = self.desk()
        u = self.patient()
        c = self.open_case(u)
        xray, path = self.file(u, c)
        stranger = self.patient('Ben')
        self.as_user(stranger)
        for sql, args in [('select public.abroad_case_update(%s, %s)', (c, '{}')),
                          ('select public.abroad_file_open(%s)', (xray,)),
                          ('select public.abroad_hospitals(%s)', (c,)),
                          ('select public.abroad_send(%s, %s, %s)', (c, [o], [])),
                          ('select public.abroad_case_delete(%s)', (c,))]:
            self.assertEqual(self.err(sql, *args), 'not_found', sql)
        self.assertEqual(self.sees(stranger, path), 0)
        self.assertEqual(self.sees(u, path), 1)
        self.as_user(u)
        self.assertEqual(self.err('select public.abroad_file_add(%s, %s, %s, %s)', c, 'xray', 'Not mine',
                                  f'{stranger}/abroad/{c}/x.pdf'), 'file_missing')
        self.assertEqual(self.err('select public.abroad_file_add(%s, %s, %s, %s)', c, 'xray', 'Again', path),
                         'already_added')
        self.as_anon()
        self.assertIsNotNone(self.denied('select public.my_abroad()'))
        self.assertIsNotNone(self.denied('select public.abroad_home_set(%s)', 'US'))

    # ---- AB-15 · it goes with the account -----------------------------------------------------------
    def test_ab_15_everything_goes_with_the_persons_account(self):
        self.fees()
        owner, o = self.desk()
        u = self.patient()
        c = self.open_case(u)
        self.file(u, c)
        self.send(u, c, [o])
        self.quote(owner, o, self.request_of(u, o)['id'])
        self.as_owner()
        self.q("delete from storage.objects where owner = %s", u)  # the daily erase empties the folder first
        self.q('delete from auth.users where id = %s', u)
        for t in ('abroad_cases', 'abroad_files', 'abroad_requests', 'abroad_quotes', 'abroad_quote_lines',
                  'abroad_homes'):
            self.assertEqual(self.one(f'select count(*) from public.{t}'), 0, t)
        self.assertEqual(self.one('select count(*) from public.abroad_desks'), 1, 'the hospital keeps its desk')
