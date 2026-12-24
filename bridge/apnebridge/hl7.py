"""HL7 v2 over MLLP, as analysers and hospital systems send results: each message framed as VT … FS CR; segments
split by CR, fields by the field separator MSH names (MSH-1), components by MSH-2's first character. The bridge
answers every message with an ACK (MSA|AA, or AE when it can't read it) and reads ORU^R01 results from OBR and OBX."""
from __future__ import annotations

import asyncio
import datetime
from typing import Callable

from .reading import Reading

VT, FS, CR = b'\x0b', b'\x1c', b'\x0d'


def mllp(message: str) -> bytes:
    return VT + message.encode('utf-8') + FS + CR


def segments(message: str) -> list[list[str]]:
    lines = [s for s in message.replace('\n', '\r').split('\r') if s]
    if not lines or not lines[0].startswith('MSH'):
        raise ValueError('not an HL7 message')
    sep = lines[0][3]
    return [s.split(sep) for s in lines]


def _msh(segs: list[list[str]]) -> list[str]:
    return segs[0]


def ack(message: str, ok: bool = True, now: datetime.datetime | None = None) -> str:
    """The ACK for a message: its control id back in MSA-2, AA when it was read, AE when it wasn't."""
    try:
        segs = segments(message)
        msh = _msh(segs)
        sep, enc = message.lstrip()[3], msh[1]
        control = msh[9] if len(msh) > 9 else ''
        sender = msh[2:4] if len(msh) > 3 else ['', '']
        version = msh[11] if len(msh) > 11 else '2.5.1'
    except ValueError:
        sep, enc, control, sender, version = '|', '^~\\&', '', ['', ''], '2.5.1'
        ok = False
    stamp = (now or datetime.datetime.now()).strftime('%Y%m%d%H%M%S')
    msh_out = sep.join(['MSH', enc, 'APNEBRIDGE', '', *sender, stamp, '', 'ACK', 'A' + control, 'P', version])
    msa = sep.join(['MSA', 'AA' if ok else 'AE', control])
    return msh_out + '\r' + msa + '\r'


def results(message: str) -> list[Reading]:
    """ORU^R01's results: each OBX under the OBR (the order, its placer or filler number as the sample) before it."""
    segs = segments(message)
    msh = _msh(segs)
    comp = msh[1][0] if len(msh) > 1 and msh[1] else '^'
    machine = comp.join(x for x in msh[2:4] if x) if len(msh) > 3 else ''
    patient = sample = ''
    out: list[Reading] = []
    for s in segs:
        get = lambda i: s[i] if len(s) > i else ''  # noqa: E731
        if s[0] == 'PID':
            patient = get(3).split(comp)[0]
        elif s[0] == 'OBR':
            sample = (get(3) or get(2)).split(comp)[0]
        elif s[0] == 'OBX':
            test = get(3).split(comp)
            out.append(Reading(protocol='hl7', machine=machine, sample=sample, code=test[0],
                               name=test[1] if len(test) > 1 else '', value=get(5), unit=get(6).split(comp)[0],
                               range=get(7), flag=get(8), status=get(11), at=get(14), patient=patient))
    return out


class Receiver(asyncio.Protocol):
    """The listening side of an MLLP link: one ACK per message, results handed on once ACKed."""

    def __init__(self, on_message: Callable[[list[Reading]], None]):
        self.on_message = on_message
        self.buf = b''
        self.transport: asyncio.Transport | None = None

    def connection_made(self, transport):
        self.transport = transport

    def data_received(self, data: bytes):
        self.buf += data
        while True:
            start = self.buf.find(VT)
            end = self.buf.find(FS + CR, start + 1)
            if start < 0 or end < 0:
                return
            text = self.buf[start + 1:end].decode('utf-8', errors='replace')
            self.buf = self.buf[end + 2:]
            try:
                got = results(text)
                ok = True
            except ValueError:
                got, ok = [], False
            if self.transport is not None:
                self.transport.write(mllp(ack(text, ok)))
            if ok:
                self.on_message(got)
