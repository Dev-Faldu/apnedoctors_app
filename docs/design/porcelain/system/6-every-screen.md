# Every screen in the deep layer, in Porcelain

The deep layer (`docs/product/plan/deep/00` to `16` in `apnedoctors_app`) says what every screen does, its states, its intelligence, data and edge cases. **These sections say how every one of those screens looks and moves.** Build both together: the deep layer for behaviour, this for the look. Nothing in the deep layer is dropped; where it names an older look, the table below says what replaces it.

Sections:
- **6a. Getting in, Home and Ask** (deep 01, 02)
- **6b. Find, book, the visit day and Care** (deep 03, 04)
- **6c. Medicines, tests and records, Fam, her space** (deep 05 to 08)
- **6d. SOS, insurance, ApneDoctors Mind, the body's chat, Discover, profile, plans, system** (deep 09, 10)
- **6e. Pro: getting in, the day, specialty tools, pad, studio, money, assistant** (deep 11 to 13)
- **6f. Partners, ApneDoctors OS, the trust console** (deep 14 to 16)

Every entry gives: the **pattern**, what sits on top or in front, the **colour touches**, the **motion**, and the **states** that need their own look. Drawn boards are named; build those exactly.

## Older looks in the deep layer, and what Porcelain uses instead

| The deep layer says | Build this |
|---|---|
| glass orb, glass sheet (BAR, AI2, P5, PAI1) | the **plain white orb** with the a (`float-orb`), a soft ring pulse only while something waits for a yes; the Ask sheet is a **white sheet** (board AI2). Glass only on the Welcome sheet. |
| vermilion card for the plan (V13) | a **white hero card**; the doctor's name, council and registration at the foot; `brand` never fills a card |
| highlighted in haldi, "Check this" (G9, T15, R4) | the field's card gets a `warning` fill and a `warning` pill "Check this" (`warning-deep` text) |
| the lotus (H1) | the **rhythm ring** (board Her space) |
| the rangoli moment (HOME) | a **full moment**: the a resting in a white circle, a mint ring drawing itself around it, "Ba is home." |
| Kalighat organs, faces | **organ marks** in pastel circles (board Your body's chat) |
| monoline body map (MD9) | the riso icon style: ink line, pastel print offset, sites as beads |
| "soft white only", night later (PF5) | Night is done: every token has a night value (`tokens.json`); Night follows the phone; Profile offers Day, Night, Auto |

## The nine patterns

The five from **Every screen, start to end**, plus four for the remaining shapes.

| Pattern | Shape | Flutter |
|---|---|---|
| **Home** | top pills → date line → greeting → rolling line → float stack → section → list card → tiles → "That's everything for today." → bar | `PorcelainHomeScaffold` |
| **Flow step** | back circle, step dots, `greeting`-size question, one input or card, ink capsule docked at the bottom | `FlowStepScaffold` |
| **Detail** | back circle (+ one white capsule action at right), title, a hero card, sections as list cards, one ink action docked | `DetailScaffold` |
| **Sheet** | white sheet, top corners 28, grab handle, the page behind dimmed (ink at 22%) | `PorcelainSheet` |
| **Full moment** | one big centred thing on white, one line, one action; close at top right | `FullMoment` |
| **Chat** | header with who's in it, bubbles (theirs white with hairline, yours ink), quick-reply capsules, input capsule docked | `ChatScaffold` |
| **Camera** | full-bleed camera, white corner guides that find the edges, a white capsule shutter, the result in a sheet | `CameraScaffold` |
| **Map** | the map full-bleed in a light grey style, white floating cards over it, a capsule toggle Map / List | `MapScaffold` |
| **Board** (tablet and desktop) | white page, a left rail of capsule items, a top bar with search and the role badge, content as white cards with tabular rows and live dots; no floating motion | `BoardScaffold` |

## States every screen shares

Each screen in 6a to 6f lists only the states that look different from these.

| State | Look |
|---|---|
| **Loading** | the screen's own layout as `stack-1` blocks (radius matching), a slow shimmer (1.6s); never a full-screen spinner. Inside a button: three breathing dots. The brief and medicines show from the phone at once, so Today and the arc never wait. |
| **Empty** | a full moment inside the page: a riso drawing (60px), one line, one action. Never filler cards. |
| **Error** | a white card with an `error` pill, the reason in plain words and what to do ("Try again", "Go back to Today"); X15 for whole-screen failures |
| **Offline** | a small white capsule under the top bar: grey dot, "Offline. Your medicines still work."; actions that need the network turn white with a muted label "Waits for signal" |
| **Switches on soon** (waiting for a founder item, such as the model endpoint) | a `lilac` card: the clock icon, "Reading switches on soon", and the manual way as a white capsule. Nothing faked. |
| **Permission refused** | a white card: what won't work, the manual way, "Turn on in Settings" as a text link |
| **Needs your yes** | the **Approve** sheet (board AI4): steps, who sees what, the cost, ink "Yes" with Face ID |
| **Crisis words, anywhere** | the **crisis screen** (board Crisis) before anything else |
| **Red flag in a flow** | "Show this to the desk now" (DESK) or SOS |
| **Read back** | fields as white cards; unsure ones in `warning` with "Check this"; tap a field to see the crop it came from |
| **Private by default** | lock screen, widgets and notifications say "1 thing at 2:00", "Token 14 at 10:40"; names only if turned on |
| **Teen (13 to 17)** | no learning from behaviour; private areas (her space, anonymous questions, private consults) never appear in a parent's or guardian's view |
| **Acting for someone** | a thin `blush` band under the status bar on every screen: "Acting for Ba", tap to stop |
| **Done** | the row becomes a `mint` pill with the check drawing itself, and Undo while undo is possible |
| **Live** | the green live dot with its pulse; times as ranges ("25–40 min") |
| **Night** | night tokens, floating stops, only live dots and the a's blink move |
| **Reduced motion** | every animation off; each screen complete without it |
