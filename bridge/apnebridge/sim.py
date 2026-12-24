"""Simulators of the machines, for tests and for trying the bridge without a lab: an ASTM analyser that sends a
result session over TCP (and resends a frame on NAK), and an HL7 sender over MLLP that waits for each ACK."""
from __future__ import annotations

import asyncio

from . import astm, hl7

# A sample session as an analyser sends it: header, patient, order (sample 260412), two results (glucose and HbA1c).
ASTM_SESSION = [
    'H|\\^&|||Analyser^ChemLab 200^SN4471|||||||P|LIS2-A2|20261224101500',
    'P|1||PT-1009||',
    'O|1|260412||^^^GLU\\^^^A1C|R||||||N||||Serum',
    'R|1|^^^GLU^Glucose, fasting|112|mg/dL|70-99|H||F||||20261224101400',
    'R|2|^^^A1C^HbA1c|6.1|%|4.0-5.6|H||F||||20261224101420',
    'L|1|N',
]

HL7_ORU = '\r'.join([
    'MSH|^~\\&|CBC5|SterlingLab|APNEDOCTORS|APNE|20261224103000||ORU^R01|MSG00031|P|2.5.1',
    'PID|1||PT-1009||Sharma^Kamla',
    'OBR|1|ORD-77|260413|58410-2^CBC panel^LN',
    'OBX|1|NM|718-7^Hemoglobin^LN||11.2|g/dL|12.0-15.5|L|||F|||20261224102900',
    'OBX|2|NM|6690-2^WBC^LN||7.4|10*3/uL|4.5-11.0|N|||F|||20261224102900',
]) + '\r'


async def send_astm(host: str, port: int, records=ASTM_SESSION, corrupt_first: bool = False) -> int:
    """Sends a session; returns how many frames had to be sent again after a NAK."""
    reader, writer = await asyncio.open_connection(host, port)
    resent = 0
    writer.write(astm.ENQ)
    await writer.drain()
    assert await reader.readexactly(1) == astm.ACK
    for i, f in enumerate(astm.frames_for(records)):
        out = f
        if corrupt_first and i == 0:
            out = f[:-4] + b'00' + f[-2:]     # a wrong checksum, as a noisy line would make it
        while True:
            writer.write(out)
            await writer.drain()
            answer = await reader.readexactly(1)
            if answer == astm.ACK:
                break
            resent += 1
            out = f
    writer.write(astm.EOT)
    await writer.drain()
    writer.close()
    await writer.wait_closed()
    return resent


async def send_hl7(host: str, port: int, messages=(HL7_ORU,)) -> list[str]:
    """Sends each message and waits for its ACK; returns the ACKs' MSA segments."""
    reader, writer = await asyncio.open_connection(host, port)
    acks = []
    for m in messages:
        writer.write(hl7.mllp(m))
        await writer.drain()
        raw = await reader.readuntil(hl7.FS + hl7.CR)
        text = raw[1:-2].decode()
        acks.append(next(s for s in text.split('\r') if s.startswith('MSA')))
    writer.close()
    await writer.wait_closed()
    return acks
