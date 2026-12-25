"""python -m apnedoctors_bridge <command>

  key                         make the box's key once (or read it) and print its public half
  pair CODE [NAME]            pair this box with the account that made CODE in the app (MC3)
  run CONFIG.json             listen to the machines in CONFIG and send what they send, every 30 s
  simulate astm|hl7|dicom HOST PORT   play a made-up machine against a bridge (for trying it, never real people)

CONFIG.json: {"server": ".../functions/v1/bridge-ingest", "data": "/var/lib/apnedoctors_bridge",
              "astm": [{"port": 5001, "machine": "optional name"}], "hl7": [{"port": 2575}],
              "dicom": {"port": 11112, "ae_title": "APNEBRIDGE"}}
Only with the lab's or hospital's permission, through each machine's own interface; never around a maker's lock.
"""
from __future__ import annotations

import asyncio
import json
import os
import sys

from . import astm, hl7, keys, send, sim
from .outbox import Outbox

DEFAULT_SERVER = 'https://yljfnbudjdijwjshqaba.supabase.co/functions/v1/bridge-ingest'


def _data(cfg: dict) -> str:
    return cfg.get('data') or os.path.expanduser('~/.apnedoctors_bridge')


async def _run(cfg: dict):
    data = _data(cfg)
    key = keys.load_or_make(os.path.join(data, 'bridge.key'))
    with open(os.path.join(data, 'bridge.json')) as f:
        bridge = json.load(f)['bridge']
    box = Outbox(os.path.join(data, 'outbox.db'))
    put_readings = lambda rs: [box.put('reading', r.as_dict()) for r in rs]  # noqa: E731
    loop = asyncio.get_running_loop()
    for a in cfg.get('astm', []):
        await loop.create_server(lambda a=a: astm.Receiver(put_readings, a.get('machine', '')), '0.0.0.0', a['port'])
    for h in cfg.get('hl7', []):
        await loop.create_server(lambda: hl7.Receiver(put_readings), '0.0.0.0', h['port'])
    if d := cfg.get('dicom'):
        from .dicom import Receiver
        Receiver(os.path.join(data, 'dicom'), lambda s: box.put('study', s), d.get('ae_title', 'APNEBRIDGE')).start(
            port=d.get('port', 11112))
    url = cfg.get('server', DEFAULT_SERVER)
    while True:
        await loop.run_in_executor(None, send.flush, box, url, bridge, key)
        await asyncio.sleep(30)


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    cmd, rest = argv[0], argv[1:]
    if cmd == 'key':
        print(keys.public_b64(keys.load_or_make(os.path.join(_data({}), 'bridge.key'))))
        return 0
    if cmd == 'pair' and rest:
        data = _data({})
        key = keys.load_or_make(os.path.join(data, 'bridge.key'))
        status, answer = send.pair(DEFAULT_SERVER, rest[0], ' '.join(rest[1:]) or 'Bridge', key)
        if status == 200 and answer.get('bridge'):
            with open(os.path.join(data, 'bridge.json'), 'w') as f:
                json.dump({'bridge': answer['bridge']}, f)
            print('Paired. Open Your machines in the app to see each machine as it sends.')
            return 0
        print(f"Couldn't pair: {answer.get('kind', status)}")
        return 1
    if cmd == 'run' and rest:
        with open(rest[0]) as f:
            asyncio.run(_run(json.load(f)))
        return 0
    if cmd == 'simulate' and len(rest) == 3:
        what, host, port = rest[0], rest[1], int(rest[2])
        if what == 'astm':
            asyncio.run(sim.send_astm(host, port))
        elif what == 'hl7':
            print(asyncio.run(sim.send_hl7(host, port)))
        elif what == 'dicom':
            print(sim.send_dicom(host, port, sim.dicom_study()))
        return 0
    print(__doc__)
    return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
