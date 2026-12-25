# The ApneDoctors bridge

A small program for a box at a lab, clinic or hospital (a Raspberry Pi class computer or the lab's Windows PC) that
speaks each machine's own language and sends what it sends to ApneDoctors (deep 20 section 3). Only with the lab's or
hospital's permission, through each machine's own interface; never around a maker's lock.

- **ASTM** (CLSI LIS1-A framing, LIS2-A2 records) over TCP or a serial line through a port server: every frame's number
  and checksum checked, NAK on a bad one, long records joined.
- **HL7 v2 over MLLP**: every message ACKed (AA, or AE when it can't be read); ORU^R01 results from OBR and OBX.
- **DICOM C-STORE**: images kept privately on the box (named only by real UIDs, never outside its folder); one item
  per study says what it is. The pixels stay on the box.
- Every result is kept exactly as the machine printed it (value, unit, range, flag, status, its own clock), never
  converted or judged.
- The box makes its own **Ed25519 key** once (an owner-only file) and signs every request over its exact bytes; an
  **outbox** on the box keeps each item until the server says it kept that id.

```bash
pip install -r bridge/requirements.txt
python -m apnedoctors_bridge key                    # make the box's key once and print its public half
python -m apnedoctors_bridge pair KM7Q1H3P "Lab bench box"   # the one-time code from Your machines → Connect a machine
python -m apnedoctors_bridge run bridge.json        # listen and send every 30 s
python -m apnedoctors_bridge simulate astm 127.0.0.1 5001    # a made-up machine, for trying it (never real people)
```

Tests against simulators of each machine (MC-01 … MC-13): `python3 -m unittest discover -s bridge/tests -v`.
The server side is `supabase/functions/bridge-ingest` and the migration `20261224120000_machines`.
