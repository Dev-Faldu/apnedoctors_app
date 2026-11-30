# ApneDoctors: screens

The full patient screen list (by journey step, with IDs) is the founder's private Claude Doc. This file
tracks what is built in this repo. `[x]` built · `[ ]` to build.

## Patient app

### Getting in
- [x] App icon (vermilion "a" with ink eyes on paper)
- [x] Native splash (paper, the "a" at scale 1)
- [x] Opening: splash with alpana, the name writing itself (`N00Splash`)
- [x] Hand-off into Welcome (`N00Splash`)
- [x] Welcome (`N01Welcome`)
- [x] GS1 · G3 Get started: your phone number (`G03GetStarted`, reference)
- [x] GS2 · G4 Code (`G04Code`, reference)
- [x] GS3 · G7 About you: name, birth month and year or age, gender (`G05AboutYou`, reference); saves live
- [x] G12 See you at 13 (in About you, and at launch while this phone is locked)
- [ ] Google sign-in (keys from the founder)
- [x] GS4 · G11 A parent's yes: ask, send (WhatsApp or text), waiting, yes, not this time, ran out, welcome to 18,
      and the parent's answer (no board); the parent's side waits on the `parent_answers` migration deploy
- [x] GS5 · G10 Your health, your rules, and the privacy notice (`G06Consent`, reference); saves live
- [x] GS6 your space, the welcome: her space, his space, your space, each a ring of dots in its colour with a lock;
      a small ring on the gender step; her space women-only through the Aadhaar offline check (`verify-woman`); saving waits on the deploys
- [x] GS7 your emergency card: a collectible you build answer by answer (blood drops, allergy and doctor stickers,
      who to call on its back), make yours (five colours, tilt, flip), saved with a shine; kept on the phone and in the
      account
- [x] GS7b your card, from your words: say it (type or the keyboard's mic), see what was heard, put it on the card;
      works once `AI_API_KEY` is in Supabase
- [x] GS8 notifications: her own lock screen, alive (taps dropping in, the private one "A note for you."), what can tap
      you, quiet nights; finishes setup ("you're in."); saving waits on the deploys
- [x] The way in (two rings of dots arrive round the a, then it opens like a portal onto Today)

### Today and the assistant ([spec](specs/today.md))
- [x] Today, a place page on soft white: the date and the part of the day, the greeting with the a beside it, the ink
      Ask card and its chips, "for you" (her ring, your card, SOS; his: card, Report, SOS), the SOS sheet, the ink bar
      with the vermilion Ask button; places not built yet say what they'll hold
- [x] The Ask sheet: the assistant (the `ask` edge function: crisis screen first, replies checked); waits on the deploy
      and the NVIDIA key
- [x] Your card, to show (tilt and flip)
- [ ] Discover, Fam, Care; his space and your space homes

### Her space ([spec](specs/her-space.md))
- [x] HS1 her space (home): her ring of day dots with her day in the middle, period started/ended (or a day she picks, with an undo),
      how's today, her safe circle; opens from "your space is ready"; saving waits on the deploys
- [ ] Log today in full, first period, ask privately, worth a doctor's look, yours only, period kit
- [x] Sign in (returning, SI1 · G6) and its code (SI2): never creates an account, never says who has one; Google
      waits on the founder's keys
- [x] Welcome back (WB1 · G5): the pass, Continue, Use another account, Not you? Remove, the signed-out-for-safety
      banner
- [x] After the code: the account decides (setup step, Today, on hold, set to be deleted, see you at 13); Opening your
      account with Try again
- [x] You ([spec](specs/you.md)): profile card, your card, your rules, notifications, the assistant (on/off and what it
      does), your data (who looked, download it all), sign out, delete my account / take back care (30 days, then erased; the migration waits on the deploy yes)

## For doctors and partners ([spec](specs/pro.md))
- [x] PR0 · P1 partner welcome (Welcome's For doctors): the a on its sticker in a stethoscope, the four kinds
- [x] PR1 · P2 join as a partner: doctor, pharmacy, lab, hospital or clinic
- [x] PR2 their number and code (the account's phone and code screens, `Door.partner`); then the application
- [x] PR3 · P3 your details, landing on the practice card as typed (the server's own rules)
- [x] PR4 · P3 three documents: file or photo, stamped onto the card; send for checking
- [x] PR5 · P4 where it stands: sent, being checked, approved (the foil rosette), a few things to fix, not approved
- [x] PR6 · partners waiting (reviewers only, You → For the team): the queue, oldest first, who has each one
- [x] PR7 · one application: their card, what they told us, their documents (photos in the app, PDFs in the phone's
      viewer), approve / ask for changes / not approved, each confirmed in a sheet; every step logged on the server
- [x] PR8 · the verified doctor's home: Here for patients, the switch that puts them in Welcome's live count
- [x] PR9 · your practice and your hours (verified doctors): fee, clinic, city, languages, visit length; one or two times
      a day; the practice card on the doctor's home ([spec](specs/book.md))
- [ ] Homes for pharmacies, labs and hospitals; PR10 today's patients and the rest of a doctor's day

## Find and book: the first release's loop ([spec](specs/book.md))
- [ ] FB1 find a doctor
- [ ] FB2 the doctor (their page, next free times)
- [ ] FB3–FB4 book a time; booked
- [ ] FB5 your visits (Care)
