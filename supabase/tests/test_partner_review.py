"""Doctors become real (docs/product/specs/pro.md, PR-23–PR-38): reviewers check applications, decisions are logged,
an approved doctor joins the verified directory and can go online.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import json
import unittest

from test_getting_in import DOCTOR, GettingIn, Pro


class PartnerReview(GettingIn):
    # the partner sign-up helpers, without running its tests again
    upload = Pro.upload
    draft = Pro.draft
    with_documents = Pro.with_documents

    def reviewer(self):
        r = self.adult()
        self.as_owner()
        self.q('insert into private.reviewers (user_id) values (%s)', r)
        return r

    def sent(self, details=DOCTOR, kind='doctor'):
        u = self.adult()
        app = self.draft(u, kind=kind, details=details)
        self.with_documents(u, app)
        self.as_user(u)
        self.call('select public.submit_pro_application(%s)', app)
        return u, app

    def status(self, app):
        self.as_owner()
        return self.q('select status, claimed_by from public.pro_applications where id = %s', app)[0]

    def log(self, app):
        self.as_owner()
        return [r[0] for r in self.q('select action from private.review_log where application_id = %s order by id', app)]

    def count_online(self):
        self.as_anon()
        return self.call('select public.doctors_online()')['count']

    def test_pr_23_only_reviewers_review(self):
        u, app = self.sent()
        stranger = self.adult()
        self.as_user(stranger)
        self.assertFalse(self.call('select public.am_i_reviewer()'))
        for sql in ('select public.review_queue()', f"select public.open_application('{app}')",
                    f"select public.decide_application('{app}', 'approved')"):
            self.as_user(stranger)
            self.assertEqual(self.error(sql)[0], 'not_a_reviewer', sql)
        r = self.reviewer()
        self.as_user(r)
        self.assertTrue(self.call('select public.am_i_reviewer()'))
        # nobody makes themselves a reviewer
        self.as_user(stranger)
        self.assertIsNotNone(self.denied('insert into private.reviewers (user_id) values (%s)', stranger))

    def test_pr_24_the_queue_holds_only_applications_waiting_oldest_first(self):
        r = self.reviewer()
        first_u, first = self.sent()
        _, second = self.sent(details={**DOCTOR, 'registration_number': 'G-99999'})
        drafted = self.adult()
        self.draft(drafted, details={**DOCTOR, 'registration_number': 'G-55555'})
        self.as_owner()
        self.q("update public.pro_applications set submitted_at = now() - interval '2 days' where id = %s", first)
        self.as_user(r)
        q = self.call('select public.review_queue()')
        self.assertEqual([a['id'] for a in q], [str(first), str(second)])
        self.assertEqual((q[0]['kind'], q[0]['title'], q[0]['checking'], q[0]['own']), ('doctor', 'Asha Rao', None, False))

    def test_pr_25_opening_moves_it_to_checking_once_and_logs_it(self):
        r = self.reviewer()
        u, app = self.sent()
        self.as_user(r)
        got = self.call('select public.open_application(%s)', app)
        self.assertEqual((got['status'], got['details']['council'], got['registration_taken']),
                         ('checking', 'Gujarat Medical Council', False))
        self.assertEqual(sorted(d['kind'] for d in got['documents']), ['certificate', 'degree', 'government_id', 'selfie'])
        self.assertEqual(self.status(app), ('checking', r))
        self.as_user(r)
        self.call('select public.open_application(%s)', app)
        self.assertEqual(self.log(app), ['opened'])
        # the applicant sees it being checked
        self.as_user(u)
        self.assertEqual(self.call('select public.my_launch_state()')['pro_application']['status'], 'checking')

    def test_pr_26_someone_else_checking_shows_and_opening_takes_it_over(self):
        a, b = self.reviewer(), self.reviewer()
        _, app = self.sent()
        self.as_user(a)
        self.call('select public.open_application(%s)', app)
        self.as_user(b)
        self.assertEqual(self.call('select public.review_queue()')[0]['checking'], 'someone')
        self.as_user(b)
        self.call('select public.open_application(%s)', app)
        self.assertEqual(self.status(app)[1], b)
        self.assertEqual(self.log(app), ['opened', 'opened'])

    def test_pr_27_a_reviewer_never_checks_their_own_application(self):
        r = self.reviewer()
        app = self.draft(r)
        self.with_documents(r, app)
        self.as_user(r)
        self.call('select public.submit_pro_application(%s)', app)
        self.as_user(r)
        self.assertTrue(self.call('select public.review_queue()')[0]['own'])
        self.as_user(r)
        self.assertEqual(self.error('select public.open_application(%s)', app)[0], 'own_application')
        self.as_user(r)
        self.assertEqual(self.error("select public.decide_application(%s, 'approved')", app)[0], 'own_application')

    def test_pr_28_documents_only_for_reviewers_only_while_waiting(self):
        r = self.reviewer()
        u, app = self.sent()
        drafted = self.adult()
        draft = self.draft(drafted, details={**DOCTOR, 'registration_number': 'G-55555'})
        self.with_documents(drafted, draft)
        stranger = self.adult()
        sent_path, draft_path = f'{u}/certificate.pdf', f'{drafted}/certificate.pdf'
        sql = "select count(*) from storage.objects where bucket_id = 'pro-docs' and name = %s"
        self.as_user(r)
        self.assertEqual(self.one(sql, sent_path), 1)
        self.assertEqual(self.one(sql, draft_path), 0)
        self.as_user(stranger)
        self.assertEqual(self.one(sql, sent_path), 0)
        # decided: no longer readable by reviewers
        self.as_user(r)
        self.call("select public.decide_application(%s, 'approved')", app)
        self.as_user(r)
        self.assertEqual(self.one(sql, sent_path), 0)

    def test_pr_29_approving_a_doctor_verifies_them_and_they_can_go_online(self):
        r = self.reviewer()
        u, app = self.sent()
        self.as_user(r)
        self.call('select public.open_application(%s)', app)
        self.as_user(r)
        self.assertEqual(self.call("select public.decide_application(%s, 'approved')", app)['status'], 'approved')
        self.as_owner()
        row = self.q('select full_name, council, registration_number, speciality, hpr_id, verified_at is not null '
                     'from public.doctors where user_id = %s', u)
        self.assertEqual(row, [('Asha Rao', 'Gujarat Medical Council', 'G-12345', 'General medicine', None, True)])
        self.as_user(u)
        s = self.call('select public.my_launch_state()')
        self.assertEqual((s['roles'], s['pro_application']['status']), (['doctor'], 'approved'))
        self.assertEqual(self.count_online(), 0)
        self.as_user(u)
        self.q('select public.set_doctor_presence(true)')
        self.assertEqual(self.count_online(), 1)
        self.as_user(u)
        me = self.call('select public.my_doctor()')
        self.assertEqual((me['full_name'], me['online']), ('Asha Rao', True))

    def test_pr_30_the_same_registration_is_never_verified_twice(self):
        r = self.reviewer()
        _, first = self.sent()
        _, copy = self.sent(details={**DOCTOR, 'full_name': 'Someone Else', 'council': 'gujarat medical council',
                                     'registration_number': 'G 12345'})
        self.as_user(r)
        self.call("select public.decide_application(%s, 'approved')", first)
        self.as_user(r)
        self.assertTrue(self.call('select public.open_application(%s)', copy)['registration_taken'])
        self.as_user(r)
        self.assertEqual(self.error("select public.decide_application(%s, 'approved')", copy)[0], 'registration_taken')
        self.assertEqual(self.status(copy)[0], 'checking')

    def test_pr_31_asking_for_changes_names_what_and_why(self):
        r = self.reviewer()
        u, app = self.sent()
        self.as_user(r)
        self.assertEqual(self.error("select public.decide_application(%s, 'needs_changes', 'Fix it')", app)[0],
                         'fix_fields_needed')
        self.as_user(r)
        self.assertEqual(self.error("select public.decide_application(%s, 'needs_changes', 'Fix', array['salary'])", app)[0],
                         'fix_field_unknown')
        self.as_user(r)
        self.assertEqual(self.error("select public.decide_application(%s, 'needs_changes', '  ', array['selfie'])", app)[0],
                         'reason_needed')
        self.as_user(r)
        self.call("select public.decide_application(%s, 'needs_changes', 'The selfie is too dark.', array['selfie', 'council'])", app)
        self.as_user(u)
        p = self.call('select public.my_launch_state()')['pro_application']
        self.assertEqual((p['status'], p['reason'], p['fix_fields']), ('needs_changes', 'The selfie is too dark.', ['selfie', 'council']))

    def test_pr_32_not_approved_always_says_why_in_500_letters_or_fewer(self):
        r = self.reviewer()
        u, app = self.sent()
        self.as_user(r)
        self.assertEqual(self.error("select public.decide_application(%s, 'rejected')", app)[0], 'reason_needed')
        self.as_user(r)
        self.assertEqual(self.error("select public.decide_application(%s, 'rejected', %s)", app, 'x' * 501)[0],
                         'reason_too_long')
        self.as_user(r)
        self.call("select public.decide_application(%s, 'rejected', 'The council has no record of this number.')", app)
        self.as_user(u)
        self.assertEqual(self.call('select public.my_launch_state()')['pro_application']['status'], 'rejected')
        self.as_owner()
        self.assertEqual(self.q('select count(*) from public.doctors where user_id = %s', u)[0][0], 0)

    def test_pr_33_deciding_twice_is_refused(self):
        a, b = self.reviewer(), self.reviewer()
        _, app = self.sent()
        self.as_user(a)
        self.call("select public.decide_application(%s, 'approved')", app)
        self.as_user(b)
        self.assertEqual(self.error("select public.decide_application(%s, 'rejected', 'No')", app)[0], 'application_not_open')
        self.as_user(b)
        self.assertEqual(self.error('select public.open_application(%s)', app)[0], 'application_not_open')

    def test_pr_34_every_step_is_logged_and_the_applicant_never_reads_it(self):
        r = self.reviewer()
        u, app = self.sent()
        self.as_user(r)
        self.call('select public.open_application(%s)', app)
        self.as_user(r)
        self.call("select public.decide_application(%s, 'needs_changes', 'The selfie is too dark.', array['selfie'])", app)
        self.as_owner()
        row = self.q('select action, reviewer, reason, fix_fields from private.review_log where application_id = %s order by id', app)
        self.assertEqual(row, [('opened', r, None, []), ('needs_changes', r, 'The selfie is too dark.', ['selfie'])])
        self.as_user(u)
        self.assertIsNotNone(self.denied('select * from private.review_log'))
        # sent again, the reviewer sees what was asked before (without who asked); in the app each upload is its own
        # transaction, so the first selfie is older
        self.as_owner()
        self.q("update public.pro_documents set uploaded_at = now() - interval '1 hour' where application_id = %s", app)
        path = self.upload(u, f'{u}/selfie-2.jpg', mime='image/jpeg')
        self.as_user(u)
        self.q("select public.attach_pro_document(%s, 'selfie', %s)", app, path)
        self.call('select public.submit_pro_application(%s)', app)
        self.as_user(r)
        got = self.call('select public.open_application(%s)', app)
        self.assertEqual([(h['action'], h['reason']) for h in got['history']], [('needs_changes', 'The selfie is too dark.')])
        self.assertNotIn('reviewer', json.dumps(got['history']))
        # the newest selfie is the one checked
        self.assertEqual([d['path'] for d in got['documents'] if d['kind'] == 'selfie'], [path])

    def test_pr_35_off_removes_them_from_the_count_at_once(self):
        r = self.reviewer()
        u, app = self.sent()
        self.as_user(r)
        self.call("select public.decide_application(%s, 'approved')", app)
        self.as_user(u)
        self.q('select public.set_doctor_presence(true)')
        self.as_user(u)
        self.q('select public.set_doctor_presence(false)')
        self.assertEqual(self.count_online(), 0)
        self.as_user(u)
        self.assertFalse(self.call('select public.my_doctor()')['online'])

    def test_pr_37_an_account_on_hold_cannot_go_online_and_leaves_the_count(self):
        r = self.reviewer()
        u, app = self.sent()
        self.as_user(r)
        self.call("select public.decide_application(%s, 'approved')", app)
        self.as_user(u)
        self.q('select public.set_doctor_presence(true)')
        self.as_owner()
        self.q("update public.profiles set account_status = 'suspended' where id = %s", u)
        self.assertEqual(self.count_online(), 0)
        self.as_user(u)
        self.assertIsNotNone(self.denied('select public.set_doctor_presence(true)'))
        # going away still works, so they're not left behind
        self.as_user(u)
        self.q('select public.set_doctor_presence(false)')
        self.as_owner()
        self.assertEqual(self.q('select count(*) from public.doctor_presence')[0][0], 0)

    def test_pr_38_erasing_the_account_takes_the_directory_entry_with_it(self):
        r = self.reviewer()
        u, app = self.sent()
        self.as_user(r)
        self.call("select public.decide_application(%s, 'approved')", app)
        self.as_owner()
        # the erase-accounts function removes their files through the Storage API first (PR-22)
        self.q("delete from storage.objects where bucket_id = 'pro-docs' and owner = %s", u)
        self.q('delete from auth.users where id = %s', u)
        self.assertEqual(self.q("select count(*) from public.doctors where full_name = 'Asha Rao'")[0][0], 0)

    def test_pharmacies_get_their_role_and_no_directory_entry(self):
        r = self.reviewer()
        u, app = self.sent(kind='pharmacy', details={
            'store_name': 'Shree Medicals', 'drug_licence_20': 'GJ-20-123', 'drug_licence_21': 'GJ-21-123',
            'gstin': '24ABCDE1234F1Z5', 'pharmacist_registration': 'PH-998'})
        self.as_user(r)
        self.assertEqual(self.call('select public.review_queue()')[0]['title'], 'Shree Medicals')
        self.as_user(r)
        self.call("select public.decide_application(%s, 'approved')", app)
        self.as_user(u)
        self.assertEqual(self.call('select public.my_launch_state()')['roles'], ['pharmacy'])
        self.assertIsNone(self.call('select public.my_doctor()'))


if __name__ == '__main__':
    unittest.main()
