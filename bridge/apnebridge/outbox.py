"""What the machines sent, kept on the box until the server has it. A reading is never lost when the internet drops,
and never sent twice as two: each item carries its own id, and the server keeps one per id."""
from __future__ import annotations

import json
import sqlite3
import time
import uuid


class Outbox:
    def __init__(self, path: str):
        self.db = sqlite3.connect(path, check_same_thread=False, isolation_level=None)
        self.db.execute('pragma journal_mode=wal')
        self.db.execute('create table if not exists items (id text primary key, body text not null, '
                        'made real not null, sent real)')

    def put(self, kind: str, item: dict) -> str:
        iid = str(uuid.uuid4())
        self.db.execute('insert into items (id, body, made) values (?, ?, ?)',
                        (iid, json.dumps({'id': iid, 'kind': kind, **item}, sort_keys=True), time.time()))
        return iid

    def pending(self, limit: int = 200) -> list[dict]:
        rows = self.db.execute('select body from items where sent is null order by made limit ?', (limit,))
        return [json.loads(r[0]) for r in rows]

    def mark_sent(self, ids: list[str]):
        now = time.time()
        self.db.executemany('update items set sent = ? where id = ? and sent is null', [(now, i) for i in ids])

    def waiting(self) -> int:
        return self.db.execute('select count(*) from items where sent is null').fetchone()[0]

    def forget_sent(self, older_than_days: float = 30):
        self.db.execute('delete from items where sent is not null and sent < ?', (time.time() - older_than_days * 86400,))
