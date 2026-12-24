"""DICOM: the bridge as a C-STORE receiver (a storage SCP), as imaging machines and PACS send studies.

Each image is kept privately on the box, in the bridge's own folder, named by its UIDs only when they are UIDs (digits
and dots), so a machine can never write outside it. When an association ends, each study it carried becomes one item
for the server: who sent it, the accession number (which matches the order), the study's UID, modality, description,
date, how many series and images. The pixels stay on the box.
"""
from __future__ import annotations

import os
import re
import threading
import uuid
from typing import Callable

from pynetdicom import AE, StoragePresentationContexts, evt

UID = re.compile(r'^[0-9.]{1,64}$')
SUCCESS, OUT_OF_RESOURCES = 0x0000, 0xA700


def _uid(value, fallback: str) -> str:
    v = str(value or '').strip()
    return v if UID.match(v) and '..' not in v else fallback


class Receiver:
    def __init__(self, store: str, on_study: Callable[[dict], None], ae_title: str = 'APNEBRIDGE'):
        self.store = os.path.abspath(store)
        self.on_study = on_study
        self.ae = AE(ae_title=ae_title)
        self.ae.supported_contexts = StoragePresentationContexts
        self._studies: dict[int, dict[str, dict]] = {}
        self._lock = threading.Lock()
        self.server = None

    def _stored(self, event) -> int:
        ds = event.dataset
        ds.file_meta = event.file_meta
        study = _uid(getattr(ds, 'StudyInstanceUID', ''), 'unknown-study')
        sop = _uid(getattr(ds, 'SOPInstanceUID', ''), f'image-{uuid.uuid4().hex}')
        folder = os.path.join(self.store, study)
        path = os.path.join(folder, f'{sop}.dcm')
        if os.path.commonpath([self.store, os.path.abspath(path)]) != self.store:
            return OUT_OF_RESOURCES
        try:
            os.makedirs(folder, exist_ok=True)
            ds.save_as(path, enforce_file_format=True)
        except OSError:
            return OUT_OF_RESOURCES
        with self._lock:
            per = self._studies.setdefault(id(event.assoc), {})
            s = per.setdefault(study, {
                'protocol': 'dicom',
                'machine': event.assoc.requestor.ae_title.strip(),
                'study_uid': study,
                'accession': str(getattr(ds, 'AccessionNumber', '') or ''),
                'modality': str(getattr(ds, 'Modality', '') or ''),
                'description': str(getattr(ds, 'StudyDescription', '') or ''),
                'study_date': str(getattr(ds, 'StudyDate', '') or ''),
                'patient': str(getattr(ds, 'PatientID', '') or ''),
                'series': set(),
                'images': 0,
            })
            s['series'].add(_uid(getattr(ds, 'SeriesInstanceUID', ''), 'unknown-series'))
            s['images'] += 1
        return SUCCESS

    def _ended(self, event):
        with self._lock:
            per = self._studies.pop(id(event.assoc), {})
        for s in per.values():
            self.on_study({**s, 'series': len(s['series'])})

    def start(self, host: str = '0.0.0.0', port: int = 11112):
        handlers = [(evt.EVT_C_STORE, self._stored), (evt.EVT_RELEASED, self._ended), (evt.EVT_ABORTED, self._ended)]
        self.server = self.ae.start_server((host, port), block=False, evt_handlers=handlers)
        return self.server.server_address[1]

    def stop(self):
        if self.server is not None:
            self.server.shutdown()
            self.server = None
