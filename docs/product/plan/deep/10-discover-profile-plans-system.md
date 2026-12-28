# Deep layer 10: Discover, profile, plans, system

Under the plan's Part 4 second half, 43 screens.

---

# Discover

**Now:** a placeholder ("what it will hold"). Discover needs **verified doctors' content**, from the Pro app's Studio
(deep layer 13).

**The rules:**
- **only verified doctors** post
- **five a day**, then "You're caught up"
- no endless feed, no likes counter race, no paid placement
- doctors may not promote themselves (NMC's ethics rules bar doctors' advertising): content is education only

## T1. Today's five

**You see:** **five pieces** from verified doctors, chosen by **who you follow** and **your life stage** (her space's
stage, age band), then **You're caught up**.

**Intelligence:**
- Five picked by an open score: followed doctors first, then your stage's topics, then new and well-checked.
- **Quiet mode** (her space after a loss) removes baby content.
- Teens see only age-right content.

## SHORT. A short

**You see:** a short video with **captions**, the doctor's name and registration.

**Safety-checked before it goes out:**
- the script and captions pass the output check (no medicine doses, no false claims, no self-promotion)
- a person from the trust team reviews new doctors' first five

**Technology:**
- video hosting with adaptive streaming (a service such as Mux or Cloudflare Stream)
- captions from speech recognition, corrected by the doctor

**Built (2026-12-28), free and open source as the founder chose:** no video service. The doctor records on her own
phone (720p H.264 at about 1.5 Mbit/s, so 90 seconds stay near 18 MB), the file goes into her own folder of the private
`shorts` bucket in Supabase Storage, and it plays as a file from a link that lasts an hour (`video_player`). The
captions are her script, a line at a time, corrected by her before Send (speech recognition waits for the private AI).
Discover's For you leads with today's five (`discover_today`); the short has her captions, "For learning, not for
your own care", Follow ("never tells the doctor who you are"), Report in two taps and once, and says it has no comments.
T7 lists what you reported with the team's outcome, T9 who you follow with Unfollow, DOC has Follow and her shorts
(`screens/patient/p4_shorts_live.dart`). Said honestly: 0 verified doctors live, so no short exists yet; a stream that
adapts to a slow connection (HLS) isn't made, the one file plays as recorded.

## LIVE. Live Q&A

**You see:** a live session. You ask; **questions are grouped by topic** so the doctor picks one from each group, with a
count.

**Technology:** low-latency streaming (WebRTC broadcast through LiveKit, or LL-HLS); grouping by meaning (embeddings,
then clustering).

**Rules:** the crisis screen runs on every question; personal medical questions are redirected to "Book a visit".

## ANON. Ask anonymously

The same as H7: identifying details stripped first, on the phone and then on the server; she sees the stripped version
before sending.

## ANSWER. The answer

**You see:** the doctor's answer (text or a short), with the question as stripped. Saved to your space.

## DONE. You're caught up

**You see:** "You're caught up. See you tomorrow." There is nothing below it.

## DOC. A doctor's page

**You see:** the doctor's verified facts (F5), their shorts and answers, Follow, and Book (if they take patients).

## T6. Comments

**You see:** comments under a short.

**Screened first** for harm, abuse and false health claims (a classifier plus the output rules), **then a person
reviews** anything flagged. Teens can read but not comment (no contact with other users under 18).

## T7. Report

**You see:** **two taps**: Report → why (false health claim, harmful, abuse, other). It goes to Moderation (trust
console), and the reporter is told the outcome.

## T9. Following

**You see:** the doctors you follow, with Unfollow. Following never tells the doctor who you are.

**Needs (Discover):** verified doctors making content; video hosting (paid by storage and minutes); a moderation team.

---

# Profile

**Now:** You is built:
- the profile card
- your card
- your rules
- notifications
- the assistant
- your data (download)
- delete, sign out
- reminders
- AI and automation
- the grievance line

## PF1. Profile

**Now:** built.

## PF1b. Money, connected, help

**You see:** payments and refunds (F13–F14), your plan, your insurance (F15), connected apps (G15), help from a person
(S6).

## PF2. Personal and health details

**You see:** name, short name, birth month (locked, with "Wrong? Ask us" to correct it), gender, your space, your
health details (G8).

## PF3. Privacy and data

**You see:** your rules (built), who can see what (R6), who looked (R8), your data rights (R11).

## PF4. Notifications

**Now:** built (four kinds, quiet nights, the phone's permission).

**Change:**
- **It learns your quiet hours** from your sleep times (MD17), asking before changing them.
- **It bundles the rest**: anything not urgent arrives in a short digest at a time you choose.
- **Urgent** (your turn, a critical report released, SOS from someone, a worse check-in) is never bundled.

## PF5. Appearance and accessibility

**You see:** **Day, Night or Auto**, large text, screen reader help, reduced motion.

**Change:** **a night theme**. Today the app is soft white only. Night needs every token in `tokens.dart` to have its
night value, checked for contrast (WCAG AA). The design system gains it as a set, never screen by screen.

## PF6. AI settings

**You see:** the five permissions, each Off, Ask first or Allowed (AP, deep layer 1); what it may read (her space off
unless she turns it on); the assistant on or off (built).

## REMEMBER. What ApneDoctors remembers (NEW)

**Now:** memory with Forget (wave A).

**Change:** **every fact with its source and when it was last used**, with Edit and Delete (engine, memory).

## HOWAI. How our AI works (NEW)

**You see:** **the Care Constitution**: the rules the AI lives by, in plain words:
- the crisis screen first
- never diagnose, never a medicine, never diet numbers
- your yes for paying, sharing and messaging
- what it can read and what it never sends

Then **how we test it** (the test bench, the release gate, with the last results) and **Report a bad answer** (goes to
the trust console's safety incidents).

## PF7. Medical ID

**Now:** built (your card: blood group, allergies, conditions in your words, who to call; tilt and flip; on the phone
and in the account).

## PF8. Export and delete

**Now:** built (download it all; delete with 30 days' grace).

## S2. Switch account

**You see:** more than one account on one phone (a parent and a teen sharing a phone), each behind its own unlock.

**Technology:** each account's session is kept separately in secure storage; switching swaps the session and clears
the screen's data. Her space and the journal stay with their own account only.

## S5. App lock

**You see:** a lock when the app opens and after a few minutes away (Face ID, fingerprint, or the phone's PIN). SOS
works without unlocking.

## S6. Help from a person

**You see:** **the AI answers first** from our help pages (grounded on them only), then **Talk to a person** in one tap.
A person answers in the app.

**Technology:** a support inbox in the trust console; the support person sees only what the person shares in the chat.

## S7. Grievance officer

**You see:** the grievance officer's name and email, and a form. Under the IT Rules: **acknowledged within 24 hours,
resolved within 15 days**. The status shows here.

**Needs:** the legal blanks (the officer's name and email).

## S8. Terms and privacy

**Now:** the versioned notice (built).

**Change:** **Ask about this** on any clause, answered only from the text (G10).

---

# Plans

**Prices proposed and still waiting for the founder's yes:** Plus ₹99 a month or ₹999 a year; Family ₹199 or ₹1,999
(up to 5). **Care and safety are free on every plan.**

## L1. Plans: Free, Plus, Family

**You see:** the three plans and **which one would actually save you money**, from your own last 90 days (booking fees,
delivery fees, family members), shown as the sum. "**Free is right for you**" when it is.

## L2. Start your free week

**You see:** 7 days free; the date it ends; **we remind you 2 days before**.

## L3. Subscribe on iPhone

**Rule:** subscriptions to app features sold on iPhone must use Apple's in-app purchase (StoreKit 2). On Android, Google
Play Billing (India also allows Play's user-choice billing). Doctor visits and medicines are real-world services, so
they're paid through Razorpay, not the stores.

**Technology:** StoreKit 2 and Play Billing. A subscription service such as RevenueCat keeps one record across both
stores, or our own server checks the stores' receipts.

## L4. Welcome to Plus

**You see:** what's now on, in three lines.

## L5. Your plan

**You see:** the plan, its renewal date, the price, and Change or Cancel.

## L6. Family members

**You see:** up to 5 people on Family. Each adult accepts on their own phone (like fam).

## L7. Trial ends soon

**You see:** **two days before**, in the app and as a notification: the date, the price, Cancel.

## L8. Cancel

**You see:** **two taps, no guilt**. On iPhone and Android, cancelling happens in the store's own subscription page, so
we open it directly. Then "Cancelled. Plus stays until 14 Jan."

## L9. Renewal didn't go through

**You see:** why (from the store), and how to fix it. The stores give a grace period. **Care features keep working**,
because they're free.

## L10. Plan ended

**You see:** what's back to Free; nothing of yours is lost.

## L11. Give a month, get a month

**You see:** a code to share; when a friend subscribes, both get a month free (store offer codes or promotional offers).
No pressure, no leaderboard.

**Needs:** an Apple developer account, Google Play, prices confirmed.

---

# System

**Redone to 6d (2026-12-25, after the founder saw them):** X12 is Welcome back (G5) with its calm banner for the person
this phone remembers; X13 the a in its white disc on sky rings, "A new version is ready", Update, SOS and Medical ID;
X14 the a asleep on lilac rings, back by its time ("Back soon" without one), what still works as rows; X15 the a looking
down on peach rings, Go to Today, Go back; OFF opens from Today's offline capsule, which looks as it did.

**Live (2026-12-25, `p4_system_live.dart`; `20261225190000_app_maintenance`):** what to do next on every one, and 112 one
tap (it works without the internet).
- **X12** is what the launch gate shows after the system ends a session (GI-10): "Welcome back, Priya", why in one line,
  the number this phone remembers masked, **Sign in** brings that number to Sign in (or Use another number). It replaces
  the older Welcome back banner.
- **X13** and **X14** come from the launch check (`SessionWatch`, before anything about the account): it reads
  `app_requirements()` (anyone can, signed in or not). This build older than the platform's oldest safe version → X13,
  nothing else opens: the version needed, Open Google Play (Android), **Check again**. A pause the team set by SQL
  (`private.app_config` key `maintenance`, `{"until": …}`; shown only while still to come and at most 24 hours ahead, so a
  typo can't shut the app for days) → X14, "Back by 3:30 pm" in India, your reminders still ring, Check again. Met,
  Check again opens the app where this phone was. Can't be read: the app opens as usual (never blocked for being
  offline). This build's version is pubspec's (a test checks).
- **X15** is the router's error page (a link to a page that doesn't exist): it didn't open, nothing changed, Go to Today
  (or the start, signed out). Crash reports wait for an error tracker and the person's yes; nothing is sent.
- **OFF** opens from Today's "What works offline" under its offline line: calling 112, 108 and the helplines, your medical
  ID on this phone, reminders already set, what you opened as read last; **marking a dose, booking or sending needs the
  internet, nothing waits to sync** (said so, since there's no on-phone queue yet).
- **DONE** opens Discover, which says so when there's nothing new.

## X12. Signed out

**Now:** built (Welcome back with a calm banner when the system signed you out).

## X13. Update required

**Now:** the router has it (deep layer 1, OP0).

**Change:** the screen: what's new in one line, **Update**. SOS and the medical ID still work below it.

## X14. Down for maintenance

**You see:** when we'll be back. **SOS, the medical ID, medicines and breathing still work** from the phone.

## X15. Something went wrong

**You see:** **what to do next** ("Try again", "Go back to Today"), never a code alone, and **Send a report** if you
agree.

**Technology:** crash reports through an error tracker (Sentry has a free tier) with **no health data**. Screens and
fields are scrubbed, and reports are sent only with the person's yes.

## X16. Account on hold

**Now:** built (why, and the grievance contact).

**Change:** **how to appeal**, in the app (trust console: holds and appeals).

## OFF. Offline

**You see:** a small "offline" pill. **Medicines, the medical ID, SOS, breathing and the journal still work.** Changes
wait and **sync later**.

**Technology:**
- an on-phone database for what must work offline (medicines and today's doses, the card, her space, the journal)
- a queue of changes sent when back online
- **conflicts:** dose ticks are added, never overwritten; anything the doctor signed always comes from the server

---

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| Discover (10) | placeholder | needs verified doctors' content, video hosting, moderation |
| PF1, PF7, PF8 | built | |
| PF1b, PF2, PF3 | partly | gather into Profile |
| PF4 Notifications | built | learned quiet hours, digest |
| PF5 Appearance | partly | the night theme as a token set |
| PF6 AI settings | partly | five permissions |
| REMEMBER | partly | source and last use |
| HOWAI | new | the Care Constitution, test results, report |
| S2 Switch account | new | separate sessions |
| S5 App lock | new | biometrics, SOS without unlock |
| S6 Help | new | AI first from help pages, then a person |
| S7 Grievance | built (line) | form and status; legal blanks |
| S8 Terms | built | ask about this |
| Plans (11) | new | store billing; prices to confirm |
| X12, X16 | live | |
| X13, X14, X15 | live | crash reports with consent (an error tracker) |
| OFF Offline | live | on-phone database and sync (doses marked offline) |
