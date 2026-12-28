"""Checks the live project the way the app and the public see it. Writes nothing.

    SUPABASE_ACCESS_TOKEN=<token> python3 supabase/tests/live_check.py

Uses the public URL and publishable key (as the app does) for the API checks, and the Management API
(read-only queries and Supabase's security advisor) for the database checks.
"""
import json
import os
import pathlib
import sys
import urllib.error
import urllib.request

HERE = pathlib.Path(__file__).resolve().parents[1]
REF = (HERE / 'project-ref').read_text().strip()
URL = f'https://{REF}.supabase.co'
KEY = 'sb_publishable_pGrEpGT8AXMufKOXy9HunQ_en7KRst8'  # public by design
TOKEN = os.environ.get('SUPABASE_ACCESS_TOKEN')
failures = []


def call(method, url, body=None, headers=None):
    req = urllib.request.Request(url, data=None if body is None else json.dumps(body).encode(), method=method,
                                 headers={'Content-Type': 'application/json', **(headers or {})})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read().decode()
            return r.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as e:
        raw = e.read().decode()
        try:
            return e.code, json.loads(raw)
        except ValueError:
            return e.code, raw


def public(method, path, body=None):
    return call(method, f'{URL}{path}', body, {'apikey': KEY, 'Authorization': f'Bearer {KEY}'})


def check(name, ok, detail=''):
    print(('PASS ' if ok else 'FAIL ') + name + (f'  ({detail})' if detail and not ok else ''))
    if not ok:
        failures.append(name)


status, body = public('POST', '/rest/v1/rpc/doctors_online', {})
check('anyone can ask how many verified doctors are online', status == 200 and isinstance(body, dict)
      and isinstance(body.get('count'), int) and isinstance(body.get('faces'), list), f'{status} {body}')
print(f'     live answer: {body}')
status, body = public('POST', '/rest/v1/rpc/app_requirements', {})
check('anyone can read what every app needs (the oldest safe version; a pause only while one is set)',
      status == 200 and isinstance(body, dict) and isinstance(body.get('min_version'), dict)
      and set(body) <= {'min_version', 'maintenance'}, f'{status} {body}')
print(f'     live answer: {body}')

status, body = public('GET', '/rest/v1/doctors?select=*')
check('the public cannot read the doctors directory', status in (401, 403), f'{status} {body}')
status, body = public('POST', '/rest/v1/doctors', {'full_name': 'Fake Doctor', 'hpr_id': '12345678901234'})
check('the public cannot add a doctor', status in (401, 403), f'{status} {body}')
status, body = public('GET', '/rest/v1/doctor_presence?select=*')
check('the public cannot read presence', status in (401, 403), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/set_doctor_presence', {'online': True})
check('the public cannot set presence', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/visits?select=*')
check('the public cannot read visits', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/find_places', {})
check('the public cannot search places to book', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/prescriptions?select=*')
check('the public cannot read prescriptions', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/visit_plan', {'visit_id': '00000000-0000-0000-0000-000000000000'})
check('the public cannot read a plan', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/med_doses?select=*')
check('the public cannot read anyone’s doses', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/my_medicines', {})
check('the public cannot read medicines', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/med_sites?select=*')
check('the public cannot read where anyone’s injections went', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/med_site', {'key': 'rx:00000000-0000-0000-0000-000000000000',
                                                         'site': 'belly_left'})
check('the public cannot log an injection site', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/my_companion', {})
check('the public cannot read anyone’s companion', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/moments?select=*')
check('the public cannot read anyone’s notes', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/my_her_more', {})
check('the public cannot read anyone’s her space', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/her_logs?select=*')
check('the public cannot read her logs', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/my_mind', {})
check('the public cannot read anyone’s check-ins', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/quit_plans?select=*')
check('the public cannot read quit plans', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/my_records', {})
check('the public cannot read anyone’s records', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/records?select=*')
check('the public cannot read the records table', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/my_fam', {})
check('the public cannot read anyone’s fam', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/access_log?select=*')
check('the public cannot read who looked', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/net_people', {})
check('the public cannot search the network', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/machine_results?select=*')
check('the public cannot read what machines sent', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/bridge_ingest', {'p_bridge': '00000000-0000-0000-0000-000000000000',
                                                            'p_items': []})
check('the public cannot send as a bridge', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/org_members?select=*')
check('the public cannot read a partner’s team', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/org_join', {'p_code': 'ABCDEFGH'})
check('the public cannot join a partner’s team', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/pharmacy_orders?select=*')
check('the public cannot read pharmacy orders', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/order_hand_over', {'p_order': '00000000-0000-0000-0000-000000000000',
                                                              'p_code': 'ABCDEF'})
check('the public cannot hand over an order', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/pharmacy_stock?select=*')
check('the public cannot read a pharmacy’s stock', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/org_money', {'p_org': '00000000-0000-0000-0000-000000000000'})
check('the public cannot read a pharmacy’s money', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/lab_results?select=*')
check('the public cannot read anyone’s lab results', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/org_criticals', {'p_org': '00000000-0000-0000-0000-000000000000'})
check('the public cannot read a lab’s critical values', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/imaging_bookings?select=*')
check('the public cannot read anyone’s scans', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/imaging_form_f?select=*')
check('the public cannot read a centre’s Form F', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/homecare_notes?select=*')
check('the public cannot read anyone’s home visit notes', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/homecare_agencies', {})
check('the public cannot list home care agencies', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/ambulance_requests?select=*')
check('the public cannot read anyone’s ambulance requests', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/ambulance_request', {'p_lat': 23.03, 'p_lng': 72.53})
check('the public cannot ask for an ambulance without an account', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/equipment_rentals?select=*')
check('the public cannot read anyone’s equipment rentals', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/equipment_shops', {})
check('the public cannot list rental shops without an account', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/hos_admissions?select=*')
check('the public cannot read any hospital’s admissions', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/hos_board', {'p_org': '00000000-0000-0000-0000-000000000000'})
check('the public cannot open a hospital’s board', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/grievances?select=*')
check('the public cannot read anyone’s grievances', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/trust_overview', {})
check('the public cannot open the trust console', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/hos_work', {'p_org': '00000000-0000-0000-0000-000000000000'})
check('the public cannot read a hospital’s day', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/stay_preview', {'p_code': 'ABCDEFGH'})
check('the public cannot look up a hospital stay by its code', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/hos_stay_links?select=*')
check('the public cannot read who linked a hospital stay', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/opd_preview', {'p_code': 'ABCDEF'})
check('the public cannot look up an OPD token by its slip code', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/hos_opd_tokens?select=*')
check('the public cannot read a hospital’s OPD tokens', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/hos_er_ahead', {'p_org': '00000000-0000-0000-0000-000000000000'})
check('the public cannot see ambulances coming to an ER', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/ambulance_to_er', {'p_request': '00000000-0000-0000-0000-000000000000',
                      'p_hospital': '00000000-0000-0000-0000-000000000000', 'p_note': 'test', 'p_age': 40,
                      'p_minutes': 10})
check('the public cannot tell an ER an ambulance is coming', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/place_lookup', {'p_code': 'RAOC7K'})
check('the public cannot look up a place by its desk code', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/save_question', {'p_doctor': '00000000-0000-0000-0000-000000000000',
                      'p_text': 'test question', 'p_person': None})
check('the public cannot save a question for a doctor', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/visit_questions?select=*')
check('the public cannot read anyone’s questions for their doctor', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/msg_send', {'p_doctor': '00000000-0000-0000-0000-000000000000',
                      'p_text': 'test message', 'p_person': None})
check('the public cannot message a doctor', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/patient_messages?select=*')
check('the public cannot read anyone’s messages with their doctor', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/set_queue_note', {'note': 'emergency'})
check('the public cannot tell anyone waiting that a doctor stepped out', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/fam_weekly', {})
check('the public cannot read anyone’s fam week', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/subscriptions?select=*')
status2, body2 = public('GET', '/rest/v1/ai_usage?select=*')
check('the public cannot read anyone’s plan or AI use', status in (401, 403, 404) and status2 in (401, 403, 404),
      f'{status} {body} {status2} {body2}')
status, body = public('POST', '/rest/v1/rpc/ai_allowance', {'uid': '00000000-0000-0000-0000-000000000000',
                      'mode': 'chat'})
status2, body2 = public('POST', '/rest/v1/rpc/my_ai_usage', {})
check('the public cannot give anyone the assistant or read its limits', status in (401, 403, 404)
      and status2 in (401, 403, 404), f'{status} {body} {status2} {body2}')
status, body = public('GET', '/rest/v1/subscription_members?select=*')
status2, body2 = public('POST', '/rest/v1/rpc/family_plan', {})
status3, body3 = public('POST', '/rest/v1/rpc/ai_credit_topup', {'uid': '00000000-0000-0000-0000-000000000000',
                        'paid_paise': 100000, 'ref': 'live_check'})
check('the public cannot read a Family plan, add credit or see whose pool is whose',
      status in (401, 403, 404) and status2 in (401, 403, 404) and status3 in (401, 403, 404),
      f'{status} {body} {status2} {body2} {status3} {body3}')
status, body = public('GET', '/rest/v1/anon_questions?select=*')
check('the public cannot read anyone’s anonymous questions', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/anon_ask',
                      {'p_via': 'discover', 'p_topic': 'Skin', 'p_text': 'Is acne normal before exams?'})
check('the public cannot ask a doctor anonymously', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/doctor_letters?select=*')
check('the public cannot read anyone’s letters from their doctor', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/doctor_patient_page', {'p_key': 'x'})
check('the public cannot open a patient’s page or see who looked', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/blood_units?select=*')
check('the public cannot read a blood centre’s bags', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/blood_banks', {})
check('the public cannot list blood centres’ stock without an account', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/abroad_cases?select=*')
status2, body2 = public('GET', '/rest/v1/abroad_quotes?select=*')
check('the public cannot read anyone’s case from abroad or a hospital’s quote',
      status in (401, 403, 404) and status2 in (401, 403, 404), f'{status} {body} {status2} {body2}')
status, body = public('POST', '/rest/v1/rpc/desk_abroad_pass', {'p_org': '00000000-0000-0000-0000-000000000000',
                                                                'p_code': 'ABCDEF'})
check('the public cannot look up a care pass at a hospital’s desk', status in (401, 403, 404), f'{status} {body}')
statuses = [public('GET', f'/rest/v1/{t}?select=*')[0]
            for t in ('abroad_travel', 'abroad_invitations', 'abroad_checkins', 'abroad_fit', 'abroad_records')]
check('the public cannot read anyone’s trip, papers, check-ins or records for home',
      all(s in (401, 403, 404) for s in statuses), f'{statuses}')
status, body = public('POST', '/rest/v1/rpc/abroad_check_in', {'p_case': '00000000-0000-0000-0000-000000000000',
                                                               'p_okay': True, 'p_words': None})
check('the public cannot check in for anyone abroad', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/my_ai_log', {})
check('the public reads no one’s agent log', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/undo_ai_step', {'action_id': '00000000-0000-0000-0000-000000000000'})
check('the public undoes no one’s step', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/my_care_threads', {})
check('the public reads no one’s care threads', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/care_threads?select=*')
check('the public cannot read care_threads', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/discover_today', {})
check('the public reads no one’s shorts', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/short_post', {'p_topic': 'Skin', 'p_title': 'x', 'p_captions': 'x',
                                                          'p_video_path': 'x', 'p_duration_s': 30})
check('the public posts no short', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/pro_tool_entries', {'p_key': 'x', 'p_tool': 'S7'})
check('the public reads no doctor’s tool records', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/doctor_review_remind', {'p_key': 'x', 'p_text': 'Hello'})
check('the public sends no review reminder', status in (401, 403, 404), f'{status} {body}')
status, body = public('POST', '/rest/v1/rpc/pro_tool_note', {'p_key': 'x', 'p_tool': 'S8', 'p_text': 'Hello'})
check('the public writes to nobody from a tool', status in (401, 403, 404), f'{status} {body}')
status, body = public('GET', '/rest/v1/pro_tool_notes?select=*')
check('the public cannot read pro_tool_notes', status in (401, 403, 404), f'{status} {body}')
for table in ('net_messages', 'referrals'):
    status, body = public('GET', f'/rest/v1/{table}?select=*')
    check(f'the public cannot read {table}', status in (401, 403, 404), f'{status} {body}')

if TOKEN:
    def query(sql):
        return call('POST', f'https://api.supabase.com/v1/projects/{REF}/database/query', {'query': sql},
                    {'Authorization': f'Bearer {TOKEN}'})

    status, rows = query("""select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
                            where n.nspname = 'public' and c.relkind in ('r','p') and not c.relrowsecurity""")
    check('every public table has row-level security', status in (200, 201) and rows == [], f'{status} {rows}')
    status, rows = query("""select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                            where n.nspname in ('public','private')
                              and has_function_privilege('anon', p.oid, 'execute') order by 1""")
    check('the public can run only doctors_online and app_requirements', status in (200, 201)
          and [r['proname'] for r in rows] == ['app_requirements', 'doctors_online'],
          f'{status} {rows}')
    status, rows = query("""begin;
                            create table public.zz_rls_probe (id int);
                            select relrowsecurity as rls from pg_class where oid = 'public.zz_rls_probe'::regclass;
                            rollback;""")
    check('new tables still get row-level security automatically', status in (200, 201) and rows and rows[-1].get('rls') is True,
          f'{status} {rows}')
    status, rows = query("select schedule from cron.job where jobname = 'sweep-unset-accounts'")
    check('accounts nobody set up are swept every hour (G6)', status in (200, 201) and rows == [{'schedule': '23 * * * *'}],
          f'{status} {rows}')
    status, rows = query("""select has_function_privilege('authenticated', 'private.sweep_unset_accounts()', 'execute')
                                   or has_function_privilege('anon', 'private.sweep_unset_accounts()', 'execute') as can""")
    check('nobody signed in or signed out can run the sweep', status in (200, 201) and rows == [{'can': False}],
          f'{status} {rows}')
    status, rows = query("select schedule from cron.job where jobname = 'purge-closed-accounts'")
    check('what someone gave to sign up is erased 180 days after their account goes (RK-04)',
          status in (200, 201) and rows == [{'schedule': '41 1 * * *'}], f'{status} {rows}')
    status, rows = query("""select has_table_privilege('authenticated', 'private.closed_accounts', 'select')
                                   or has_table_privilege('anon', 'private.closed_accounts', 'select') as can""")
    check('nobody signed in or signed out reads a closed account (RK-03)', status in (200, 201) and rows == [{'can': False}],
          f'{status} {rows}')
    status, rows = query('select version from supabase_migrations.schema_migrations order by 1')
    local = sorted(p.stem.partition('_')[0] for p in (HERE / 'migrations').glob('*.sql'))
    check('every migration in the repo is applied', status in (200, 201) and [r['version'] for r in rows] == local, f'{rows}')
    status, auth = call('GET', f'https://api.supabase.com/v1/projects/{REF}/config/auth', None, {'Authorization': f'Bearer {TOKEN}'})
    check('sign-in methods are only the decided ones (no email, no anonymous accounts)', status == 200
          and auth.get('external_email_enabled') is False and auth.get('external_anonymous_users_enabled') is False, f'{status}')
    status, adv = call('GET', f'https://api.supabase.com/v1/projects/{REF}/advisors/security', None,
                       {'Authorization': f'Bearer {TOKEN}'})
    lints = (adv or {}).get('lints', []) if isinstance(adv, dict) else []
    errors = [l for l in lints if l.get('level') == 'ERROR']
    check("Supabase's security advisor finds no errors", status == 200 and not errors, f'{status} {errors or adv}')
    for l in lints:
        print(f"     advisor {l.get('level')}: {l.get('title')} — {l.get('detail', '')[:160]}")
else:
    print('skip database checks: set SUPABASE_ACCESS_TOKEN')

sys.exit(1 if failures else 0)
