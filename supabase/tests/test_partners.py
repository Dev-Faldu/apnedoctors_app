"""The Partners app's core (deep 14: PT1, PT2, PT3, Q1, Q2, L1; PN-01 … PN-10): an organisation made from an approved
application, a team invited by phone with one role each, each role seeing only its own part, and licences kept with
their expiry. Everything goes with the owner's account.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json

from test_book import BookHelpers

ALPHABET = set('ABCDEFGHJKLMNPQRSTUVWXYZ23456789')


def ist_today():
    return (datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(hours=5, minutes=30)).date()


class Partners(BookHelpers):
    phones_used = 0

    # ---- helpers -------------------------------------------------------------------------------
    def phone(self):
        Partners.phones_used += 1
        return '9198765' + str(10000 + Partners.phones_used)

    def person(self, first='Rakesh', phone=None):
        u = self.new_user(phone or self.phone())
        self.basics(u, *self.years_ago(35), first=first)
        return u

    def phone_of(self, u):
        self.as_owner()
        return self.one('select phone from auth.users where id = %s', u)

    def apply(self, kind='pharmacy', details=None, status='approved', owner=None):
        u = owner or self.person()
        self.as_owner()
        details = details or {'store_name': 'Shree Medical', 'city': 'Ahmedabad', 'drug_licence_20': 'GJ-AHD-20B-1182',
                              'drug_licence_21': 'GJ-AHD-21B-1182', 'pharmacist_registration': 'GPC 44102',
                              'gstin': '24ABCDE1234F1Z5'}
        self.q("insert into public.pro_applications (user_id, kind, details, status) values (%s, %s, %s, %s)",
               u, kind, json.dumps(details), status)
        if status == 'approved':
            self.q("insert into public.user_roles (user_id, role) values (%s, %s) on conflict do nothing", u, kind)
        return u

    def orgs(self, u):
        self.as_user(u)
        return self.call('select public.my_orgs()')

    def org(self, u):
        return self.orgs(u)[0]['id']

    def invite(self, owner, o, phone, name='Suresh', role='delivery'):
        self.as_user(owner)
        return self.call('select public.org_invite(%s, %s, %s, %s)', o, phone, name, role)

    def join(self, u, code):
        self.as_user(u)
        return self.call('select public.org_join(%s)', code)

    def err(self, sql, *args):
        e = self.error(sql, *args)
        return e[0] if e else None

    def member(self, owner, o, role='counter', first='Meena'):
        u = self.person(first)
        self.join(u, self.invite(owner, o, self.phone_of(u)[2:], first, role)['code'])
        return u

    # ---- tests ---------------------------------------------------------------------------------
    def test_pn_01_an_approved_partner_gets_its_organisation_with_its_licences(self):
        u = self.apply()
        orgs = self.orgs(u)
        self.assertEqual([(o['kind'], o['name'], o['city'], o['role'], o['paused']) for o in orgs],
                         [('pharmacy', 'Shree Medical', 'Ahmedabad', 'owner', False)])
        self.as_user(u)
        lic = self.call('select public.org_licences(%s)', orgs[0]['id'])['licences']
        self.assertEqual({l['licence']: (l['number'], l['state']) for l in lic},
                         {'drug_licence_20': ('GJ-AHD-20B-1182', 'no_date'),
                          'drug_licence_21': ('GJ-AHD-21B-1182', 'no_date'),
                          'pharmacist_registration': ('GPC 44102', 'no_date'),
                          'gstin': ('24ABCDE1234F1Z5', 'no_date')})
        team = self.call('select public.org_team(%s)', orgs[0]['id'])
        self.assertEqual([(m['name'], m['role'], m['me']) for m in team['members']], [('Rakesh Sharma', 'owner', True)])
        self.assertEqual(team['roles'], ['owner', 'pharmacist', 'counter', 'delivery'])
        # waiting, or a doctor: no organisation
        self.assertEqual(self.orgs(self.apply(status='submitted')), [])
        doc = self.apply('doctor', {'full_name': 'Asha Rao'})
        self.assertEqual(self.orgs(doc), [])

    def test_pn_02_approval_by_a_person_makes_it_once(self):
        u = self.apply(status='checking')
        self.as_owner()
        self.q("update public.pro_applications set status = 'approved' where user_id = %s", u)
        self.q("update public.pro_applications set status = 'approved' where user_id = %s", u)
        self.assertEqual(len(self.orgs(u)), 1)

    def test_pn_03_invite_by_phone_with_one_role_and_a_code_for_that_number(self):
        u = self.apply()
        o = self.org(u)
        inv = self.invite(u, o, '+91 98765 43210', 'Suresh', 'delivery')
        self.assertEqual(len(inv['code']), 8)
        self.assertTrue(set(inv['code']) <= ALPHABET)
        self.as_user(u)
        self.assertEqual(self.call('select public.org_team(%s)', o)['invites'][0]['phone'], '+91 98••• ••210')
        # the same number again replaces its waiting invite
        again = self.invite(u, o, '098765 43210', 'Suresh', 'counter')
        team = self.call('select public.org_team(%s)', o)
        self.assertEqual([(i['code'], i['role']) for i in team['invites']], [(again['code'], 'counter')])
        for phone, name, role, word in [('12345', 'X', 'counter', 'phone_invalid'),
                                        ('9876543211', ' ', 'counter', 'name_needed'),
                                        ('9876543211', 'X', 'owner', 'role_unknown'),
                                        ('9876543211', 'X', 'pathologist', 'role_unknown')]:
            self.assertEqual(self.err('select public.org_invite(%s, %s, %s, %s)', o, phone, name, role), word)

    def test_pn_04_the_code_works_only_from_its_own_number_once_any_case(self):
        u = self.apply()
        o = self.org(u)
        suresh = self.person('Suresh')
        stranger = self.person('Raj')
        code = self.invite(u, o, self.phone_of(suresh)[2:], 'Suresh', 'delivery')['code']
        self.as_user(stranger)
        self.assertEqual(self.err('select public.org_join(%s)', code), 'code_other_phone')
        joined = self.join(suresh, code[:4].lower() + '-' + code[4:])
        self.assertEqual((joined['name'], joined['role']), ('Shree Medical', 'delivery'))
        self.assertEqual(self.orgs(suresh)[0]['role'], 'delivery')
        self.as_user(suresh)
        self.assertEqual(self.err('select public.org_join(%s)', code), 'code_used')
        self.assertEqual(self.err('select public.org_join(%s)', 'ZZZZZZZZ'), 'code_wrong')
        # cancelled and expired
        mona = self.person('Mona')
        inv = self.invite(u, o, self.phone_of(mona)[2:], 'Mona')
        self.as_user(u)
        self.call('select public.org_cancel_invite(%s)', inv['id'])
        self.as_user(mona)
        self.assertEqual(self.err('select public.org_join(%s)', inv['code']), 'code_wrong')
        inv = self.invite(u, o, self.phone_of(mona)[2:], 'Mona')
        self.as_owner()
        self.q("update public.org_invites set expires_at = now() - interval '1 minute' where id = %s", inv['id'])
        self.as_user(mona)
        self.assertEqual(self.err('select public.org_join(%s)', inv['code']), 'code_expired')
        # only the owner invites, and someone already on the team can't be invited again
        self.as_user(suresh)
        self.assertEqual(self.err('select public.org_invite(%s, %s, %s, %s)', o, self.phone_of(suresh), 'S', 'counter'),
                         'owner_only')
        self.as_user(u)
        self.assertEqual(self.err('select public.org_invite(%s, %s, %s, %s)', o, self.phone_of(suresh), 'S', 'counter'),
                         'already_in_team')

    def test_pn_05_each_role_sees_only_its_own_part(self):
        u = self.apply()
        o = self.org(u)
        rider = self.member(u, o, 'delivery', 'Suresh')
        pharmacist = self.member(u, o, 'pharmacist', 'Nisha')
        outsider = self.person('Raj')
        self.as_user(rider)
        self.assertEqual(self.err('select public.org_licences(%s)', o), 'not_your_part')
        self.assertIsNone(self.call('select public.org_home(%s)', o)['licences'])
        team = self.call('select public.org_team(%s)', o)
        self.assertIsNone(team['invites'])
        self.assertEqual([m['user'] is None for m in team['members'] if not m['me']], [True, True])
        for sql, args in [('select public.org_invite(%s, %s, %s, %s)', (o, '9876500000', 'X', 'counter')),
                          ('select public.org_set_role(%s, %s, %s)', (o, pharmacist, 'counter')),
                          ('select public.org_remove(%s, %s)', (o, pharmacist)),
                          ('select public.save_org_licence(%s, %s, %s, %s)', (o, 'gstin', '24ABCDE1234F1Z5', None))]:
            self.assertEqual(self.err(sql, *args), 'owner_only')
        self.as_user(pharmacist)
        self.assertEqual(len(self.call('select public.org_licences(%s)', o)['licences']), 4)
        self.as_user(outsider)
        for sql in ['select public.org_home(%s)', 'select public.org_team(%s)', 'select public.org_licences(%s)']:
            self.assertEqual(self.err(sql, o), 'not_in_org')
        # the tables themselves are closed to everyone signed in
        for t in ['orgs', 'org_members', 'org_invites', 'org_licences']:
            self.assertTrue(self.denied(f'select * from public.{t}'))

    def test_pn_06_licences_remind_at_90_30_7_and_a_lapsed_one_pauses_new_orders(self):
        u = self.apply()
        o = self.org(u)
        t = ist_today()

        def state(licence):
            self.as_user(u)
            got = self.call('select public.org_licences(%s)', o)
            return got['paused'], {l['licence']: (l['state'], l['days_left']) for l in got['licences']}[licence]

        self.as_user(u)
        for days, want in [(200, 'ok'), (80, 'due90'), (25, 'due30'), (5, 'due7')]:
            self.call('select public.save_org_licence(%s, %s, %s, %s)', o, 'drug_licence_20', 'GJ-AHD-20B-1182',
                      t + datetime.timedelta(days=days))
            self.assertEqual(state('drug_licence_20'), (False, (want, days)))
        # an optional one lapsing doesn't pause; a required one does, until it's renewed
        self.call('select public.save_org_licence(%s, %s, %s, %s)', o, 'gstin', '24ABCDE1234F1Z5',
                  t - datetime.timedelta(days=1))
        self.assertEqual(state('gstin'), (False, ('lapsed', -1)))
        self.call('select public.save_org_licence(%s, %s, %s, %s)', o, 'drug_licence_21', 'GJ-AHD-21B-1182',
                  t - datetime.timedelta(days=3))
        self.assertEqual(state('drug_licence_21'), (True, ('lapsed', -3)))
        self.assertTrue(self.orgs(u)[0]['paused'])
        self.as_user(u)
        home = self.call('select public.org_home(%s)', o)
        self.assertTrue(home['paused'])
        self.assertIn('drug_licence_21', [l['licence'] for l in home['licences']])
        self.call('select public.save_org_licence(%s, %s, %s, %s)', o, 'drug_licence_21', 'GJ-AHD-21B-1182',
                  t + datetime.timedelta(days=365 * 5))
        self.assertEqual(state('drug_licence_21'), (False, ('ok', 365 * 5)))
        for licence, number, until, word in [('nabl', 'X-123', None, 'licence_unknown'),
                                             ('gstin', 'no!', None, 'number_invalid'),
                                             ('gstin', '24ABCDE1234F1Z5', t - datetime.timedelta(days=4000),
                                              'date_invalid')]:
            self.assertEqual(self.err('select public.save_org_licence(%s, %s, %s, %s)', o, licence, number, until), word)

    def test_pn_07_taken_off_the_team_stops_at_once_the_owner_stays(self):
        u = self.apply()
        o = self.org(u)
        nisha = self.member(u, o, 'counter', 'Nisha')
        self.as_user(u)
        self.call('select public.org_set_role(%s, %s, %s)', o, nisha, 'pharmacist')
        self.assertEqual(self.orgs(nisha)[0]['role'], 'pharmacist')
        self.as_user(u)
        self.assertEqual(self.err('select public.org_set_role(%s, %s, %s)', o, nisha, 'owner'), 'role_unknown')
        self.assertEqual(self.err('select public.org_remove(%s, %s)', o, u), 'owner_stays')
        self.assertEqual(self.err('select public.org_leave(%s)', o), 'owner_stays')
        self.call('select public.org_remove(%s, %s)', o, nisha)
        self.as_user(nisha)
        self.assertEqual(self.err('select public.org_home(%s)', o), 'not_in_org')
        self.assertEqual(self.orgs(nisha), [])
        # someone may leave on their own
        mona = self.member(u, o, 'delivery', 'Mona')
        self.as_user(mona)
        self.call('select public.org_leave(%s)', o)
        self.assertEqual(self.orgs(mona), [])

    def test_pn_08_one_person_can_run_several_each_kept_apart(self):
        u = self.apply()
        self.apply('lab', {'lab_name': 'Pathcare Labs', 'licence': 'CE-GJ-1192', 'nabl_number': 'MC-4411'}, owner=u)
        orgs = self.orgs(u)
        self.assertEqual(sorted((o['kind'], o['name']) for o in orgs),
                         [('lab', 'Pathcare Labs'), ('pharmacy', 'Shree Medical')])
        lab = [o['id'] for o in orgs if o['kind'] == 'lab'][0]
        self.as_user(u)
        self.assertEqual(self.call('select public.org_team(%s)', lab)['roles'],
                         ['owner', 'pathologist', 'technician', 'collector', 'counter'])
        self.assertEqual(self.err('select public.org_invite(%s, %s, %s, %s)', lab, '9876500001', 'X', 'delivery'),
                         'role_unknown')
        # an account on hold sees none of them
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", u)
        self.assertEqual(self.orgs(u), [])
        self.as_user(u)
        self.assertEqual(self.err('select public.org_home(%s)', lab), 'not_in_org')

    def test_pn_09_everything_goes_with_the_owner_s_account(self):
        u = self.apply()
        o = self.org(u)
        nisha = self.member(u, o)
        self.invite(u, o, '9876511111', 'Mona')
        self.as_owner()
        self.q('delete from auth.users where id = %s', nisha)
        self.assertEqual(self.one('select count(*) from public.org_members where org_id = %s', o), 1)
        self.q('delete from public.pro_applications where user_id = %s', u)
        self.q('delete from auth.users where id = %s', u)
        for t in ['orgs', 'org_members', 'org_invites', 'org_licences']:
            col = 'id' if t == 'orgs' else 'org_id'
            self.assertEqual(self.one(f'select count(*) from public.{t} where {col} = %s', o), 0, t)

    def test_pn_10_every_kind_applies_with_its_own_licences(self):
        u = self.person('Imran')
        self.as_user(u)
        self.call('select public.save_pro_application(%s, %s)', 'ambulance',
                  json.dumps({'service_name': 'Lifeline 24', 'vehicle_registration': 'GJ 01 AB 1234'}))
        self.assertEqual(self.err('select public.save_pro_application(%s, %s)', 'ambulance',
                                  json.dumps({'vehicle_registration': 'not a plate'})), 'field_invalid')
        self.assertEqual(self.err('select public.save_pro_application(%s, %s)', 'dentist', '{}'), 'kind_unknown')
        self.as_owner()
        self.q("update public.pro_applications set status = 'approved' where user_id = %s", u)
        o = self.orgs(u)[0]
        self.assertEqual((o['kind'], o['name']), ('ambulance', 'Lifeline 24'))
        self.as_user(u)
        self.assertEqual([(l['licence'], l['number']) for l in self.call('select public.org_licences(%s)', o['id'])
                          ['licences']], [('vehicle_registration', 'GJ 01 AB 1234')])
