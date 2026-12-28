"""Discover's shorts (`20261228180000_shorts`; SH-01 … SH-12): a verified doctor posts a short she recorded on her
phone (the file in her own folder of the private `shorts` bucket); each doctor's first five and any line she kept go
to the trust team first; Discover gives five a day, followed doctors first, teen topics only for a teen, no pregnancy
or children for 60 days after a loss; following never names a follower; reporting is two taps and the reporter is told
the outcome; everything goes with the account.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import json
import unittest
import uuid

from test_book import BookHelpers

CAPTIONS = 'Sleep is when your skin repairs itself.\nTry to keep the same bedtime, even on weekends.'


class Shorts(BookHelpers):
    def upload(self, u, name=None, size=4_000_000):
        name = name or f'{u}/{uuid.uuid4()}.mp4'
        self.as_user(u)
        self.q("insert into storage.objects (bucket_id, name, owner, metadata) values ('shorts', %s, %s, %s)",
               name, u, json.dumps({'mimetype': 'video/mp4', 'size': size}))
        return name

    def post(self, u, *, topic='Skin', title='Sleep and your skin', captions=CAPTIONS, path=None, seconds=48,
             kept=None, reason=None):
        path = path or self.upload(u)
        self.as_user(u)
        return self.call('select public.short_post(%s, %s, %s, %s, %s, %s, %s)', topic, title, captions, path, seconds,
                         kept, reason)

    def err(self, u, sql, *args):
        self.as_user(u)
        return self.error(sql, *args)[0]

    def reviewer(self):
        r = self.patient()
        self.as_owner()
        self.q('insert into private.reviewers (user_id) values (%s)', r)
        return r

    def publish_five(self, doc_user):
        """A doctor whose first five are out, so her sixth goes out at once."""
        r = self.reviewer()
        for i in range(5):
            s = self.post(doc_user, title=f'Short {i + 1}')
            self.as_user(r)
            self.call('select public.trust_short_decide(%s, true, null)', s['id'])
        return r

    def today(self, u):
        self.as_user(u)
        return self.call('select public.discover_today()')

    def teen_with_yes(self, phone='919844444444'):
        u = self.teen(phone)
        self.as_owner()
        self.q("update public.profiles set parent_consent = 'granted', onboarding_step = 'data_consent' where id = %s", u)
        self.agreed(u)
        return u

    # ---- SH-01 … SH-04: the doctor ----------------------------------------------------------
    def test_sh_01_only_a_verified_doctor_posts_her_own_file_in_her_words(self):
        doc_user, d = self.doctor()
        s = self.post(doc_user)
        self.assertEqual((s['status'], s['first_five'], s['topic'], s['title'], s['duration_s']),
                         ('review', True, 'Skin', 'Sleep and your skin', 48))
        self.assertEqual(s['captions'], CAPTIONS.split('\n'))
        self.assertEqual(s['doctor']['name'], 'Asha Rao')
        u = self.patient()
        self.assertEqual(self.err(u, 'select public.short_post(%s, %s, %s, %s, %s)', 'Skin', 'A title', CAPTIONS,
                                  f'{u}/x.mp4', 30), 'not_a_verified_doctor')
        self.as_user(u)
        self.assertTrue(self.denied("insert into storage.objects (bucket_id, name, owner) values ('shorts', %s, %s)",
                                    f'{u}/x.mp4', u), 'a patient puts no file in the shorts bucket')
        other_user, _ = self.doctor(name='Rahul Desai')
        theirs = self.upload(other_user)
        self.assertEqual(self.err(doc_user, 'select public.short_post(%s, %s, %s, %s, %s)', 'Skin', 'A title', CAPTIONS,
                                  theirs, 30), 'not_found', "never another doctor's file")
        self.assertEqual(self.err(doc_user, 'select public.short_post(%s, %s, %s, %s, %s)', 'Skin', 'A title', CAPTIONS,
                                  f'{doc_user}/never-uploaded.mp4', 30), 'not_found')

    def test_sh_02_the_rules_on_the_server(self):
        doc_user, _ = self.doctor()
        sql = 'select public.short_post(%s, %s, %s, %s, %s, %s, %s)'
        path = self.upload(doc_user)
        cases = [
            (('Astrology', 'A title', CAPTIONS, path, 30, None, None), 'field_invalid'),
            (('Skin', 'Hi', CAPTIONS, path, 30, None, None), 'field_invalid'),
            (('Skin', 'A title', 'Too short', path, 30, None, None), 'field_invalid'),
            (('Skin', 'A title', CAPTIONS, path, 4, None, None), 'field_invalid'),
            (('Skin', 'A title', CAPTIONS, path, 91, None, None), 'field_invalid'),
            (('Skin', 'A title', CAPTIONS + '\nCall me on 9876543210 for more.', path, 30, None, None),
             'looks_like_patient'),
            (('Skin', 'A title', CAPTIONS + '\nMeera, born 12/03/2005, asked this.', path, 30, None, None),
             'looks_like_patient'),
            (('Skin', 'A title', CAPTIONS, path, 30, 'A line she never said.', 'It is fine'), 'field_invalid'),
            (('Skin', 'A title', CAPTIONS, path, 30, 'Sleep is when your skin repairs itself.', None), 'field_invalid'),
        ]
        for args, word in cases:
            self.assertEqual(self.err(doc_user, sql, *args), word, args)
        big = self.upload(doc_user, size=50_000_000)
        self.assertEqual(self.err(doc_user, sql, 'Skin', 'A title', CAPTIONS, big, 30, None, None), 'field_invalid')
        self.post(doc_user, path=path)
        self.assertEqual(self.err(doc_user, sql, 'Skin', 'A title', CAPTIONS, path, 30, None, None), 'already_posted')

    def test_sh_03_first_five_and_kept_lines_wait_for_the_trust_team_then_out_at_once(self):
        doc_user, _ = self.doctor()
        self.publish_five(doc_user)
        sixth = self.post(doc_user, title='The sixth')
        self.assertEqual((sixth['status'], sixth['first_five']), ('published', False))
        kept = self.post(doc_user, title='A kept line', kept='Sleep is when your skin repairs itself.',
                         reason='It is how I explain it to every patient.')
        self.assertEqual(kept['status'], 'review', 'a line she kept is read by the trust team first')
        self.as_user(doc_user)
        mine = self.call('select public.my_shorts()')
        self.assertEqual([m['status'] for m in mine][:2], ['review', 'published'])
        self.assertEqual(mine[0]['kept_line'], 'Sleep is when your skin repairs itself.')

    def test_sh_04_deleted_by_her_alone_and_the_file_path_given_back(self):
        doc_user, _ = self.doctor()
        s = self.post(doc_user)
        u = self.patient()
        self.assertEqual(self.err(u, 'select public.short_delete(%s)', s['id']), 'not_found')
        self.as_user(doc_user)
        self.assertEqual(self.call('select public.short_delete(%s)', s['id']), s['video_path'])
        self.assertEqual(self.call('select public.my_shorts()'), [])
        self.q("delete from storage.objects where bucket_id = 'shorts' and name = %s", s['video_path'])
        self.as_owner()
        self.assertEqual(self.one("select count(*) from storage.objects where name = %s", s['video_path']), 0,
                         'she removes her own file')

    # ---- SH-05 … SH-09: Discover ------------------------------------------------------------
    def test_sh_05_five_a_day_followed_first_and_the_same_five_all_day(self):
        doc_user, d = self.doctor()
        self.publish_five(doc_user)
        for i in range(3):
            self.post(doc_user, title=f'More {i + 1}')
        other_user, d2 = self.doctor(name='Rahul Desai')
        self.publish_five(other_user)
        u = self.patient()
        self.as_user(u)
        self.call('select public.short_follow(%s, true)', d2)
        five = self.today(u)
        self.assertEqual(len(five), 5)
        self.assertTrue(all(s['doctor']['id'] == str(d2) for s in five), 'followed doctors first')
        self.assertTrue(all(s['following'] for s in five))
        self.as_user(u)
        self.call('select public.short_follow(%s, false)', d2)
        again = self.today(u)
        self.assertEqual([s['id'] for s in again], [s['id'] for s in five], 'the same five all day')
        self.as_user(u)
        self.assertEqual(self.call('select public.my_following()'), [])

    def test_sh_06_only_shorts_that_are_out_and_never_in_review(self):
        doc_user, _ = self.doctor()
        s = self.post(doc_user)
        u = self.patient()
        self.assertEqual(self.today(u), [], 'a short waiting for the trust team is seen by nobody')
        self.assertEqual(self.err(u, 'select public.short_one(%s)', s['id']), 'not_found')
        self.as_user(u)
        self.assertFalse(self.call('select public.short_file_readable(%s)', s['video_path']))
        self.as_user(doc_user)
        self.assertTrue(self.call('select public.short_file_readable(%s)', s['video_path']), 'her own file')

    def test_sh_07_a_teen_sees_only_teen_topics_and_quiet_mode_after_a_loss(self):
        doc_user, d = self.doctor()
        self.publish_five(doc_user)
        skin = self.post(doc_user, topic='Skin', title='Skin and sleep')
        sexual = self.post(doc_user, topic='Sexual health', title='A sexual health short')
        preg = self.post(doc_user, topic='Pregnancy', title='The first weeks')
        teen = self.teen_with_yes()
        seen = {s['id'] for s in self.today(teen)}
        self.assertNotIn(sexual['id'], seen)
        self.assertNotIn(preg['id'], seen)
        self.assertEqual(self.err(teen, 'select public.short_one(%s)', sexual['id']), 'not_found')
        self.as_user(teen)
        self.assertNotIn(sexual['id'], {s['id'] for s in self.call('select public.doctor_shorts(%s)', d)})
        woman = self.patient()
        self.as_owner()
        self.q("insert into public.her_life (person_id, loss_on) values (%s, %s)", woman, datetime.date.today() - datetime.timedelta(days=10))
        self.as_user(woman)
        ids = {s['id'] for s in self.call('select public.doctor_shorts(%s)', d)}
        self.assertIn(skin['id'], ids)
        self.assertNotIn(preg['id'], ids, 'no pregnancy for 60 days after a loss')

    def test_sh_08_following_never_names_a_follower(self):
        doc_user, d = self.doctor()
        u = self.patient()
        self.as_user(u)
        self.call('select public.short_follow(%s, true)', d)
        self.call('select public.short_follow(%s, true)', d)
        self.assertEqual([f['name'] for f in self.call('select public.my_following()')], ['Asha Rao'])
        self.as_user(doc_user)
        mine = json.dumps(self.call('select public.my_shorts()'))
        self.assertNotIn(str(u), mine)
        self.assertTrue(self.denied('select * from public.short_follows'))
        self.assertEqual(self.err(u, 'select public.short_follow(%s, true)', uuid.uuid4()), 'not_found')

    def test_sh_09_report_in_two_taps_once_and_told_the_outcome(self):
        doc_user, _ = self.doctor()
        r = self.publish_five(doc_user)
        s = self.post(doc_user, title='The sixth')
        u = self.patient()
        self.as_user(u)
        self.call('select public.short_report(%s, %s, %s)', s['id'], 'false_claim', None)
        self.assertEqual(self.err(u, 'select public.short_report(%s, %s, %s)', s['id'], 'harmful', None),
                         'already_reported')
        self.assertEqual(self.err(u, 'select public.short_report(%s, %s, %s)', s['id'], 'boring', None),
                         'field_invalid')
        self.assertEqual(self.err(doc_user, 'select public.short_report(%s, %s, %s)', s['id'], 'other', None),
                         'not_found', 'never her own')
        self.as_user(u)
        mine = self.call('select public.my_short_reports()')
        self.assertEqual((mine[0]['why'], mine[0]['outcome']), ('false_claim', None))
        self.as_user(r)
        waiting = self.call('select public.trust_shorts()')
        self.assertEqual([x['id'] for x in waiting['reported']], [s['id']])
        self.assertEqual(waiting['reported'][0]['reports'][0]['why'], 'false_claim')
        self.assertNotIn(str(u), json.dumps(waiting), 'the team never sees who reported')
        self.call('select public.trust_short_decide(%s, false, %s)', s['id'], 'It promises a cure.')
        self.as_user(u)
        self.assertEqual(self.call('select public.my_short_reports()')[0]['outcome'], 'removed')
        self.assertNotIn(s['id'], {x['id'] for x in self.today(u)})

    # ---- SH-10 … SH-12: the trust team, the public, the account --------------------------------
    def test_sh_10_the_team_publishes_or_takes_down_with_a_reason_never_its_own(self):
        doc_user, _ = self.doctor()
        s = self.post(doc_user)
        r = self.reviewer()
        self.as_user(r)
        waiting = self.call('select public.trust_shorts()')
        self.assertEqual([(x['id'], x['first_five']) for x in waiting['review']], [(s['id'], True)])
        self.assertTrue(self.call('select public.short_file_readable(%s)', s['video_path']), 'the team watches it')
        self.assertEqual(self.err(r, 'select public.trust_short_decide(%s, false, null)', s['id']), 'reason_needed')
        self.as_user(r)
        self.call('select public.trust_short_decide(%s, true, null)', s['id'])
        self.as_owner()
        self.assertEqual(self.one("select count(*) from private.trust_log where what = 'short_published' and ref = %s",
                                  s['id']), 1)
        self.as_user(doc_user)
        self.assertEqual(self.call('select public.my_shorts()')[0]['status'], 'published')
        u = self.patient()
        self.assertEqual([x['id'] for x in self.today(u)], [s['id']])
        self.as_owner()
        self.q('insert into private.reviewers (user_id) values (%s)', doc_user)
        own = self.post(doc_user, title='Her own')
        self.assertEqual(self.err(doc_user, 'select public.trust_short_decide(%s, true, null)', own['id']),
                         'not_your_own')
        self.assertEqual(self.err(u, 'select public.trust_shorts()'), 'not_a_reviewer')

    def test_sh_11_the_public_reads_nothing_and_writes_nothing(self):
        doc_user, d = self.doctor()
        s = self.post(doc_user)
        self.as_anon()
        for sql, args in [('select public.discover_today()', ()), ('select public.my_shorts()', ()),
                          ('select public.short_one(%s)', (s['id'],)), ('select public.doctor_shorts(%s)', (d,)),
                          ('select public.short_follow(%s, true)', (d,)),
                          ('select public.short_report(%s, %s, null)', (s['id'], 'other')),
                          ('select public.trust_shorts()', ()), ('select * from public.shorts', ())]:
            self.assertTrue(self.denied(sql, *args), sql)

    def test_sh_12_everything_goes_with_the_account_once_her_folder_is_empty(self):
        doc_user, d = self.doctor()
        s = self.post(doc_user)
        u = self.patient()
        self.as_user(u)
        self.call('select public.short_follow(%s, true)', d)
        self.as_owner()
        self.q("update public.profiles set account_status = 'deletion_scheduled', deletion_scheduled_for = now() "
               "- interval '1 day' where id in (%s, %s)", doc_user, u)
        self.one('select private.erase_due_accounts()')
        self.assertEqual(self.one('select count(*) from auth.users where id = %s', doc_user), 1,
                         'her files keep the account until the erase empties her folder')
        self.assertEqual(self.one('select count(*) from public.short_follows where user_id = %s', u), 0)
        self.q("delete from storage.objects where bucket_id = 'shorts' and name = %s", s['video_path'])
        self.one('select private.erase_due_accounts()')
        self.assertEqual(self.one('select count(*) from public.shorts where id = %s', s['id']), 0)


def load_tests(loader, tests, pattern):
    return unittest.TestSuite(loader.loadTestsFromName(f'{__name__}.Shorts.{n}')
                              for n in Shorts.__dict__ if n.startswith('test_'))


if __name__ == '__main__':
    unittest.main()
