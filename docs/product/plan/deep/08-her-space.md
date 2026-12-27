# Deep layer 8: her space

Under the plan's "Her space (runs on her phone)", 15 screens. Much is built (her space home and in depth,
`lib/features/her/`, deployed):
- her rhythm only from her logs
- log today, first period, tell someone, worth a doctor's look
- where you are now, trying, pregnant week by week, after the birth, gentle days after a loss, her changes
- yours only yours, the safe circle

**Decided by the founder (2026-12-22), replacing the two foundations below:**
1. **Kept private in her account, on our server** (founder: "for training ai and automations i need some data from all
   the her space right soo make it like that"). Only she can open it; never in the fam view; never her parent's under
   18; never sold or used for ads; the assistant doesn't read it. Her data helps make ApneDoctors better only through
   the opt-in "Help make ApneDoctors better" (consent purpose `improve`, her name taken off, off unless she turns it on,
   the same switch in her rules and in H13). DPDP needs specific consent for each purpose, so nothing trains on it
   without that yes; nothing trains on anything yet. The screens say "Only you can see this", never "This never leaves
   your phone".
2. **Woman now, Aadhaar soon** (founder's choice). Anyone who chose Woman in About you opens it now; the Aadhaar check
   goes at the door once UIDAI's certificate is in (one switch: `update private.switches set is_on = true, changed_at
   = now() where name = 'her_needs_aadhaar';`). An Aadhaar answer on file always wins (F or T opens, M doesn't).
   Wherever women meet other women (none built yet) always needs the check. Migration `20261208090000_her_space_open`
   (HO-01–HO-06 in `specs/her-space.md`). Someone who chose Transgender or "I'd rather not say" gets their own space on
   Today, never a door that says "for women".

Built in Porcelain on the live service: `apps/patient/lib/screens/patient/p3_her_live.dart` (H2, H1, H3–H14; H7 and H15
say they switch on soon; journeys J-66–J-78).

**The plan's earlier proposal, kept for history (not built):**

## How "runs on her phone" would have worked

- **Storage:** an encrypted database on the phone (SQLite with SQLCipher), with the key in the Keychain or Keystore,
  released by her space's own lock.
- **Predictions on the phone:** the rhythm code that runs on the server today moves to Dart (the same rules: her
  length after two cycles, gaps of 15–60 days, her last six; "about N days").
- **A new phone:** an **encrypted backup** she can turn on. It's encrypted on the phone with a key from her passphrase
  before it leaves, so we can't read it. Without a backup, a new phone starts empty, and she is told this when she turns
  her space on.
- **What leaves the phone:** nothing, unless she chooses it:
  - sharing with a doctor (a summary she sees first)
  - a question she asks anonymously
  - the backup, encrypted
- **Moving what's built:** the server tables (`her_periods`, `her_days`, `her_logs`, `her_life`) are copied to the
  phone once, then erased from the server with her yes.

---

## H2. Turn on her space (NEW)

**You see:** what it is, the promise **"This never leaves your phone"**, and **its own lock** (face, fingerprint or a PIN
of its own). Then the backup choice. Then where she is (H8).

**Rules:**
- Anyone can turn it on (the plan), whatever gender they chose.
- Parts that meet other women (circles, women's live sessions) keep a check of their own (deep layer 1, GN).
- Under 18: the age-right parts only (built: nothing adult under 18).

**Edge cases:**
- H2-01: no lock on the phone at all. A PIN of her space's own.
- H2-02: forgot the PIN. Without a backup there's no way back in, by design; with a backup, restore with the
  passphrase.

**Said honestly (2026-12-28):** her space is kept private in her account (the founder's decision, 2026-12-22), so a lost phone loses nothing
and no backup passphrase is needed. Her space's own lock (H2-01, H2-02) waits for `local_auth`; it says switches on
soon.

---

## H1. The lotus

**Now:** built as **her rhythm** (a ring of day dots with her day in the middle; one tap for started or ended; strong
days from her own logs). The lotus was replaced by the ring in the one icon set (founder, 2026-11-30).

**Change:** **cycle predictions are worked out on the phone**, with "**This never leaves your phone**" under the ring.

---

## H3. Log today

**Now:** built (flow, cramps, what she used, how's today, an ovulation test when trying).

**Change:** stored on the phone.

---

## H4. First period

**Now:** built ("It's here, you're okay", what's happening and what to use).

**Needs:** a gynaecologist's review (`gynaeReview` lines).

---

## H5. Tell someone

**Now:** built (a message drafted for Mumma in her words, sent by her on WhatsApp or as a text).

---

## H6. Worth a doctor's look

**Now:** built (signs from a fixed list; 108; Find → women's health).

**Change:** **when what she logs matches rules set by gynaecologists**, it suggests a woman doctor. The rules run on
the phone (for example, very heavy flow logged for 3 cycles, or no period logged for 90 days when not pregnant or after a
birth). **No diagnosis:** "This is worth showing a doctor", with a woman doctor's tokens.

**Needs:** the gynaecologists' rule set (each rule written and signed off).

---

## H7. Ask anonymously

**You see:** ask a question. **Identifying details are stripped before a doctor sees it:**
- her name, numbers, places and dates are replaced on the phone
- a second check on the server removes anything left
- she sees the stripped version before it's sent

A verified woman doctor answers; the answer comes back to her space only.

**Rules:**
- The crisis screen runs on the question first.
- Under 18 is allowed (it's anonymous and goes to a verified doctor), with the safe circle shown.

**Needs:** verified women doctors willing to answer.

---

## H8. Where are you right now?

**Now:** built (stages: just care, trying, pregnant, after a birth, her changes; I lost my pregnancy).

**Change:** **the life stage she picks sets the whole space**, including what Today and Discover show her (H11's quiet
mode is part of this).

---

## H9. Fertile days

**Now:** built (a guess from her own two or more cycles, always "a guess, not a promise. It isn't birth control").

**Change:** **only if she turns them on.** Off by default for every stage except trying, where it is offered (still a
choice).

---

## H10. After birth

**Now:** built (her week, low → Tele-MANAS; 112 and Tele-MANAS always one tap away).

---

## H11. Pregnancy loss

**Now:** built (pregnancy put away at once, due date gone, gentle for 60 days, a message for her).

**Change: quiet mode across the app.** Baby content stops **everywhere** in the app: Discover, Today, fam suggestions
and ads (we have none). The phone holds a "quiet" flag that every screen reads. It never sends why to the server; the
server only ever sees "quiet: on".

---

## H12. Menopause

**Now:** built as her changes (four a day, the week as dots, her cycles, share as text).

**Change:** **changes written down to take to a doctor**: a one-page summary she can show or share, from her own logs
only.

---

## H13. Yours, only yours

**Now:** built (the lock screen, the promises, delete all my cycle data).

**Change:** the promises match the phone model: what's on the phone, what's backed up (encrypted), what has ever left,
and **Delete everything** (phone and backup).

---

## H14. Your safe circle

**Now:** built (181, 112, 14416; 1098 first under 18; one tap to call).

**Change:** her own trusted people too (from her contacts, kept on the phone), with a ready "I need you" message she
sends herself.

---

## H15. The period kit

**You see:** a period kit **delivered in a plain box**:
- the pharmacy partner's products, chosen by her
- the sender name on the box is neutral
- the order is in her space only, not in Care's order list
- payment shows a neutral name on her bank statement where the payment provider allows

**Needs:** a pharmacy partner willing to send plain boxes; Razorpay.

---

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| Foundation | **in her account, private; Woman now, Aadhaar at the door later** (founder, 2026-12-22; `20261208090000_her_space_open` live, J-79) | the Aadhaar switch once UIDAI's certificate is in |
| H2 Turn on | built (Porcelain, live) | its own lock with face or fingerprint: soon |
| H1 Rhythm | built (Porcelain, live) | |
| H3 Log today | built (Porcelain, live) | |
| H4 First period | built | gynaecologist review |
| H5 Tell someone | built | |
| H6 Worth a look | built | gynaecologists' rules on the phone |
| H7 Ask anonymously | new | stripped twice; needs women doctors |
| H8 Where are you | built | sets the whole app |
| H9 Fertile days | built | only if turned on |
| H10 After birth | built | |
| H11 Loss | built | quiet mode everywhere |
| H12 Menopause | built (her changes) | a doctor's one-pager |
| H13 Yours only | built | the phone model's promises |
| H14 Safe circle | built | her own people |
| H15 Period kit | new | plain box; needs a pharmacy |
