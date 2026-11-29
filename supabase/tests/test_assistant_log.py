"""The assistant's log: written only by the server (service role), never any words, read by nobody else.

Runs every migration on Supabase's own Postgres image as the real roles (see test_database.py).
"""
import unittest

from test_getting_in import GettingIn


class AssistantLog(GettingIn):
    def test_ai_10_only_the_server_writes_and_reads_it(self):
        u = self.adult()
        self.as_owner()
        self.cur.execute('set local role service_role')
        self.q("insert into public.assistant_log (person_id, mode, outcome) values (%s, 'chat', 'reply')", u)
        self.assertEqual(self.one('select count(*) from public.assistant_log where person_id = %s', u), 1)
        self.as_user(u)
        self.assertIsNotNone(self.error('select * from public.assistant_log'))
        self.assertIsNotNone(self.error("insert into public.assistant_log (person_id, mode, outcome) values (%s, 'chat', 'reply')", u))
        self.as_anon()
        self.assertIsNotNone(self.error('select * from public.assistant_log'))

    def test_ai_11_it_holds_no_words_only_what_kind_and_how_it_ended(self):
        cols = [r[0] for r in self.q("""select column_name from information_schema.columns
                                        where table_schema = 'public' and table_name = 'assistant_log' order by 1""")]
        self.assertEqual(cols, ['at', 'id', 'mode', 'outcome', 'person_id'])
        u = self.adult()
        self.as_owner()
        self.assertIsNotNone(self.error("insert into public.assistant_log (person_id, mode, outcome) values (%s, 'chat', 'hello')", u))

    def test_ai_12_deleting_the_account_deletes_its_log(self):
        u = self.adult()
        self.as_owner()
        self.q("insert into public.assistant_log (person_id, mode, outcome) values (%s, 'card', 'card')", u)
        self.q('delete from auth.users where id = %s', u)
        self.assertEqual(self.one('select count(*) from public.assistant_log where person_id = %s', u), 0)


if __name__ == '__main__':
    unittest.main()
