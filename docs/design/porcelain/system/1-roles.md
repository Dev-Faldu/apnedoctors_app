# Colours for every part

Every part of ApneDoctors uses the same white Porcelain ground, the same type, shapes and motion. What changes is **one role colour pair**: a soft fill (`<role>`) and its text colour (`<role>-deep`). The role colour appears only in small places:

- the role pill in the top bar ("Pro", "Pharmacy", "Lab"),
- the icon circles and the pastel print inside icons,
- the active tab's print in the bottom bar,
- the ring of the centre orb (the Assistant),
- section tiles that belong to that role.

It never fills the page, the bottom bar or a primary button. Primary buttons stay ink (Pro uses `pro-ink`).

## The parts

| Part | Who | Fill | Text on it | Notes |
|---|---|---|---|---|
| Patient app | everyone | pastels: peach, lilac, sky, mint, blush | their `-deep` pairs | the vermilion a; ink buttons |
| Plus and Family (members) | paying patients | `plus` #F6EEDC | `plus-deep` #6E5118 | champagne: a small "Plus" capsule beside the name in Profile and on plan cards. Never changes the app's colours: care and safety look the same on every plan |
| Pro (doctors) | verified doctors | `pro` #E8EBFB | `pro-deep` #2F3F96 | indigo; primary buttons `pro-ink` #1E2A6E; the centre orb says "Assistant" with a soft indigo ring; the doctor's paid Pro plan shows the champagne `plus` badge |
| Partners: pharmacy | | `pharmacy` #FDE3EF | `pharmacy-deep` #8E2A5C | |
| Partners: lab | | `lab` #FFEBDC | `lab-deep` #8A4310 | |
| Partners: imaging | | `imaging` #E4F0FA | `imaging-deep` #1F5A85 | |
| Partners: home care | | `homecare` #E7F5EA | `homecare-deep` #2C6A3C | |
| Partners: ambulance | | `ambulance` #FFE5E2 | `ambulance-deep` #A0281D | not to be confused with `sos`: the ambulance app is calm; SOS red only on a live emergency |
| Partners: blood bank | | `bloodbank` #FBE2E5 | `bloodbank-deep` #8C1F2E | |
| Partners: equipment | | `equipment` #EEECE8 | `equipment-deep` #4D4842 | |
| Partners: optician | | `optician` #E2F4F0 | `optician-deep` #1D6A5C | |
| ApneDoctors OS (hospitals) | hospital staff, desktop and tablet | `hospital` #E3EEFF | `hospital-deep` #1C4F9C | same white and type; denser layout (see below) |
| Trust and safety console | our own team, web | `trust` #ECECF0 | `trust-deep` #2B2B33 | graphite; the most neutral part |
| Her space | girls and women, private | `her` #FCE6EA | `her-deep` #9A3550 | its tile, lock and pills; never visible from Fam; reminders never say "period" |
| ApneDoctors Mind | everyone | `mind` #ECE7FD | `mind-deep` #4F4680 | lavender; its breathing and journal screens may use the deep night ground `mind-night` #14162E |
| Emergency | anyone in danger | `sos-soft` | `sos` #D92D20 | only on SOS, 112/108 calls and the crisis screen |

Status colours for every part: success = mint pair, waiting = `warning` pair, failed = `error` pair, live = the `live` green dot.

## How a role shows itself (the pattern)

1. **Top bar:** a role pill at top left (fill `<role>`, text `<role>-deep`, `caption` 13 semibold, `radius-pill`), e.g. "Pro, Dr Mehta" or "Lab, City Diagnostics". The rotating pill is a patient feature; Pro and Partners show the role pill plus their own rotating facts (today's patients, open orders).
2. **Bottom bar:** identical capsule; the active tab gets the role print instead of peach.
3. **Centre orb:** white, outside shadow, the vermilion a inside, a thin 2px ring in the role fill (patient: no ring).
4. **Icons:** the same riso style; the print colour switches to the role fill where the icon belongs to that role.
5. **Plan badges:** champagne `plus` capsule, the member mark (a small star-in-circle riso icon). **The member card**
   (founder, 2026-12-28: "every thing thats paying should have extreme special classy everything"): a paid plan is
   drawn as one foil object, a pearl ground in `plus` (Pro: `pro`) with a fine guilloché engraving drawn once, a double
   rule in `plus-print`, the plan's name in `display` in its `-deep` and a band of light crossing it on arrival (and
   every 8 s on a plan's own page). Only on paid surfaces (plans, Your plan, the Pro plan, the plan in AI settings and
   Profile's badge); care and safety stay the same on every plan.

## Pro (doctors) in detail

- Same Today pattern: greeting ("Good morning, Dr Mehta"), a float stack whose front card is the next patient, "Later today" list, tiles for reports waiting and the watchlist.
- Red flags always sit on top with the `sos-soft` ground and `sos` text; they are never drafted by the assistant.
- The Rx pad keeps the paper metaphor as a white sheet card with hairline rules; the seal is a small ink stamp of the a.
- Specialty tools are white cards with charts in ink and one role colour; scales name their formula.

## Partners in detail

- One app, one look; the business type sets the role pair. Switching businesses (B1) switches the pair with a soft crossfade.
- Counter tablets use the same components at 1.15× size.
- Orders and samples use the float stack: the front card is the next order to pack or the next sample to receive.

## ApneDoctors OS and the trust console (desktop)

- Same white, type and capsules; layout is a 12-column grid at 1280–1440px, a left rail of capsule nav items (icon + label) instead of a bottom bar, and the Assistant orb at the bottom of the rail.
- Tables: white card, hairline rows, 44px row height, tabular figures, sticky header with a soft shadow on scroll.
- The command centre uses tiles (`radius-card`), each with one role or status colour.
- Motion is calmer on desktop: no floating cards; entrances and live dots only.

## Night theme

Every token has a night value in `tokens.json`: ground #0E0E10, cards #19191C, ink #F2F2F4, muted #A1A1A8. Pastels become deep tints with light text. Shadows become a 1px light edge plus deep black blur. The a's eyes turn paper. Appearance: Day, Night or Auto (follows the phone), in Profile.
