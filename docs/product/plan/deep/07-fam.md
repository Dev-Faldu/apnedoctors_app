# Deep layer 7: Fam

Under the plan's "Fam", 17 screens. Built (wave G part 2, `lib/features/fam/`, not deployed yet):
- an adult says yes on their own phone with a code they send themselves, and turns on each thing you may see (nothing
  pre-ticked)
- they change it or stop any time
- every look is in their "who looked"
- 18 and over only
- "I'm okay"

People you manage (Ba, a child) are built in find and book and medicines.

Two kinds of person in Fam, kept apart everywhere:
- **Someone with their own account** shares with you by their own choice.
- **Someone you manage** (a child, or Ba without a phone) lives inside your account, and you act for them.

---

## FAMHOME. Fam home

**Now:** built (your fam, invites still open, who looks out for you, the Fam tab on Today).

**Change:** **one thread showing what matters for each person, and quiet otherwise**:
- Ba's 9 am dose not marked
- Papa's visit tomorrow
- Mummy's report released

It's ordered by urgency (the same ranking as Today), and a person with nothing happening takes one quiet line.

---

## MEMBER. A member's page

**Now:** built (only what they share; the doses of today; opening it is logged in their who looked).

**Change:** **their next dose, next visit and latest report** at the top, as far as they share each.

---

## ADDFAM. Add to your fam

**Now:** built (the code as tiles, sent on WhatsApp or as a text, 7 days).

**Change:** **it suggests people you've already booked for**: someone you booked a visit for, with their name and
relation. "Invite Papa? You booked for him twice."

---

## INVITE. The invite, on their phone

**Now:** built (join with a code: who asks, every share off until they turn it on).

**Change:** the invite also arrives as **a link** (deep layer 1, links) that opens the join page with the code filled in.

---

## FAMREC. Their records

**You see:** **only what they choose to share**, as their records thread (R1), read-only. Each look is in their who
looked.

---

## FAMREP. A report, as the lab wrote it

**You see:** their report exactly as printed, with the lab's ranges and marks, the doctor's note if released, and no
words of ours. The release rule is the same: you never see it before they could.

---

## FAMSCAN. Scan an old paper

**You see:** snap a paper for someone **you manage** (Ba's old reports), filed in their records. For someone with their
own account, you can't add to their records; you can **send it to them** to add.

---

## WEEKLY. The weekly fam brief (NEW)

**You see:** on Sunday evening, **one card with each person's week**: doses (in the two-week style, numbers only),
visits, reports. Only what each shares. No judging words.

**Technology:** a weekly job builds it from the shares. The Write ability turns the numbers into one line each, checked
against them.

---

## MISSED. A dose not taken (redraw on the arc)

**Now:** built. An automation notes it when Ba's dose isn't marked an hour after its moment.

**Change:**
- **Alerts after the window you set** (30 minutes to 3 hours), drawn on **Ba's arc** so you see which bead is open.
- **A gentle voice call can reach Ba first, if she agreed:** an automated call in her language set ("Ba, your 9
  o'clock tablet. Press 1 if you've taken it."). Her answer marks it, and only if she doesn't answer are you alerted.
- **Never:** an alert for a "when needed" medicine.

**Needs:** a telephony provider for the voice call.

---

## Y7. In hospital

**You see:** **live updates from the hospital system, with her permission**: admitted, in theatre, out of theatre, in
the ward, ready to go home. Each comes from ApneOS when the hospital uses it.

**Rules:** only the updates she (or her guardian) allowed, and never clinical detail beyond the step.

---

## Y8a. The discharge summary

**You see:** the summary as the hospital signed it, then **Explain it**: plain words **using only what the summary
says** (EXPLAIN in deep layer 4), with audio.

---

## Y8b. Home medicines (redraw on the arc)

**You see:** the discharge medicines **placing themselves on her arc** (V14), each waiting for "Looks right" from her or
the person managing her.

---

## HOME. Home again

**You see:** the rangoli moment: she's home. The arc starts, the follow-up is booked if the discharge says one.

---

## Y6. Pregnancy visits

**You see:** **the schedule from her doctor's plan**: her doctor's visits, scans and tests on one line (her space's
pregnancy line, deep layer 8), shown to fam only if she shares it.

**Rule:** never our schedule; PMSMA (the 9th of every month at government centres) shown as a fact.

---

## Y5a. Act for someone

**You see:** **act for someone**, an adult who asked you to, such as Ba. What you may do (book, order medicines, see
reports) and until when. **She says yes on her phone**, or, without a phone, in front of a witness at a clinic, recorded
there. A lawyer confirms the method.

---

## Y5b. A guardian for a teen

**You see:** a parent or guardian for a 13–17-year-old: book visits, pay, see visits and reports. **The teen's private
areas are always excluded**: her space, anonymous questions and private consults. It ends on the 18th birthday (built:
welcome to 18).

---

## Y5c. Untie it

**You see:** **in big type**: "Stop Papa seeing your things?" or "Stop acting for Ba?". One clear Yes. Access stops at
once (built for fam), and the other person is told kindly.

---

## Where this part stands

| Screen | Now | Work |
|---|---|---|
| FAMHOME | built | one ranked thread |
| MEMBER | built | next dose, visit, report |
| ADDFAM | built | suggestions from bookings |
| INVITE | built | the link |
| FAMREC Their records | new | read-only thread |
| FAMREP A report | new | same release rule |
| FAMSCAN | new | for people you manage |
| WEEKLY brief | new | Sunday card |
| MISSED dose | built | the window, Ba's arc, a voice call first |
| Y7 In hospital | new | from ApneOS |
| Y8a Discharge summary | new | explained from the summary only |
| Y8b Home medicines | new | onto her arc |
| HOME again | new | |
| Y6 Pregnancy visits | new | her doctor's schedule |
| Y5a Act for someone | partly (manage) | her yes; a lawyer |
| Y5b Guardian | built (parent's yes) | private areas excluded |
| Y5c Untie it | built (stop) | big type |
