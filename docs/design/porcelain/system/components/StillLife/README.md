# Still life

The floating porcelain shapes on Welcome (from direction C). They are objects, not icons and not app content: nothing medical, nothing from inside the app. Always sharp; the only blur on Welcome is behind the glass sheet.

On the page (390 wide, positions from the "Welcome, final" board, before the sheet's 110px push):

| Shape | Size | Look |
|---|---|---|
| White sphere | 140 | radial white → #F4F3F7 → #DEDDE5, light from top left |
| Arch | 108 × 156, top radius 54, bottom 16 | white to #E4E3EA at 160°, a darker doorway inside |
| Capsule | 54 × 126, rotated 32° | top half lilac (#EDE7FF → #CBBEFB), bottom half white |
| Ring | 62, 10px white border | soft outer shadow, faint inner shadow |
| Peach ball | 52 | radial #FFF1EA → #FFCDB8 → #F4A98D |
| Vermilion sphere | 24 | radial #F57D72 → `brand`; the one strong touch, keep it tiny |

- Shadows: each shape casts a long soft shadow (ink at 8%, 50 blur, 26 down) plus a contact shadow on the ground under the sphere, arch and peach (a blurred ellipse that shrinks as the shape rises).
- Motion: shapes pop in one by one (rise 26px, scale from 0.9, 0.9s, 100ms apart), then drift 6–11px on their own loops of 5.5–8s; the capsule also rocks 32° ↔ 38°.
- Behind the glass sheet, a second, colourful set (peach, lilac capsule, sky, mint, one vermilion) exists only to glow through the blur; see **Glass sheet**.
- Pure white page behind them. Never add more shapes, pastel washes or gradients to the ground.
- Decorative: hidden from screen readers.
- Reduced motion: shapes in their final places, still.

Flutter: see **Building it in Flutter**, "The still life".
