"""The bridge's protocol cores against simulators of the machines (MC-01 … MC-06).

    python3 -m unittest discover -s bridge/tests -v
"""
import asyncio
import os
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))

from apnedoctors_bridge import astm, hl7, sim  # noqa: E402


class Protocols(unittest.TestCase):
    def test_mc_01_astm_frames_and_checksums_as_lis1a_has_them(self):
        f = astm.frame(1, b'L|1|N\r', last=True)
        self.assertEqual(f[0], astm.STX)
        self.assertEqual(f[-2:], b'\r\n')
        # 1 + 'L|1|N\r' + ETX, summed mod 256, as two capital hex digits
        body = b'1L|1|N\r\x03'
        self.assertEqual(f[-4:-2], f'{sum(body) % 256:02X}'.encode())
        text, last = astm.read_frame(f, 1)
        self.assertEqual((text, last), (b'L|1|N\r', True))
        with self.assertRaises(astm.FrameError):
            astm.read_frame(f[:-4] + b'00' + f[-2:], 1)
        with self.assertRaises(astm.FrameError):
            astm.read_frame(f, 2)
        # a long record goes over intermediate frames and comes back whole
        long = 'R|1|^^^X|' + 'A' * 600
        frames = astm.frames_for([long])
        self.assertEqual(len(frames), 3)
        self.assertEqual([f[-5] for f in frames], [astm.ETB, astm.ETB, astm.ETX])

    def test_mc_02_astm_results_kept_as_the_machine_printed_them(self):
        got = astm.results(sim.ASTM_SESSION)
        self.assertEqual(len(got), 2)
        g = got[0]
        self.assertEqual((g.machine, g.sample, g.code, g.name), ('Analyser^ChemLab 200^SN4471', '260412', 'GLU',
                                                                'Glucose, fasting'))
        self.assertEqual((g.value, g.unit, g.range, g.flag, g.status, g.at),
                         ('112', 'mg/dL', '70-99', 'H', 'F', '20261224101400'))
        self.assertEqual(got[1].value, '6.1', 'never converted or rounded')

    def test_mc_03_an_astm_session_over_tcp_with_a_bad_frame_sent_again(self):
        async def run():
            got = []
            loop = asyncio.get_running_loop()
            server = await loop.create_server(lambda: astm.Receiver(got.extend), '127.0.0.1', 0)
            port = server.sockets[0].getsockname()[1]
            resent = await sim.send_astm('127.0.0.1', port, corrupt_first=True)
            await asyncio.sleep(0.05)
            server.close()
            await server.wait_closed()
            return got, resent
        got, resent = asyncio.run(run())
        self.assertEqual(resent, 1, 'the NAKed frame came again')
        self.assertEqual([r.code for r in got], ['GLU', 'A1C'])

    def test_mc_04_hl7_results_and_its_ack(self):
        got = hl7.results(sim.HL7_ORU)
        self.assertEqual([(r.code, r.value, r.unit, r.flag) for r in got],
                         [('718-7', '11.2', 'g/dL', 'L'), ('6690-2', '7.4', '10*3/uL', 'N')])
        self.assertEqual((got[0].sample, got[0].machine, got[0].patient), ('260413', 'CBC5^SterlingLab', 'PT-1009'))
        a = hl7.ack(sim.HL7_ORU)
        self.assertIn('MSA|AA|MSG00031', a)
        self.assertIn('|ACK|', a)
        self.assertIn('MSA|AE|', hl7.ack('not hl7'))

    def test_mc_05_hl7_over_mllp_each_message_acked(self):
        async def run():
            got = []
            loop = asyncio.get_running_loop()
            server = await loop.create_server(lambda: hl7.Receiver(got.extend), '127.0.0.1', 0)
            port = server.sockets[0].getsockname()[1]
            acks = await sim.send_hl7('127.0.0.1', port, [sim.HL7_ORU, sim.HL7_ORU.replace('MSG00031', 'MSG00032')])
            server.close()
            await server.wait_closed()
            return got, acks
        got, acks = asyncio.run(run())
        self.assertEqual(acks, ['MSA|AA|MSG00031', 'MSA|AA|MSG00032'])
        self.assertEqual(len(got), 4)

    def test_mc_06_noise_and_split_packets_dont_break_a_session(self):
        got = []
        r = astm.Receiver(got.extend)
        sent = []

        class T:
            def write(self, b):
                sent.append(b)
        r.connection_made(T())
        stream = b'\x00' + astm.ENQ + b''.join(astm.frames_for(sim.ASTM_SESSION)) + astm.EOT
        for i in range(0, len(stream), 7):        # arriving seven bytes at a time
            r.data_received(stream[i:i + 7])
        self.assertEqual([x.code for x in got], ['GLU', 'A1C'])
        self.assertTrue(all(b == astm.ACK for b in sent))


if __name__ == '__main__':
    unittest.main()
