"""Sends what's waiting to ApneDoctors' `bridge-ingest`, signed by the box's key over the exact bytes sent. Only the ids
the server says it kept are marked sent; anything else waits for the next try."""
from __future__ import annotations

import datetime
import json
import urllib.error
import urllib.request

from . import keys
from .outbox import Outbox


def body_for(bridge: str, items: list[dict], now: datetime.datetime | None = None) -> bytes:
    at = (now or datetime.datetime.now(datetime.timezone.utc)).isoformat(timespec='seconds')
    return json.dumps({'bridge': bridge, 'at': at, 'items': items}, sort_keys=True, separators=(',', ':')).encode()


def post(url: str, body: bytes, key, bridge: str = '', timeout: float = 20) -> tuple[int, dict]:
    req = urllib.request.Request(url, data=body, method='POST', headers={
        'Content-Type': 'application/json',
        'x-bridge-id': bridge,
        'x-bridge-signature': keys.sign(key, body),
    })
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, json.loads(r.read() or b'{}')
    except urllib.error.HTTPError as e:
        try:
            return e.code, json.loads(e.read() or b'{}')
        except ValueError:
            return e.code, {}
    except (urllib.error.URLError, TimeoutError, ValueError):
        return 0, {}


def flush(outbox: Outbox, url: str, bridge: str, key, batch: int = 200) -> int:
    """Sends until nothing is waiting or the server can't take more now; returns how many it kept."""
    kept = 0
    while True:
        items = outbox.pending(batch)
        if not items:
            return kept
        status, answer = post(url, body_for(bridge, items), key, bridge)
        # kept, or seen and refused (too long to keep as sent): neither is sent again; a refused one stays in the
        # outbox's own log on the box
        ok = status == 200
        accepted = [i for i in answer.get('accepted', []) if isinstance(i, str)] if ok else []
        refused = [i for i in answer.get('refused', []) if isinstance(i, str)] if ok else []
        if not accepted and not refused:
            return kept
        outbox.mark_sent(accepted + refused)
        kept += len(accepted)
        if len(accepted) + len(refused) < len(items):
            return kept


def pair(url: str, code: str, name: str, key) -> tuple[int, dict]:
    """Pairs this box with the account that made the code (MC3). The request is signed by the new key itself, so the
    server knows the box holds it."""
    body = json.dumps({'pair': code.strip().upper(), 'public_key': keys.public_b64(key), 'name': name},
                      sort_keys=True, separators=(',', ':')).encode()
    return post(url, body, key)
