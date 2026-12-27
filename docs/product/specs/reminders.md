# Reminders on this phone (wave B, part 1)

The blueprint's wave B is "on your lock screen". Push from our server needs a Firebase project (the founder's to make),
so this part builds what needs none: reminders set **on the phone itself**, which come even without the internet.

**The rules**
- The lock screen never names a medicine, a doctor or a place: "Your 8:30 one." / "Token 4 at 10:30 am." Android shows
  the private version only when the phone is unlocked (visibility private).
- Quiet nights (10 pm to 7 am) and the kinds switched off in notifications are kept; nothing is moved to another time.
- Reminders are inexact (the phone may bunch them by a few minutes to save battery): no exact-alarm permission asked.
- Only your own medicines remind you. Ba's missed doses reach you through the automation (AU-06), not three
  reminders a day.

| ID | Case | Handled |
|---|---|---|
| RE-01 | Medicine moments | every moment still to come in the next 3 India days, at your own meal times; never one already past; one reminder per moment ("Your 8:30 ones.") |
| RE-02 | Marked or later | a moment already marked has none; Later reminds at its own time ("Your later one.") |
| RE-03 | Tokens | the evening before at 7 pm ("Token 4 tomorrow, 10:30 am." · Be there by) and an hour before; none for cancelled or past tokens |
| RE-04 | Quiet nights, switched off | 10 pm–7 am stays quiet and is counted ("2 fall in quiet nights"); medicine times or visits off: none of that kind |
| RE-05 | Keeping them right | set when Today opens and whenever the app comes back; again after a dose is marked, Later, your day changes, or a token is booked, moved or cancelled (also from Ask); stable ids, so nothing doubles; at most 60, in time order; if anything can't be read, the ones already set stay |
| RE-06 | You → Reminders | what comes next, "Turn on notifications" when the phone says no, a test reminder, the honest line that taps from our server come next |
| RE-07 | A tapped reminder | opens your medicines or your care, also when the app was closed |
| RE-08 | Native setup | Android: desugaring, the boot receiver (reminders come back after a restart), a white status-bar a; iOS: the notification delegate. Not built or run on a device from the cloud (no Android SDK, no Mac): check on a phone before release |

**Said honestly (2026-12-28):** RE-07 and RE-08 need a real phone: a reminder tapped with the app closed and the native
setup are checked on a device before release (no Android emulator or Mac in the cloud).

## Still waiting
Push (a Firebase project): a doctor calling you in, Handled for you, your turn on the lock screen as a live activity,
widgets (need a phone or a Mac to build), Safety mode (opt-in background location, the founder's call).
