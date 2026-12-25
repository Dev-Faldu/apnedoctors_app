"""The ApneDoctors bridge (deep 20 section 3).

A small program on a box at the lab, clinic or hospital that speaks each machine's own language, only with the lab's
permission and through the machine's own interface (never around a maker's lock). Each reading is kept exactly as the
machine printed it (value, unit, range, flag), never converted or judged, queued on the box until the server has it,
and sent signed by the bridge's own key.
"""
