"""The bridge's box side: DICOM in, the key, the outbox, sending signed (MC-07 … MC-12).

    PYTHONPATH=<deps> python3 -m unittest discover -s bridge/tests -v
"""
import base64
import http.server
import json
import os
import sys
import tempfile
import threading
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))

from apnedoctors_bridge import keys, send, sim  # noqa: E402
from apnedoctors_bridge.dicom import Receiver  # noqa: E402
from apnedoctors_bridge.outbox import Outbox  # noqa: E402


class Box(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()

    def test_mc_07_a_dicom_study_kept_on_the_box_and_said_once(self):
        studies = []
        r = Receiver(os.path.join(self.dir, 'dicom'), studies.append)
        port = r.start('127.0.0.1', 0)
        try:
            statuses = sim.send_dicom('127.0.0.1', port, sim.dicom_study(images=3))
        finally:
            r.stop()
        self.assertEqual(statuses, [0, 0, 0])
        self.assertEqual(len(studies), 1)
        s = studies[0]
        self.assertEqual((s['machine'], s['accession'], s['modality'], s['series'], s['images']),
                         ('CT_ROOM_2', 'ACC-5501', 'CT', 1, 3))
        files = os.listdir(os.path.join(self.dir, 'dicom', s['study_uid']))
        self.assertEqual(len(files), 3)

    def test_mc_08_a_machine_cannot_write_outside_the_box_folder(self):
        studies = []
        store = os.path.join(self.dir, 'dicom')
        r = Receiver(store, studies.append)
        port = r.start('127.0.0.1', 0)
        try:
            sim.send_dicom('127.0.0.1', port, sim.dicom_study(images=1, sop_override='1.2.3'))
            bad = sim.dicom_study(images=1)
            bad[0].StudyInstanceUID = '../../escape'
            sim.send_dicom('127.0.0.1', port, bad)
        finally:
            r.stop()
        for root, _, names in os.walk(self.dir):
            for n in names:
                self.assertTrue(os.path.abspath(os.path.join(root, n)).startswith(os.path.abspath(store)))
        self.assertIn('unknown-study', os.listdir(store))

    def test_mc_09_the_key_signs_the_exact_bytes(self):
        k = keys.load_or_make(os.path.join(self.dir, 'k', 'bridge.key'))
        again = keys.load_or_make(os.path.join(self.dir, 'k', 'bridge.key'))
        self.assertEqual(keys.public_b64(k), keys.public_b64(again), 'made once, read after')
        self.assertEqual(oct(os.stat(os.path.join(self.dir, 'k', 'bridge.key')).st_mode & 0o777), '0o600')
        body = send.body_for('b1', [{'id': 'x', 'value': '112'}])
        sig = keys.sign(k, body)
        self.assertTrue(keys.verify(keys.public_b64(k), body, sig))
        self.assertFalse(keys.verify(keys.public_b64(k), body.replace(b'112', b'113'), sig))

    def test_mc_10_the_outbox_keeps_until_sent_across_a_restart(self):
        path = os.path.join(self.dir, 'out.db')
        box = Outbox(path)
        a = box.put('reading', {'code': 'GLU', 'value': '112'})
        b = box.put('reading', {'code': 'A1C', 'value': '6.1'})
        box.mark_sent([a])
        again = Outbox(path)
        self.assertEqual([i['id'] for i in again.pending()], [b])
        self.assertEqual(again.waiting(), 1)

    def _server(self, answer):
        seen = []

        class H(http.server.BaseHTTPRequestHandler):
            def do_POST(self):
                body = self.rfile.read(int(self.headers['Content-Length']))
                seen.append((body, self.headers.get('x-bridge-signature'), self.headers.get('x-bridge-id')))
                status, out = answer(json.loads(body))
                self.send_response(status)
                self.send_header('Content-Type', 'application/json')
                self.end_headers()
                self.wfile.write(json.dumps(out).encode())

            def log_message(self, *a):
                pass
        srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H)
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        self.addCleanup(srv.shutdown)
        return f'http://127.0.0.1:{srv.server_address[1]}/', seen

    def test_mc_11_sent_signed_and_only_what_the_server_kept_is_marked(self):
        key = keys.load_or_make(os.path.join(self.dir, 'bridge.key'))
        box = Outbox(os.path.join(self.dir, 'out.db'))
        ids = [box.put('reading', {'code': c}) for c in ('GLU', 'A1C', 'HB')]
        url, seen = self._server(lambda b: (200, {'accepted': [i['id'] for i in b['items'][:2]]}))
        self.assertEqual(send.flush(box, url, 'bridge-1', key), 2)
        body, sig, bid = seen[0]
        self.assertTrue(keys.verify(keys.public_b64(key), body, sig))
        self.assertEqual(bid, 'bridge-1')
        self.assertEqual([i['id'] for i in box.pending()], [ids[2]])

    def test_mc_11b_a_refused_item_is_not_sent_again(self):
        key = keys.load_or_make(os.path.join(self.dir, 'bridge.key'))
        box = Outbox(os.path.join(self.dir, 'out.db'))
        a, b = box.put('reading', {'code': 'GLU'}), box.put('reading', {'code': 'X' * 300})
        url, _ = self._server(lambda body: (200, {'kind': 'kept', 'accepted': [a], 'refused': [b]}))
        self.assertEqual(send.flush(box, url, 'b', key), 1)
        self.assertEqual(box.waiting(), 0)

    def test_mc_13_ed25519_as_rfc_8032_has_it(self):
        # RFC 8032 section 7.1, test 1 (the same vector bridge-ingest is tested with)
        pub = base64.b64encode(bytes.fromhex(
            'd75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a')).decode()
        sig = base64.b64encode(bytes.fromhex(
            'e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f'
            '0595bbe24655141438e7a100b')).decode()
        self.assertTrue(keys.verify(pub, b'', sig))
        seed = bytes.fromhex('9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60')
        from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
        self.assertEqual(keys.sign(Ed25519PrivateKey.from_private_bytes(seed), b''), sig)

    def test_mc_12_the_server_down_or_refusing_keeps_everything(self):
        key = keys.load_or_make(os.path.join(self.dir, 'bridge.key'))
        box = Outbox(os.path.join(self.dir, 'out.db'))
        box.put('reading', {'code': 'GLU'})
        url, _ = self._server(lambda b: (500, {'kind': 'failed'}))
        self.assertEqual(send.flush(box, url, 'b', key), 0)
        self.assertEqual(send.flush(box, 'http://127.0.0.1:9/', 'b', key), 0)
        self.assertEqual(box.waiting(), 1)


if __name__ == '__main__':
    unittest.main()
