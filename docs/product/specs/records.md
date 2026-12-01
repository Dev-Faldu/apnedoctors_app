# Your records (wave G, part 1)

The blueprint's wave G is records and family. ABHA (make or link it, records from hospitals through ABDM consent) needs a
registered company, so this part builds what needs none, from the canvas rows R1–R11, M9 and the fam records boards.

**The rules**
- We copy; we never interpret. A paper's values are typed as printed, with the lab's printed range and the lab's own
  mark ("Lab marked: low"); the screen adds no words of its own about what a value means ("Flags and ranges are the
  lab's. We don't explain or interpret reports. Ask your doctor."). The bar only places the value in the lab's range.
- Readings have no verdicts: no bands, no colours that judge. Vaccines come from the doctor or the vaccination centre:
  we never make a schedule (India's schedule waits for a paediatrician's review).
- Photos live in a private bucket, in the person's own folder (`records/<id>/<record>-<n>.<ext>`), open through links
  that last a minute, and go when the account is erased (the daily erase empties `pro-docs` then `records` first).
- A reminder for a vaccine due never names it on the lock screen ("A note for you. Something is due next week.").

| ID | Case | Handled |
|---|---|---|
| RC-01 | One thread | visits that happened (with "Prescription" when the doctor signed one), papers, vaccines given, newest first, by month; chips (all, visits, papers, vaccines); tiles for your health ID, readings and vaccines; each item opens (a visit with a plan opens your plan); for you or a person you manage; read again on the way back |
| RC-03 | Search the way you remember it | "that BP report from summer": summer as April to June (monsoon July to September, winter December to February), month names, visits or vaccines as a kind, every other word looked for inside each paper (its values too); says how it understood it |
| RC-04 | A paper, as printed | kind, name, lab or hospital, doctor, the date on it (never the future); up to 5 photos or PDFs (10 MB, refused on the phone first); values with name, value, unit, the lab's range and the lab's mark; saved only once every photo is up; the paper shows its values with the range bar and the lab's marks, opens each photo, Ask a doctor, delete after a yes |
| RC-05 | Vaccines | due (as set, with Book) and done (with when and where); add one you had or one that's due (up to 25 years on), dose n of m when printed; reminders a week before and on the day at 9:30 am |
| RC-06 | Readings | blood pressure (top and bottom, top always higher), sugar (with fasting, after food or any time), pulse; a tap steps by one, a long press by ten, never past what the server accepts; the chart as dots over time (blood pressure as a line from bottom to top), the last ten listed |
| RC-07 | Delete | a paper and its photos; nobody deletes or changes another person's |
| RC-08 | For the people you manage | their own thread, papers, vaccines and readings, only through you |
| RC-09 | Health ID | from your emergency card: blood group, allergies, what a doctor told you, call first; Change it on your card; ABHA said honestly |
| RC-10 | Erased with the account | the account waits until its photos are gone, then everything goes |

**Server:** migration `20261206090000_records` (`records`, `vaccines`, `readings`, the `records` bucket and its
policies; `my_records`, `save_record`, `delete_record`, `save_vaccine`, `delete_vaccine`, `add_reading`,
`delete_reading`; the daily erase waits for both folders), tests in `supabase/tests/test_records.py`; the
`erase-accounts` function empties both buckets (deploy it after the migration).

**App:** `lib/features/records/` (`records.dart`, `records_screens.dart`), routes under `/care/records`, the entry on
Care, vaccine reminders in `reminders.dart`.

## Still to build
Reading a photo for you (on-device text recognition, you check every value before saving), ABHA and records from
hospitals (a registered company), share with any doctor for 30 minutes (a page for doctors not on ApneDoctors), who
looked (with fam, next), letters from your doctor, devices (Health Connect and HealthKit), reports released by labs with
the doctor's note.
