"""One result as a machine sent it. Nothing is converted, rounded or judged: the value, unit, range and flag are the
machine's own text, and the test code is the machine's own until a person-confirmed mapping names its LOINC code."""
from __future__ import annotations

import dataclasses
import datetime


@dataclasses.dataclass(frozen=True)
class Reading:
    protocol: str                 # 'astm', 'hl7', 'dicom', 'file'
    machine: str                  # the machine as it names itself (maker^model^serial, or the bridge's own name)
    sample: str                   # the specimen or accession id as the machine sent it (matches the order)
    code: str                     # the machine's own test code
    name: str = ''                # the machine's own test name, when it sends one
    value: str = ''               # as printed, never converted
    unit: str = ''
    range: str = ''               # the machine's or lab's reference range, as printed
    flag: str = ''                # the machine's own flag (H, L, A, …), as printed; never ours
    status: str = ''              # the machine's result status (F final, P preliminary, C corrected, …)
    at: str = ''                  # the machine's own time stamp, as sent (YYYYMMDDHHMMSS)
    patient: str = ''             # a patient id only if the machine sent one; matching is by sample and order

    def as_dict(self) -> dict:
        return dataclasses.asdict(self)


def machine_time(stamp: str) -> datetime.datetime | None:
    """The machine's YYYYMMDD[HHMM[SS]] stamp read as written (no time zone is assumed or added)."""
    digits = ''.join(ch for ch in stamp if ch.isdigit())
    for fmt, n in (('%Y%m%d%H%M%S', 14), ('%Y%m%d%H%M', 12), ('%Y%m%d', 8)):
        if len(digits) >= n:
            try:
                return datetime.datetime.strptime(digits[:n], fmt)
            except ValueError:
                return None
    return None
