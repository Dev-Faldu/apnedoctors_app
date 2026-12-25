# Motion

Nothing is static, nothing is loud. Motion tells you something: the screen has opened, this card is the one to act on, this queue is live, Ba's tablet is waiting. If an animation tells you nothing, cut it.

## Rules

1. **One entrance per screen.** When a screen opens, its parts rise in once, in reading order (16px up, fade in, 0.7s, `ease-out-soft`, 70–100ms apart). Then the bottom bar glides up 34px. Never again on that visit.
2. **Floating is slow and small.** Cards drift 3px (lists, tiles) or 5px (the front card), 6–7s loops, offset so they never move together. The slivers behind a float stack stay still.
3. **Live things pulse; nothing else does.** A green `live` dot with a ring that grows and fades (1.8s) on queues, deliveries and collectors. The Now dot breathes (2.6s).
4. **Icons have one small move each**, at most every few seconds: see the list below.
5. **Touch answers touch.** Buttons press to 97% (150ms). A finished action draws its check (0.45s) and the row becomes the done state with Undo.
6. **Things that change place, glide.** The rotating pill crossfades up (0.45s fade, 0.55s slide) and its width eases to fit. Pager dots stretch to the active one (0.4s).
7. **Reduced motion stops everything** except instant state changes. Every screen must look complete with motion off.
8. **Night is calmer.** After 10pm, floating stops; only live dots and the a's blink remain.

## Timing tokens

| Name | Value | Use |
|---|---|---|
| `press` | 150ms ease | button press |
| `quick` | 250ms ease-out | toggles, small fades |
| `glide` | 550ms cubic-bezier(0.2, 0.8, 0.2, 1) (`ease-out-soft`) | pill rotation, width changes, sheet open |
| `enter` | 700ms `ease-out-soft` | screen entrance per item |
| `draw` | 450ms ease-out | a check or line drawing itself |
| `float` | 6–7s ease-in-out, infinite | card drift |
| `breathe` | 2.6s ease-in-out | Now dot |
| `pulse` | 1.8s ease-out | live dot ring |
| `rotate` | every 4.2s | top pill; pauses 9s after a touch |

## The moves, by component

| Where | Move |
|---|---|
| Opening | see below |
| The a (orb, Welcome, Welcome back) | blinks every 4.5s; on Welcome back it glances left and right every 7s and its shadow breathes |
| Top rotating pill | cycles weather and air → fam → search → place; swipe changes it; touch pauses it |
| Bell | swings once every 8s, only while there is something new |
| Weather sun | turns, one turn per 18s |
| Today's sun (date line, Today tab) | rises 1.4px and settles, 4s |
| Float stack front card | drifts 5px, 6s |
| Token ticket icon | tilts −8° and back, once every 7s |
| Lab tube icon | the liquid sloshes ±5°, 3.2s |
| Fam bow icon | sways ±4°, 4.5s |
| Live dot | pulse ring |
| Body's chat tile | three typing dots bounce |
| ApneDoctors Mind tile | breathing circle, 5s (the same rhythm as the one-slow-minute exercise) |
| Ask orb | drifts 2px, 5s; while something waits for your yes, a slow soft ring pulse |
| Mark as taken | press, then the mint Taken pill pops in and its check draws itself |
| Bottom bar | glides up once on open |
| Line under Today's greeting | rolling text every 3.2s: "4 things today. Swipe through them." → "Ba took her 9:00 tablets." → "Leave by 10:20 for Dr Mehta." → "Your blood test is in." Each rolls up (0.7s, `cubic-bezier(0.65, 0, 0.25, 1)`) and a 5px pastel brushstroke draws under it (0.8s, 0.35s after), in the kind's print colour (peach, blush, sky, mint). Lines come from the day's brief; never more than five |
| Welcome headline | rolling text every 2.6s on the last line: home. / a deep breath. / your people. / Ba's chai. / you. 9px brushstroke in peach, lilac, blush, mint, sky |
| Welcome glass sheet | a soft light sheen sweeps across it every 7s |

## The opening (first open after download)

About 3.6s. Tap skips it. Reduced motion shows the final lockup for 0.8s instead.

1. **0–0.7s:** the white icon tile grows from where it sat on the home screen to fill the screen (clip from the icon's rounded rect to the full screen). The a rides along and grows to 96px in the centre.
2. **0.95s:** the a blinks once.
3. **1.1–1.6s:** three cards rise behind it, one after another: the float stack, the shape of the whole app. The a sits on the front card like a seal.
4. **1.95–2.8s:** the cards sink away; the a glides left and shrinks to become the first letter; `pneDoctors` reveals itself left to right.
5. **2.9s:** "A doctor in your pocket." fades up underneath.
6. **3.6s:** crossfade to Welcome (first time) or Welcome back.

## Welcome, first time (board "Welcome, final")

Plays right after the opening; about 5.6s to settle, then keeps living. Nothing from inside the app appears on it.

1. **0–2.8s, breathe:** pure white. The a sits in a 156px white circle (`float-orb`-like soft shadow) that breathes (scale 1 → 1.045, 3s). Four 1px hairline rings (ink at 14%) grow from the circle to 2.7× and fade, 0.7s apart. The a blinks.
2. **2.8–3.65s, the a becomes the logo:** the circle shrinks and fades; the a glides on one curve (`cubic-bezier(0.65, 0, 0.25, 1)`, 0.85s) to the top left and shrinks to 26px. At 3.45s "pneDoctors" reveals left to right beside it (clip, 0.8s). At 3.6s the top right text fades in.
3. **3.2–3.7s, the still life:** the porcelain shapes pop in one by one (rise 26px and scale from 0.9, 0.9s, 100ms apart), then keep drifting on their own loops (5.5–8s, 6–11px; the capsule also rotates 32° ↔ 38°). Soft contact shadows under them breathe with them.
4. **3.7–4.15s, the words:** "Health that" / "feels like" / the rolling last line rise in one after another, then the line below. The last word starts rolling.
5. **4.7s, the glass sheet:** the sheet slides up from the bottom (0.9s, `cubic-bezier(0.2, 0.9, 0.25, 1)`) and pushes the still life and the words up by 110px in the same motion. Behind the sheet, coloured porcelain shapes (peach, lilac capsule, sky, mint, one vermilion) rise with it, so their colours glow through the glass.
6. **After:** the words keep rolling, the shapes keep drifting, a sheen sweeps the glass every 7s.

Reduced motion: the final screen, still, with the first word ("home.").

Opened before and signed in: no opening; the app wakes straight into Today with its entrance. A cold start shows the lockup still for a moment while Today's brief loads from the phone's store.
