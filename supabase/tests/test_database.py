"""Database tests: every migration, run on Supabase's own Postgres image as the real roles.

    docker run -d --name adpg -e POSTGRES_PASSWORD=postgres -p 54322:5432 supabase/postgres:17.6.1.054
    python3 -m unittest discover -s supabase/tests -v

Everything happens in one transaction that is rolled back at the end, so the database stays clean and
the tests can run again. Each test works inside its own savepoint. Set TEST_DATABASE_URL to use another
database.
"""
import json
import os
import pathlib
import unittest
import uuid

import psycopg

ROOT = pathlib.Path(__file__).resolve().parents[2]
MIGRATIONS = sorted((ROOT / 'supabase' / 'migrations').glob('*.sql'))
URL = os.environ.get('TEST_DATABASE_URL', 'postgresql://postgres:postgres@127.0.0.1:54322/postgres')
ADMIN_URL = os.environ.get('TEST_ADMIN_DATABASE_URL', 'postgresql://supabase_admin:postgres@127.0.0.1:54322/postgres')


class Db(unittest.TestCase):
    conn: psycopg.Connection

    @classmethod
    def setUpClass(cls):
        # The image ships the first Auth and Storage schemas; hosted projects get these columns from the Auth (GoTrue)
        # and Storage services' own migrations.
        with psycopg.connect(ADMIN_URL, autocommit=True) as admin:
            admin.execute('''alter table storage.buckets
                               add column if not exists public boolean default false,
                               add column if not exists file_size_limit bigint,
                               add column if not exists allowed_mime_types text[]''')
            admin.execute('alter table auth.users add column if not exists phone text unique default null')
        cls.conn = psycopg.connect(URL, autocommit=False)
        with cls.conn.cursor() as cur:
            for m in MIGRATIONS:  # applied as `postgres`, like the hosted project
                cur.execute(m.read_text())

    @classmethod
    def tearDownClass(cls):
        cls.conn.rollback()
        cls.conn.close()

    def setUp(self):
        self.cur = self.conn.cursor()
        self.cur.execute('savepoint t')

    def tearDown(self):
        self.cur.execute('rollback to savepoint t')
        self.cur.execute('reset role')
        self.cur.close()

    # ---- helpers -------------------------------------------------------------------------------
    def q(self, sql, *args):
        self.cur.execute(sql, args)
        return self.cur.fetchall() if self.cur.description else None

    def one(self, sql, *args):
        return self.q(sql, *args)[0][0]

    def as_anon(self):
        self.cur.execute('reset role')
        self.cur.execute("select set_config('request.jwt.claim.sub', '', true), set_config('request.jwt.claims', '', true)")
        self.cur.execute('set local role anon')

    def as_user(self, user_id):
        self.cur.execute('reset role')
        claims = json.dumps({'sub': str(user_id), 'role': 'authenticated'})
        self.cur.execute("select set_config('request.jwt.claim.sub', %s, true), set_config('request.jwt.claims', %s, true)",
                         (str(user_id), claims))
        self.cur.execute('set local role authenticated')

    def as_owner(self):
        self.cur.execute('reset role')

    def as_role(self, role):
        """The server's own roles (service_role: edge functions)."""
        self.cur.execute('reset role')
        self.cur.execute(f'set local role {role}')

    def denied(self, sql, *args):
        """True when the statement is refused (no privilege, RLS or a raised rule)."""
        self.cur.execute('savepoint d')
        try:
            self.cur.execute(sql, args)
        except (psycopg.errors.InsufficientPrivilege, psycopg.errors.RaiseException) as e:
            self.cur.execute('rollback to savepoint d')
            return e
        self.cur.execute('release savepoint d')
        return None

    def new_user(self):
        uid = uuid.uuid4()
        self.q("insert into auth.users (id, aud, role, email) values (%s, 'authenticated', 'authenticated', %s)",
               uid, f'{uid}@example.test')
        return uid

    def new_doctor(self, name, *, verified=True, user=None, hpr=None):
        hpr = hpr or str(uuid.uuid4().int)[:14]
        return self.one(
            'insert into public.doctors (full_name, hpr_id, verified_at, user_id) values (%s, %s, %s, %s) returning id',
            name, hpr, 'now()' if verified else None, user)

    def seen(self, doctor, ago_seconds):
        self.q("insert into public.doctor_presence (doctor_id, last_seen_at) values (%s, now() - make_interval(secs => %s))",
               doctor, ago_seconds)

    def online(self):
        return self.one('select public.doctors_online()')


class Security(Db):
    def test_ec_sec_01_every_public_table_has_row_level_security(self):
        rows = self.q("""select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
                         where n.nspname = 'public' and c.relkind in ('r', 'p') and not c.relrowsecurity""")
        self.assertEqual(rows, [], 'tables without RLS')

    def test_ec_sec_02_anon_can_only_run_the_public_count_and_app_requirements(self):
        rows = self.q("""select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                         where n.nspname in ('public', 'private')
                           and has_function_privilege('anon', p.oid, 'execute') order by 1""")
        self.assertEqual([r[0] for r in rows], [
        'app_requirements', 'doctors_online'])

    def test_ec_sec_02_signed_in_people_run_only_the_checked_functions(self):
        rows = self.q("""select p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                         where n.nspname in ('public', 'private')
                           and has_function_privilege('authenticated', p.oid, 'execute') order by 1""")
        self.assertEqual([r[0] for r in rows], [
            'abroad_case_close', 'abroad_case_delete', 'abroad_case_open', 'abroad_case_update', 'abroad_check_in',
            'abroad_choose', 'abroad_file_add', 'abroad_file_open', 'abroad_file_remove', 'abroad_followup_done',
            'abroad_home_again', 'abroad_home_set', 'abroad_hospitals', 'abroad_landed', 'abroad_may_read',
            'abroad_plan_answer', 'abroad_say', 'abroad_seen', 'abroad_send', 'abroad_share_file', 'abroad_travel_set',
            'abroad_trip_add', 'abroad_trip_remove', 'abroad_withdraw', 'add_own_medicine', 'add_reading',
            'advance_visit', 'agree_to_care', 'am_i_reviewer', 'ambulance_accept', 'ambulance_board',
            'ambulance_cancel', 'ambulance_duty', 'ambulance_hospitals', 'ambulance_job', 'ambulance_request',
            'ambulance_setup', 'ambulance_step', 'ambulance_to_er', 'ambulance_vehicle_save', 'ambulance_where',
            'anon_ask', 'anon_delete', 'anon_seen', 'answer_checkin', 'answer_parent_request', 'app_requirements',
            'attach_pro_document', 'blood_banks', 'blood_request_cancel', 'blood_request_send', 'blood_request_step',
            'blood_requests_board', 'blood_stock', 'blood_unit_add', 'blood_unit_discard', 'book_visit',
            'brief_questions', 'cancel_order', 'cancel_visit', 'care_departments', 'care_thread_close',
            'care_thread_merge', 'care_thread_name', 'check_in', 'cm_case', 'cm_cases', 'cm_landing_set', 'cm_reply',
            'cm_take', 'cm_trip_add', 'confirm_machine', 'critical_seen', 'decide_application', 'delete_question',
            'delete_reading', 'delete_record', 'delete_vaccine', 'desk_abroad', 'desk_abroad_decline',
            'desk_abroad_fit', 'desk_abroad_followup_add', 'desk_abroad_followup_remove', 'desk_abroad_invite',
            'desk_abroad_pass', 'desk_abroad_plan_sign', 'desk_abroad_quote_save', 'desk_abroad_quote_send',
            'desk_abroad_records', 'desk_abroad_request', 'desk_abroad_set', 'discover_answers', 'discover_today',
            'doctor_anon_answer', 'doctor_anon_questions', 'doctor_letters', 'doctor_page', 'doctor_patient_page',
            'doctor_public', 'doctor_reply', 'doctor_review_remind', 'doctor_reviews', 'doctor_set_messages',
            'doctor_shorts',
            'doctor_thread', 'doctor_threads',
            'doctor_tokens', 'doctor_watch', 'doctors_online', 'equipment_ask', 'equipment_board', 'equipment_cancel',
            'equipment_clean', 'equipment_item_save', 'equipment_shops', 'equipment_step', 'fam_invite', 'fam_join',
            'fam_leave', 'fam_member', 'fam_preview', 'fam_set_shares', 'fam_weekly', 'family_plan',
            'family_plan_leave', 'family_plan_set', 'file_grievance', 'find_places', 'finish_onboarding_step', 'forget',
            'her_after_mood', 'her_clear_all', 'her_log_body', 'her_log_change', 'her_log_day', 'her_lost_pregnancy',
            'her_period_ended', 'her_period_started', 'her_period_undo', 'her_set_life', 'hold_appeal',
            'homecare_agencies', 'homecare_assign', 'homecare_cancel', 'homecare_decline', 'homecare_new_code',
            'homecare_note_save', 'homecare_note_sign', 'homecare_request', 'homecare_service_save', 'homecare_setup',
            'homecare_staff_save', 'homecare_step', 'homecare_visit', 'hos_admission', 'hos_admit', 'hos_attend',
            'hos_audit_list', 'hos_bed_add', 'hos_bed_state', 'hos_bill_finalise', 'hos_bill_insurer',
            'hos_bill_line_add', 'hos_bill_line_remove', 'hos_blocker_clear', 'hos_board', 'hos_claim_paper',
            'hos_claim_save', 'hos_claim_send', 'hos_complaint_ack', 'hos_complaint_add', 'hos_complaint_answer',
            'hos_cover_set', 'hos_deposit_add', 'hos_dept_save', 'hos_discharge', 'hos_dose_add', 'hos_dose_give',
            'hos_enquiry_add', 'hos_enquiry_reply', 'hos_er_add', 'hos_er_ahead', 'hos_er_left', 'hos_er_ready',
            'hos_er_receive', 'hos_er_to_bed', 'hos_estimate_give', 'hos_estimate_save', 'hos_estimate_yes',
            'hos_expected_home', 'hos_fluid_add', 'hos_form_send', 'hos_handover_sign', 'hos_home_med_add',
            'hos_home_med_remove', 'hos_indent_add', 'hos_indent_issue', 'hos_ndps_move', 'hos_opd_doctor_remove',
            'hos_opd_doctor_save', 'hos_opd_move_ask', 'hos_opd_move_decide', 'hos_opd_move_desk',
            'hos_opd_move_withdraw', 'hos_opd_pause', 'hos_opd_step', 'hos_opd_token', 'hos_opd_work', 'hos_ot_approve',
            'hos_ot_book', 'hos_ot_case_add', 'hos_ot_case_state', 'hos_rate_save', 'hos_referral_add',
            'hos_referral_answer', 'hos_referral_places', 'hos_referral_withdraw', 'hos_reorder_approve',
            'hos_roster_set', 'hos_sample_add', 'hos_sample_critical', 'hos_sample_seen', 'hos_sample_state',
            'hos_staff_save', 'hos_stay_code', 'hos_stay_work', 'hos_store_item_add', 'hos_store_move', 'hos_study_add',
            'hos_study_report', 'hos_summary_sign', 'hos_vitals_add', 'hos_ward_save', 'hos_work', 'imaging_book',
            'imaging_booking', 'imaging_cancel', 'imaging_centres', 'imaging_form_f', 'imaging_form_f_filed',
            'imaging_form_f_save', 'imaging_form_f_sign', 'imaging_note', 'imaging_report_save', 'imaging_room_save',
            'imaging_setup', 'imaging_sign', 'imaging_slots', 'imaging_step', 'imaging_study_save', 'keep_my_account',
            'lab_accept', 'lab_assign', 'lab_cancel', 'lab_catalogue', 'lab_collect', 'lab_decline', 'lab_new_code',
            'lab_note', 'lab_on_way', 'lab_pull', 'lab_qc_add', 'lab_receive', 'lab_release', 'lab_result_save',
            'lab_send', 'lab_sign', 'lab_test_save', 'lab_tests_of', 'letter_delete', 'letter_draft', 'letter_fill',
            'letter_opened', 'letter_sign', 'log_ai_action', 'log_ai_step', 'log_dose', 'machine_results',
            'make_bridge_code', 'mark_first_home_seen', 'med_note', 'med_site', 'med_site_undo', 'meds_seen',
            'mind_check_in', 'mind_forget', 'moments_seen', 'move_visit', 'msg_doctors', 'msg_send', 'msg_thread',
            'my_abroad', 'my_ai_log', 'my_ai_usage', 'my_ambulance', 'my_anon_questions', 'my_blood_requests',
            'my_bridges', 'my_care_threads', 'my_checkin_answers', 'my_checkins', 'my_companion', 'my_criticals',
            'my_day', 'my_doctor', 'my_doctor_looks', 'my_emergency_card', 'my_fam', 'my_following', 'my_free_tokens',
            'my_gender_check',
            'my_grievances', 'my_her_more', 'my_her_space', 'my_hold', 'my_homecare', 'my_imaging',
            'my_imaging_reports', 'my_lab_orders', 'my_lab_reports', 'my_launch_state', 'my_letters', 'my_medicines',
            'my_mind', 'my_notification_choices', 'my_opd_tokens', 'my_orders', 'my_orgs', 'my_parent_requests',
            'my_parent_status', 'my_patients', 'my_people', 'my_plans', 'my_practice', 'my_practice_weeks',
            'my_prescriptions', 'my_pro_log', 'my_pro_tools', 'my_questions', 'my_records', 'my_referrals',
            'my_rentals',
            'my_short_reports', 'my_shorts', 'my_space', 'my_space_home', 'my_stays', 'my_templates', 'my_visits',
            'my_words', 'net_group_add', 'net_group_leave', 'net_group_make', 'net_group_members', 'net_group_remove',
            'net_hide', 'net_open_pair', 'net_people', 'net_read', 'net_report', 'net_send', 'net_threads_mine',
            'okay_today', 'opd_join', 'opd_leave', 'opd_move_answer', 'opd_preview', 'open_application', 'order_accept',
            'order_answer_swap', 'order_decline', 'order_hand_over', 'order_labs', 'order_new_code', 'order_offer_swap',
            'order_pharmacies', 'order_ready', 'order_send_out', 'org_cancel_invite', 'org_criticals',
            'org_h1_register', 'org_home', 'org_homecare_day', 'org_imaging_day', 'org_invite', 'org_join',
            'org_lab_order', 'org_lab_orders', 'org_lab_qc', 'org_leave', 'org_licences', 'org_money', 'org_order',
            'org_orders', 'org_remove', 'org_set_delivers', 'org_set_role', 'org_stock', 'org_team', 'pad_check_item',
            'pad_keep_allergy', 'pad_no_swap', 'pad_open', 'pad_remove_item', 'pad_repeat_last', 'pad_save_item',
            'pad_save_line', 'pad_save_rest', 'pad_sign', 'place_by_code', 'place_lookup', 'place_page', 'pro_log',
            'pro_referrals', 'pro_tool_add', 'pro_tool_entries', 'pro_tool_last_note', 'pro_tool_note',
            'pro_tool_prefs_set', 'pro_tool_set',
            'pro_tool_strike', 'quit_again',
            'quit_set',
            'record_consent', 'refer',
            'referral_accept',
            'referral_answer',
            'referral_booked', 'referral_decline', 'referral_letter', 'referral_withdraw', 'release_result', 'remember',
            'remove_bridge', 'remove_person', 'request_account_deletion', 'request_parent_consent', 'review_queue',
            'reviewer_may_read', 'running_late', 'save_ai_settings', 'save_emergency_card', 'save_med_day',
            'save_my_hours', 'save_my_practice', 'save_notification_choices', 'save_org_licence', 'save_person',
            'save_pro_application', 'save_question', 'save_record', 'save_template', 'save_vaccine', 'send_order',
            'set_ai_model', 'set_automation', 'set_basics', 'set_bookings_paused', 'set_doctor_presence',
            'set_machine_code', 'set_med_stock', 'set_mode', 'set_my_clinic_location', 'set_my_space', 'set_queue_note',
            'share_for_visit', 'short_delete', 'short_file_readable', 'short_follow', 'short_may_upload', 'short_one',
            'short_post', 'short_report', 'space_clear', 'space_log_day', 'stay_end', 'stay_form_answer', 'stay_join',
            'stay_meds_seen', 'stay_preview', 'stay_referral_answer', 'stay_shares', 'stock_approve', 'stock_move',
            'stock_remove', 'stock_save', 'stop_own_medicine', 'submit_pro_application', 'trust_bench_record',
            'trust_cds', 'trust_cds_sign', 'trust_finding_save', 'trust_findings', 'trust_grievance_ack',
            'trust_grievance_resolve', 'trust_grievances', 'trust_hold_keep', 'trust_hold_lift', 'trust_hold_place',
            'trust_holds', 'trust_incident_add', 'trust_incident_close', 'trust_incident_update', 'trust_incidents',
            'trust_log', 'trust_onboarding', 'trust_onboarding_tick', 'trust_overview', 'trust_release_approve',
            'trust_release_propose', 'trust_release_ship', 'trust_releases', 'trust_report_decide', 'trust_reports',
            'trust_short_decide', 'trust_shorts', 'trust_transparency', 'undo_ai_step', 'undo_dose', 'use_template',
            'visit_brief', 'visit_heard', 'visit_live', 'visit_plan', 'who_looked', 'withdraw_consent',
        ])

    def test_ec_sec_03_the_private_schema_is_closed(self):
        for role in ('anon', 'authenticated'):
            self.assertFalse(self.one("select has_schema_privilege(%s, 'private', 'usage')", role), role)

    def test_ec_sec_04_nobody_outside_the_server_can_write_doctors_or_presence(self):
        d = self.new_doctor('Asha Rao')
        me = self.new_user()
        for who in ('anon', 'user'):
            self.as_anon() if who == 'anon' else self.as_user(me)
            self.assertIsNotNone(self.denied("insert into public.doctors (full_name, hpr_id) values ('Fake Doc', '12345678901234')"), who)
            self.assertIsNotNone(self.denied('update public.doctors set verified_at = now()'), who)
            self.assertIsNotNone(self.denied('insert into public.doctor_presence (doctor_id) values (%s)', d), who)
            self.assertIsNotNone(self.denied('delete from public.doctor_presence'), who)

    def test_ec_sec_05_the_directory_is_not_readable_by_the_public(self):
        self.new_doctor('Asha Rao')
        self.as_anon()
        self.assertIsNotNone(self.denied('select * from public.doctors'))
        self.assertIsNotNone(self.denied('select * from public.doctor_presence'))

    def test_ec_sec_05_a_doctor_sees_only_their_own_entry(self):
        me, other = self.new_user(), self.new_user()
        mine = self.new_doctor('Asha Rao', user=me)
        self.new_doctor('Kiran Mehta', user=other)
        stranger = self.new_user()
        self.as_user(me)
        self.assertEqual([r[0] for r in self.q('select id from public.doctors')], [mine])
        self.as_user(stranger)
        self.assertEqual(self.q('select id from public.doctors'), [])

    def test_hpr_ids_must_be_14_digits(self):
        self.cur.execute('savepoint h')
        with self.assertRaises(psycopg.errors.CheckViolation):
            self.q("insert into public.doctors (full_name, hpr_id) values ('Asha Rao', '71-3254-1243-5623')")
        self.cur.execute('rollback to savepoint h')


class DoctorsOnline(Db):
    def test_nobody_online_is_zero_with_no_faces(self):
        self.as_anon()
        self.assertEqual(self.online(), {'count': 0, 'faces': []})

    def test_ec_copy_01_counts_only_verified_doctors_seen_in_the_last_two_minutes(self):
        fresh = self.new_doctor('Asha Rao')
        self.seen(fresh, 30)
        self.seen(self.new_doctor('Kiran Mehta'), 119)
        self.seen(self.new_doctor('Sunil Nair'), 121)                    # gone quiet
        self.seen(self.new_doctor('Not Checked', verified=False), 5)    # not verified
        self.new_doctor('Never Online')
        self.as_anon()
        r = self.online()
        self.assertEqual(r['count'], 2)
        self.assertEqual([f['initials'] for f in r['faces']], ['AR', 'KM'])
        self.assertEqual(r['faces'][0]['id'], str(fresh))

    def test_shows_at_most_three_faces_newest_first(self):
        for i, name in enumerate(['Dr. Asha Rao', 'Kiran Mehta', 'Sunil Nair', 'Meera Iyer', 'Vikram']):
            self.seen(self.new_doctor(name), 10 + i)
        viewer = self.new_user()
        self.as_user(viewer)
        r = self.online()
        self.assertEqual(r['count'], 5)
        self.assertEqual([f['initials'] for f in r['faces']], ['AR', 'KM', 'SN'])

    def test_initials(self):
        cases = {'Asha Rao': 'AR', 'Dr. kiran  mehta': 'KM', 'dr Sunil Kumar Nair': 'SN', 'Vikram': 'V', '  Meera   Iyer ': 'MI'}
        for name, want in cases.items():
            self.assertEqual(self.one('select private.initials(%s)', name), want, name)


class Presence(Db):
    def test_a_verified_doctor_goes_online_and_away(self):
        me = self.new_user()
        self.new_doctor('Asha Rao', user=me)
        self.as_user(me)
        self.q('select public.set_doctor_presence(true)')
        self.assertEqual(self.online()['count'], 1)
        self.q('select public.set_doctor_presence(true)')  # heartbeat: still one
        self.assertEqual(self.online()['count'], 1)
        self.q('select public.set_doctor_presence(false)')
        self.assertEqual(self.online()['count'], 0)

    def test_people_who_are_not_verified_doctors_cannot_go_online(self):
        unverified, stranger = self.new_user(), self.new_user()
        self.new_doctor('Not Checked', verified=False, user=unverified)
        for uid in (stranger, unverified):
            self.as_user(uid)
            e = self.denied('select public.set_doctor_presence(true)')
            self.assertIsNotNone(e)
            self.assertIn('Only verified doctors', str(e))
        self.as_anon()
        self.assertIsNotNone(self.denied('select public.set_doctor_presence(true)'))

    def test_a_deleted_account_unlinks_the_directory_entry(self):
        me = self.new_user()
        d = self.new_doctor('Asha Rao', user=me)
        self.seen(d, 5)
        self.q('delete from auth.users where id = %s', me)
        self.assertIsNone(self.one('select user_id from public.doctors where id = %s', d))


if __name__ == '__main__':
    unittest.main()
