"""What I did for you (DID), the agent's log in full (`20261228140000_agent_log`): whose step it was (DID-02), what it
touched, how long it can be undone, why it failed (DID-03), and undo on the server, append-only, refused after its
window (DID-01).

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import datetime
import unittest

from test_book import at, soon
from test_companion import Companion
from test_getting_in import today
from test_meds import ORS


class AgentLog(Companion):
    def step(self, u, intent, summary, outcome, person=None, kind=None, refs=(), reason=None):
        self.as_user(u)
        return self.call('select public.log_ai_step(%s, %s, %s, %s, %s, %s::uuid[], %s)',
                         intent, summary, outcome, person, kind, list(refs), reason)

    def step_error(self, u, intent, summary, outcome, person=None, kind=None, refs=(), reason=None):
        self.as_user(u)
        return self.error('select public.log_ai_step(%s, %s, %s, %s, %s, %s::uuid[], %s)',
                          intent, summary, outcome, person, kind, list(refs), reason)[0]

    def did(self, u):
        self.as_user(u)
        return self.call('select public.my_ai_log()')

    def undo(self, u, a):
        self.as_user(u)
        return self.call('select public.undo_ai_step(%s)', a)

    def undo_error(self, u, a):
        self.as_user(u)
        return self.error('select public.undo_ai_step(%s)', a)[0]

    # ---- DID-01 · a booking, undone on the server, and too late to undo -------------------------
    def test_did_01_a_booking_undoes_until_15_minutes_before_then_says_why_not(self):
        _, d = self.doctor()
        me = self.patient()
        v = self.book(me, d, at(soon(1), 10, 30))
        a = self.step(me, 'book', 'Book Asha Rao · Tomorrow, 10:30 am', 'done', kind='visit', refs=[v['id']])
        row = next(x for x in self.did(me) if x['id'] == str(a))
        starts = datetime.datetime.fromisoformat(row['visit']['starts_at'])
        self.assertEqual(datetime.datetime.fromisoformat(row['undo_until']), starts - datetime.timedelta(minutes=15))
        self.assertEqual(row['visit']['status'], 'booked')
        self.assertEqual(self.undo(me, a), {'undone': True})
        log = self.did(me)
        self.assertEqual(log[0]['outcome'], 'undone')
        self.assertEqual(log[0]['undoes'], str(a))
        original = next(x for x in log if x['id'] == str(a))
        self.assertEqual(original['outcome'], 'done', 'the old line is never changed')
        self.assertIsNotNone(original['undone_at'])
        self.assertEqual(original['visit']['status'], 'cancelled')
        self.assertEqual(self.undo_error(me, a), 'already_undone')
        # another booking whose window has passed says so, and leaves the visit as it is
        v2 = self.book(me, d, at(soon(2), 11, 0))
        b = self.step(me, 'book', 'Book Asha Rao', 'done', kind='visit', refs=[v2['id']])
        self.as_owner()
        self.q("update public.ai_actions set undo_until = now() - interval '1 minute' where id = %s", b)
        self.assertEqual(self.undo_error(me, b), 'undo_window_passed')
        self.as_owner()
        self.assertEqual(self.one('select status from public.visits where id = %s', v2['id']), 'booked')

    # ---- DID-02 · a step for Ba is hers -------------------------------------------------------
    def test_did_02_a_step_for_someone_i_manage_carries_their_name(self):
        _, d = self.doctor()
        me = self.patient()
        ba = self.person(me)['id']
        v = self.book(me, d, at(soon(1), 9, 30), person=ba)
        self.step(me, 'book', 'Book Asha Rao for Savitaben', 'done', person=ba, kind='visit', refs=[v['id']])
        self.assertEqual(self.did(me)[0]['person'], {'id': ba, 'name': 'Savitaben Shah'})
        # someone else's person is never mine
        other = self.patient()
        theirs = self.person(other, name='Kamla Devi')['id']
        self.assertEqual(self.step_error(me, 'book', 'Book', 'declined', person=theirs), 'not_found')

    # ---- DID-03 · a failed step says why ------------------------------------------------------
    def test_did_03_a_failed_step_keeps_its_reason_and_the_doctor_to_try_again(self):
        _, d = self.doctor()
        me = self.patient()
        self.step(me, 'book', 'Book Asha Rao · 10:30 am', 'failed', kind='doctor', refs=[d], reason='time_taken')
        row = self.did(me)[0]
        self.assertEqual((row['outcome'], row['reason'], row['ref_kind'], row['ref_ids']),
                         ('failed', 'time_taken', 'doctor', [str(d)]))
        self.assertIsNone(row['undo_until'])
        # a reason only on a failed step, in words the phone can say
        self.assertEqual(self.step_error(me, 'book', 'Book', 'done', reason='time_taken'), 'field_invalid')
        self.assertEqual(self.step_error(me, 'book', 'Book', 'failed', reason='Time Taken!'), 'field_invalid')
        self.assertEqual(self.undo_error(me, self.did(me)[0]['id']), 'cant_undo')

    # ---- DID · the doses marked come back within 12 hours ---------------------------------------
    def test_did_04_the_doses_a_step_marked_are_taken_back_within_12_hours(self):
        doc, d = self.doctor()
        me = self.patient()
        self.signed(doc, d, me, [ORS])
        k = self.key(me, 'ORS sachet')
        dose = self.log(me, k, today(), 'night')
        a = self.step(me, 'mark_dose', 'Mark the night ones taken', 'done', kind='doses', refs=[dose['id']])
        row = self.did(me)[0]
        left = datetime.datetime.fromisoformat(row['undo_until']) - datetime.datetime.now(datetime.timezone.utc)
        self.assertTrue(datetime.timedelta(hours=11, minutes=59) < left <= datetime.timedelta(hours=12))
        self.assertEqual(self.undo(me, a), {'undone': True})
        self.as_owner()
        self.assertEqual(self.one('select count(*) from public.med_doses where id = %s', dose['id']), 0)

    # ---- DID · what a step touched is the person's own --------------------------------------
    def test_did_05_refs_are_mine_and_shaped_right(self):
        _, d = self.doctor()
        me, other = self.patient(), self.patient()
        theirs = self.book(other, d, at(soon(1), 12, 0))
        self.assertEqual(self.step_error(me, 'book', 'Book', 'done', kind='visit', refs=[theirs['id']]), 'not_found')
        self.assertEqual(self.step_error(me, 'book', 'Book', 'done', kind='visit', refs=[]), 'not_found')
        self.assertEqual(self.step_error(me, 'book', 'Book', 'done', refs=[d]), 'field_invalid')
        self.assertEqual(self.step_error(me, 'open', 'Open', 'done', kind='medicines', refs=[d]), 'field_invalid')
        self.assertEqual(self.step_error(me, 'book', 'Book', 'undone'), 'field_invalid')
        self.assertEqual(self.step_error(me, 'nope', 'Book', 'done'), 'field_invalid')

    # ---- DID · only my own log; undo only what can be undone ---------------------------------
    def test_did_06_my_own_log_and_only_a_done_step_with_a_window(self):
        _, d = self.doctor()
        me, other = self.patient(), self.patient()
        a = self.step(me, 'find_care', 'Skin doctors near you', 'done')
        n = self.step(me, 'book', 'Book Asha Rao', 'declined')
        self.assertEqual(self.undo_error(me, a), 'cant_undo')
        self.assertEqual(self.undo_error(me, n), 'cant_undo')
        self.assertEqual(self.did(other), [])
        self.assertEqual(self.undo_error(other, a), 'not_found')
        # older than 30 days isn't read
        self.as_owner()
        self.q("update public.ai_actions set at = now() - interval '31 days' where id = %s", n)
        self.assertEqual([x['id'] for x in self.did(me)], [str(a)])

    # ---- DID · nobody signed out; everything goes with the account ------------------------------
    def test_did_07_closed_to_the_public_and_gone_with_the_account(self):
        me = self.patient()
        a = self.step(me, 'find_care', 'Skin doctors near you', 'done')
        self.as_anon()
        self.assertTrue(self.denied('select public.my_ai_log()'))
        self.assertTrue(self.denied('select public.log_ai_step(%s, %s, %s)', 'open', 'Open', 'done'))
        self.assertTrue(self.denied('select public.undo_ai_step(%s)', a))
        self.as_owner()
        self.q('delete from auth.users where id = %s', me)
        self.assertEqual(self.one('select count(*) from public.ai_actions where user_id = %s', me), 0)


def load_tests(loader, tests, pattern):
    return unittest.TestSuite(loader.loadTestsFromName(f'{__name__}.AgentLog.{n}')
                              for n in AgentLog.__dict__ if n.startswith('test_'))


if __name__ == '__main__':
    unittest.main()
