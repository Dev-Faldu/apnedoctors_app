# ApneDoctors Porcelain

The look of ApneDoctors, every app, from the first tap on the icon to the last settings screen. White like porcelain, quiet, slightly floating. Made for Gen Z in India, and for their parents and grandparents too.

This is the handoff for building. Read this page first, then the sections in order: **Colours for every part**, **Motion**, **Icons**, **Every screen, start to end**, **Building it in Flutter**, then **Every screen in the deep layer** (6, and 6a to 6f): all 412 screens of the deep layer, one by one, in Porcelain. Tokens live in `tokens.json`; components below each have a live preview.

Approved by the founder on 2026-12-01. It replaces the earlier Kalighat pop look everywhere. The safety rules, flows and content of the earlier canvases stay; only the look changes.

Reference canvases (look at them, don't copy pixels blindly):
- Home and the opening: Design canvas "ApneDoctors: Home, six directions" → board **1. Porcelain** (Today), the row **The opening, in Porcelain** (O1 icon, O2 opening, O4 Welcome back) and **Welcome, final**.
- The rest of the app, drawn in Porcelain on the same canvas (build these exactly):
  - **Getting in:** G1 your number, G2 the code, G3 your name, G4 born when.
  - **Ask and safety:** AI2 Ask sheet, AI4 the plan to approve, SOS hold to call 112, the crisis screen.
  - **The tabs:** Discover, Fam, Care, Medicines on the sun arc.
  - **Spaces, night and Pro:** Her space, Your body's chat, Today at night, Pro Today.
  - **Teens, lock screen, widgets:** G11 under 18 asks a parent, what the parent sees (opened from a text), the lock screen with the live token, the widgets.
  - **Partners and elders:** Partner Today for a pharmacy and a lab (with a critical value), W6 Simple home.
  - Any other screen: build it from the closest of these, using the five patterns in **Every screen, start to end**.
- Every flow and its content: Design canvas "ApneDoctors: Get started" (474 boards). Rebuild each of those screens in this look.
- Every screen and its intelligence: the 412-screen plan and the deep layers (00 engine to 16 trust console).

## Decided for Porcelain (founder, 2026-12-01)

Everything from the earlier looks is dropped. Where an older canvas or doc disagrees with this system, this system wins.

- **Ask orb:** plain white with the a, outside shadow only. No ring, no glass. A soft pulse only while something waits for your yes.
- **Her space:** a rhythm ring of day beads in `her` rose (replaces the painted lotus). Day number in the middle, "This never leaves your phone." under it.
- **The body's chat:** the organs are small drawn marks in pastel circles (Heart blush, Brain lilac, Gut peach, Eyes sky), riso style, no faces.
- **Font:** Plus Jakarta Sans, final.
- **Role colours:** as in **Colours for every part**, approved.
- **Glass:** only the Welcome sheet.
- **Name:** build as ApneDoctors. A rename may come later; the a stays if the new name starts with A.
- **Pro bottom bar:** Today, Patients, Assistant (the orb), Inbox, Studio. Money lives in the profile.
- **Partners bottom bar:** Today, Orders or Samples (by type), Assistant, Stock or Reports, Money.
- **Night:** follows the phone's dark mode; Profile offers Day, Night, Auto.

## The idea in one paragraph

A white page. On it, a few things float: cards, a capsule bar, a round orb. Nothing has a hard border except a 1px hairline on cards; chrome dissolves into the page through soft, layered shadows. Colour is rare: the vermilion **a** is the only strong colour, and small pastel touches (a pill, an icon circle, a tile) tell you what kind of thing you're looking at. Type is one friendly sans, Plus Jakarta Sans. Everything breathes a little: cards drift a few pixels, the a blinks, live things pulse. Nothing is static, nothing is loud.

## Principles

1. **White ground, always.** `surface` is pure white by day. No coloured washes, no gradient backgrounds, no pastel pages (tried and rejected). Night theme is the only other ground.
2. **Float, don't box.** Cards lift with `float-card` / `float-hero` and a `hairline`. Chrome (top pills, bottom bar, orb) has no border at all and lifts with `float-chrome`, `float-bar`, `float-orb`. **Glass only on the Welcome sheet** (the founder asked for it there): see Glass sheet.
3. **One brand colour.** `brand` vermilion is for the logo a, the Now dot and the new-updates dot. Never a button, never a background, never body text.
4. **Pastels are small and few.** A screen uses at most three pastel touches above the fold. Pastel = what kind of thing (visit = sky, report = mint, fam = blush, now = peach, later/calm = lilac). Text on a pastel always uses its `-deep` pair.
5. **Ink does the work.** Primary actions are ink capsules (`ink` fill, `ink-on` text, `float-ink`). Second actions are white floating capsules. Links are muted and underlined.
6. **Everything is a capsule or a soft card.** Buttons, the bar, pills, the orb: `radius-pill`. Cards: `radius-card` 24, hero cards `radius-hero` 28.
7. **Motion means something.** One entrance when a screen opens, slow floating, small living icons, pulses only on live things. All of it stops with reduced motion. See **Motion**.
8. **Our own icons.** Round ink lines with a small pastel shape printed slightly off the line, like a riso print. Each icon shows the real thing (a token ticket, a lab tube, the fam bow), never a generic symbol. See **Icons**.
9. **Calm, honest words.** Short, friendly, Gen Z without slang overload. The app never diagnoses, names conditions, suggests or doses medicines, or gives diet numbers. Errors say what to do next.
10. **Private by default.** Nothing about health shows on a signed-out screen, a lock screen (unless turned on) or to fam unless shared.

## Foundations

### Colour

Base (both themes in `tokens.json`):

| Token | Day | Use |
|---|---|---|
| `surface` | #FFFFFF | the page |
| `card` | #FFFFFF | floating cards, bar, orb |
| `stack-1`, `stack-2` | #F6F6F9, #EEEEF2 | slivers behind a stack's front card |
| `hairline` | #EFEFF2 | card edges, dividers |
| `ink` | #1C1C1E | text, icon lines, primary buttons |
| `muted` | #6E6E73 | secondary text (4.5:1 on white) |
| `faint` | #AEAEB2 | chevrons, never text |
| `brand` | #C8302B | the a, Now dot, new dot |

Pastels and their pairs (fill / text on it / icon print): peach, lilac, sky, mint, blush. Role colours for Plus, Pro, every Partner type, ApneDoctors OS, the trust console, her space and ApneDoctors Mind are in **Colours for every part**. `sos` red is for emergencies only.

### Type

One family: **Plus Jakarta Sans** (Google Fonts, 400 to 700). Styles in `tokens.json`: `display` 40, `greeting` 34, `title` 22, `headline` 19, `row` 16 semibold, `body` 16, `sub` 15, `label` 14, `caption` 13, `tab` 11. Body text is never under 16px; labels never under 13px (tab labels 11px are the one exception). Big type runs tight (letter-spacing −1 to −1.6px). Numbers that line up use tabular figures.

### Layout

- Phone canvas 390 × 844 (check every screen at 360 × 640 too).
- Side margins 20px. Top content starts at 60px (under the island). The bottom bar floats 28px above the bottom edge; content scrolls under it, with a white fade (150px) behind the bar.
- One idea per screen. At most three things compete above the fold.
- Lists live in one white card with hairline dividers indented to the text (70px).
- Touch targets 44px minimum.

### Radius and shadow

`radius-chip` 13, `radius-tile-icon` 15, `radius-card` 24, `radius-hero` 28, `radius-pill` 999. Shadows: `float-chrome` (pills, white capsules), `float-bar` (the bottom bar, five soft layers so its edges dissolve), `float-card`, `float-hero`, `float-orb` (outside only), `float-ink` (ink buttons).

## The logo: the a

The logo is a lowercase **a** with two eyes: a round bowl and a stem with a small foot, drawn as one vermilion stroke, eyes in ink. It is alive (it blinks, glances, breathes) and it stands in for the letter A everywhere.

```svg
<svg viewBox="168 66 140 124" aria-label="ApneDoctors">
  <g stroke="#C8302B" stroke-width="16" stroke-linecap="round" fill="none">
    <circle cx="230" cy="130" r="45"/>
    <path d="M275 86 V156 Q275 176 294 176"/>
  </g>
  <circle cx="214" cy="126" r="8" fill="#1A1410"/>
  <circle cx="246" cy="126" r="8" fill="#1A1410"/>
</svg>
```

- **Lockup:** the a followed by `pneDoctors` in `wordmark` (Plus Jakarta Sans 700, ink, −1.4px). The a's bowl matches the x-height. Never write "ApneDoctors" in another typeface next to the a.
- **Eyes:** ink (`brand-eyes`) on light grounds, paper #FBF7EF on dark grounds.
- **Where it lives:** inside the Ask orb in the bottom bar, the app icon, the opening, Welcome. It is **not** repeated in the top bar of Today.
- Never stretch it, outline it, put it on a pastel, or recolour the bowl.

### App icon

A white porcelain tile (very soft top-to-bottom sheen #FFFFFF → #F7F6F3) with the a alone in the centre, eyes ink. No wordmark, no background colour, no border. Android adaptive: the a on the foreground layer, white background layer, monochrome layer = the a's outline.

## Components

Live previews below. In short:

- **Button**: ink capsule (primary), white floating capsule (second), text link, and the Taken state.
- **Bottom bar**: floating frosted white capsule, five equal slots, the raised Ask orb in the centre.
- **Float stack**: the Now card on two slivers; swipe through; "1 of 4" and dots.
- **Rotating pill**: the top-left pill on Today that cycles weather and air, fam, search and place.
- **List card**: rows with a pastel icon circle, title, subtitle, chevron.
- **Tile**: pastel tiles for the body's chat, ApneDoctors Mind, her space.
- **Riso icon**: the icon style.
- **Role badge**: how Plus, Pro, Partners and the rest mark themselves.
- **Rolling text**: a line whose last words roll up and change, with a pastel brushstroke drawing under them. Welcome headline and the line under Today's greeting.
- **Glass sheet**: the liquid-glass sheet that rises on Welcome and pushes the screen up. The only glass in the app.
- **Still life**: the floating porcelain shapes on Welcome (sphere, arch, capsule, ring, peach ball, one vermilion sphere).

The finished Welcome is the board **"Welcome, final"** on the Home canvas (`WelcomeD`); the finished Today is **1. Porcelain** (`Main`). Build from those two.

## Copy voice

- Sentence case everywhere. No all-caps labels.
- Say what happens: "Mark as taken" → "Taken at 9:02". "Get started", not "Submit".
- Warm and short: "Good morning, Priya", "That's everything for today."
- Never: a diagnosis, a condition name the person didn't give, a medicine suggestion or dose, calorie or weight numbers, streak guilt, fake urgency.
- Crisis and emergency words always bring the crisis screen first: Tele-MANAS 14416, 112, 108 (and 1098, 181, 1930 as the deep layers say).

## Accessibility

- Text 4.5:1 in both themes (the `-deep` pairs are built for it). Icons and focus rings 3:1.
- Every control is a real button or link with a label; icon-only buttons have an accessible name ("Ask, 2 things waiting for your yes").
- Dynamic type: layouts grow, nothing clips; the Simple home (large text) is its own screen.
- Reduced motion: every animation in **Motion** stops; the screen is complete without it.
