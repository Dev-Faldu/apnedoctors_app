# FloatStack

The front card is the one thing to act on now; two slivers behind it say there are more, and you swipe through them.

- Front card: `card`, `radius-hero` 28, 20px padding, `hairline` edge, `float-hero` shadow, drifts 5px over 6s.
- Slivers (fixed, never animated): `stack-1` 10px above, 14px narrower each side, radius 26; `stack-2` 20px above, 28px narrower, radius 24; both with a `hairline-strong` edge.
- Inside: a status pill (Now = `peach` with the breathing `brand` dot), the time, the `title`, the `sub` line, "1 of 4" at top right, actions at the bottom (Button), "Why am I seeing this?" link.
- Dots under the stack: 6px, active stretched to 18px in `ink`.
- Leave 44px above the stack for the slivers.
- Used on: Today (next dose, visit, report), Pro Today (next patient), Partners (next order or sample), Welcome (a live preview of the app).
