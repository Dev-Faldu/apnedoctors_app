"""ASTM, as lab analysers speak it: CLSI LIS1-A framing (ENQ, framed text with a frame number and checksum, ACK or
NAK each frame, EOT) and LIS2-A2 records (H header, P patient, O order, R result, C comment, L terminator).

The bridge is the receiver (the LIS side): it answers ENQ with ACK, checks every frame's number and checksum, answers
ACK or NAK, joins intermediate frames (ETB) into whole records, and hands each message's results on when EOT ends it.
"""
from __future__ import annotations

import asyncio
import dataclasses
from typing import Callable, Iterable

from .reading import Reading

ENQ, ACK, NAK, EOT = b'\x05', b'\x06', b'\x15', b'\x04'
STX, ETX, ETB, CR, LF = 0x02, 0x03, 0x17, 0x0D, 0x0A
MAX_TEXT = 240        # characters of record text per frame (LIS1-A allows 247 bytes a frame in all)


def checksum(body: bytes) -> bytes:
    """The two hex digits after ETX or ETB: the sum of every byte from the frame number through ETX/ETB, mod 256."""
    return f'{sum(body) % 256:02X}'.encode()


def frame(number: int, text: bytes, last: bool) -> bytes:
    body = str(number % 8).encode() + text + bytes([ETX if last else ETB])
    return bytes([STX]) + body + checksum(body) + bytes([CR, LF])


def frames_for(records: Iterable[str]) -> list[bytes]:
    """A message's records as LIS1-A frames: each record ends in CR; a long one goes over intermediate frames."""
    out: list[bytes] = []
    n = 1
    for record in records:
        data = (record + '\r').encode('latin-1')
        chunks = [data[i:i + MAX_TEXT] for i in range(0, len(data), MAX_TEXT)] or [b'']
        for k, chunk in enumerate(chunks):
            out.append(frame(n, chunk, last=k == len(chunks) - 1))
            n = (n + 1) % 8
    return out


class FrameError(ValueError):
    pass


def read_frame(raw: bytes, expected: int) -> tuple[bytes, bool]:
    """Checks one frame (STX … CR LF) and returns its text and whether it ends a record (ETX). Raises FrameError on a
    wrong number, a wrong checksum or a broken frame: the receiver answers NAK and the sender sends it again."""
    if len(raw) < 7 or raw[0] != STX or raw[-2:] != bytes([CR, LF]):
        raise FrameError('broken frame')
    end = raw[-5]
    if end not in (ETX, ETB):
        raise FrameError('no end of text')
    body = raw[1:-4]
    if raw[-4:-2] != checksum(body):
        raise FrameError('checksum')
    if body[:1] != str(expected % 8).encode():
        raise FrameError('frame number')
    return body[1:-1], end == ETX


@dataclasses.dataclass
class Delims:
    field: str = '|'
    repeat: str = '\\'
    component: str = '^'
    escape: str = '&'


def header_delims(h: str) -> Delims:
    """LIS2-A2: the header names its own delimiters in its first characters (H|\\^&)."""
    if len(h) >= 5 and h[0] == 'H':
        return Delims(h[1], h[2], h[3], h[4])
    return Delims()


def results(records: list[str], machine_name: str = '') -> list[Reading]:
    """LIS2-A2 records to readings, each result under the order (sample) and patient it came after."""
    if not records:
        return []
    d = header_delims(records[0])
    machine = machine_name
    patient = sample = ''
    out: list[Reading] = []
    for rec in records:
        f = rec.split(d.field)
        kind = f[0][-1:] if f and f[0] else ''
        get = lambda i: f[i] if len(f) > i else ''  # noqa: E731
        if kind == 'H':
            # H|\^&|||sender name^…  : field 5 (index 4) names the analyser
            machine = machine_name or get(4)
        elif kind == 'P':
            patient = get(2) or get(3)
        elif kind == 'O':
            sample = get(2).split(d.component)[0]
        elif kind == 'R':
            test = get(2).split(d.component)
            # R-3 universal test id: ^^^local code^… (component 4 is the analyser's own code; a fifth, when sent,
            # is the analyser's own name for it)
            code = test[3] if len(test) > 3 and test[3] else next((c for c in test if c), '')
            name = test[4] if len(test) > 4 else ''
            out.append(Reading(protocol='astm', machine=machine, sample=sample, code=code, name=name,
                               value=get(3), unit=get(4), range=get(5), flag=get(6), status=get(8), at=get(12),
                               patient=patient))
    return out


class Receiver(asyncio.Protocol):
    """The LIS side of a LIS1-A link over TCP (a serial line through a port server works the same way)."""

    def __init__(self, on_message: Callable[[list[Reading]], None], machine_name: str = ''):
        self.on_message = on_message
        self.machine_name = machine_name
        self.buf = b''
        self.expected = 1
        self.partial = b''
        self.records: list[str] = []
        self.transport: asyncio.Transport | None = None

    def connection_made(self, transport):
        self.transport = transport

    def _send(self, b: bytes):
        if self.transport is not None:
            self.transport.write(b)

    def data_received(self, data: bytes):
        self.buf += data
        while self.buf:
            first = self.buf[:1]
            if first == ENQ:
                self.buf = self.buf[1:]
                self.expected, self.partial, self.records = 1, b'', []
                self._send(ACK)
            elif first == EOT:
                self.buf = self.buf[1:]
                if self.records:
                    self.on_message(results(self.records, self.machine_name))
                self.records, self.partial = [], b''
            elif self.buf[0] == STX:
                end = self.buf.find(bytes([CR, LF]))
                if end < 0:
                    return                    # the rest of the frame is still coming
                raw, self.buf = self.buf[:end + 2], self.buf[end + 2:]
                try:
                    text, last = read_frame(raw, self.expected)
                except FrameError:
                    self._send(NAK)
                    continue
                self.expected = (self.expected + 1) % 8
                self.partial += text
                if last:
                    for rec in self.partial.decode('latin-1').split('\r'):
                        if rec:
                            self.records.append(rec)
                    self.partial = b''
                self._send(ACK)
            else:
                self.buf = self.buf[1:]       # noise between frames is ignored
