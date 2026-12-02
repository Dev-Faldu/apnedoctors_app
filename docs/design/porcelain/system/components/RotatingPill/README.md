# RotatingPill

The top-left pill on Today: one floating white capsule that moves through four useful things by itself, so the top of the screen is always worth a glance.

- Faces, in order: **weather and air** (sun, temperature, a CPCB-coloured air dot and the AQI number; numbers only, no advice), **fam** (overlapping initials in their pastels, "All okay" or who needs a look), **search** ("Search everything"), **place** ("Near you" + area, sets nearby care).
- Capsule: height 48, `radius-pill`, `card`, `float-chrome`. Its width eases to fit each face (`glide`).
- Change: every 4.2s the face slides up and fades out while the next slides in (`glide`). Swipe left or right to change it; any touch pauses rotation for 9s. Tapping opens what's shown.
- Four 4px dots under it; the active one stretches to 12px in `ink`.
- Reduced motion: no rotation; swipe still works.
- Accessibility: each face is a link with its own name ("24 degrees, air quality 152"); rotation pauses while it has focus.
- The right side of the top bar is a second capsule: the bell (vermilion dot when new) and the profile circle (blush to lilac).
