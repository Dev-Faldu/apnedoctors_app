# Building it in Flutter

Notes for whoever builds Porcelain into the Flutter app (`lib/`). Exact values come from `tokens.json`; this page says how to carry them.

## Tokens

- **Colours:** one `PorcelainColors` `ThemeExtension` with every colour token as a field, a `day` and a `night` instance. Generate it from `tokens.json` (a small script) so the two never drift. Role pairs: a `RolePalette(fill, deep, print)` value, picked by the current app and role (patient pastels, `pro`, each Partner type, `hospital`, `trust`, `her`, `mind`).
- **Type:** `google_fonts` Plus Jakarta Sans, or bundle the font files for offline use (preferred). One `PorcelainText` extension with `display`, `greeting`, `title`, `headline`, `row`, `body`, `sub`, `label`, `caption`, `tab`, letter-spacing included. Respect the system text scale; the Simple home is the large-text answer, not smaller type elsewhere.
- **Shadows:** each shadow token is a `List<BoxShadow>` (the CSS layers map one to one: x, y, blur, spread, colour). Night uses its own list.
- **Radii:** `BorderRadius.circular(24)` for cards, `28` for hero cards and sheets, `StadiumBorder` for every button, pill and the bar. Use `ContinuousRectangleBorder` (squircle) for the app icon and icon tiles.

## Components to build first

1. `PorcelainScaffold`: white ground, safe areas, the bottom fade behind the bar, the floating bar slot.
2. `FloatingBar` + `AskOrb`: five equal slots (`Row` of `Expanded`), orb 68 raised 30, `BackdropFilter` blur under 92% white, `float-bar` shadow, no border.
3. `FloatStack`: two fixed slivers (`stack-1` 10px above, `stack-2` 20px above, narrower by 14 and 28px) behind a `PageView` of front cards; dots below.
4. `RotatingPill`: `AnimatedSwitcher` with a slide-and-fade transition plus `AnimatedSize` for the width; a `Timer.periodic(4.2s)` paused for 9s on touch; horizontal drag to change.
5. `CapsuleButton.ink`, `CapsuleButton.white`, `TextLink`.
6. `ListCard` + `ListRow` (icon circle 40, title `row`, subtitle `label`, chevron).
7. `PastelTile`.
8. `RisoIcon`: a `CustomPainter` (or SVGs via `flutter_svg`) drawing the print first, offset (1.3, 1.3), then the line.
9. `TakenPill`: the done state with the check drawn by a `CustomPainter` animating path length.
10. `RollingText`: a fixed-height `ClipRect` holding a `Stack` of lines; the active line slides from `Offset(0, 1.1)` to zero and the old one to `Offset(0, -1.1)` (`SlideTransition` + `FadeTransition`, 700ms, `Cubic(0.65, 0, 0.25, 1)`); under the active line a `CustomPainter` draws the brushstroke path (`M2 8 C70 2 170 2 298 7`, scaled to the text width measured with `TextPainter`) by animating `PathMetric.extractPath` from 0 to full over 800ms, starting 350ms after the roll. A `Timer.periodic` drives it (2.6s Welcome, 3.2s Today); stop it when the widget is off screen and when animations are disabled.
11. `GlassSheet`: see below.
12. `StillLife`: see below.

## Scaffolds for the nine patterns

Every one of the 412 screens in **6a to 6f** is one of these. Build them once; screens only fill them.

| Widget | Pattern | Notes |
|---|---|---|
| `PorcelainHomeScaffold` | Home | slots: top pill, top-right capsule, date line, greeting, `RollingText`, `FloatStack`, sections, tiles, the caught-up line; the bar and its fade |
| `FlowStepScaffold` | Flow step | back circle, `StepDots(n, total)`, question (`greeting` style), body, docked ink capsule that rides above the keyboard (`MediaQuery.viewInsets`) |
| `DetailScaffold` | Detail | back circle, optional right capsule, title, hero card, list cards, docked action |
| `PorcelainSheet` | Sheet | `showModalBottomSheet` with our shape (top 28), handle, scrim ink at 22%, drag to dismiss |
| `FullMoment` | Full moment | centred hero, one line, one action, close at top right; optional `tone`: white, `sos-soft`, `mind-night` |
| `ChatScaffold` | Chat | header with members, `Bubble.theirs` (white, hairline) / `Bubble.mine` (ink), `QuickReplies`, input capsule |
| `CameraScaffold` | Camera | `camera` package preview, `EdgeGuides` (white corners that turn ink when locked), white capsule shutter, result sheet |
| `MapScaffold` | Map | a light grey map style, floating white cards, Map / List `SegmentedCapsule` |
| `BoardScaffold` | Board (tablet, desktop) | `NavigationRail` restyled as capsule items, top bar with search and role badge, white cards, `DataTable` restyled (hairline rows, tabular figures), no floating |

## Shared widgets the sections name

`SegmentedCapsule` (Ask / Do / Automations; Day / Night / Auto; Off / Ask first / Allowed), `CodeCells` (six round cells; fewer for tokens), `WheelPicker` (month and year, wake and sleep), `ChipSelect` (fills with the kind's pastel), `ToggleRow` (ink when on; a locked variant for "always on"), `StatusLine` (vertical beads: done ink, current live, next hairline; red only while waiting), `QueueBeads`, `SunArc` + `Katori` + `PillDrawing`, `RhythmRing`, `OrganMark`, `TokenTicket`, `CountdownCapsule`, `QrCard`, `LiveDot`, `CheckThisField` (the `warning` read-back field with its crop), `ApproveSheet`, `SoonCard` (lilac, "switches on soon"), `EmptyMoment`, `ErrorCard`, `OfflinePill`, `SkeletonBlock` (shimmer 1.6s), `ActingForBand` (blush), `RoleBadge`, `TrendChart` (ink dots or line, one role line, ranges as `stack-1` bands, never verdict colours), `BodyDiagram` (riso line + print, beads for sites or joints).

## Welcome, step by step

One `AnimationController` (about 5.6s) with `Interval`s for each step in **Motion**, plus separate looping controllers for the drifting shapes, the rolling words and the glass sheen.

- **Breathe:** the a (`CustomPainter`, blinking) in a 156px white circle with the soft shadow; four ring widgets (1px border, ink at 14%) scaling 1 → 2.7 and fading, staggered 0.7s.
- **The a to the logo:** animate the a's `Transform` (translate + scale) from the centre to the top-left lockup position along `Cubic(0.65, 0, 0.25, 1)`; reveal "pneDoctors" with a `ClipRect` whose width animates (left to right).
- **Push:** wrap the still life and the headline in a `Transform.translate` that goes from `Offset(0, 110)` to zero exactly as the sheet slides up, same curve and duration.

## The glass sheet

- `ClipRRect` (top corners 34) → `BackdropFilter(filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22))` → a `DecoratedBox` with a vertical gradient from white at 26% to white at 42%.
- The glass edge: a 1.5px white line along the top (a `Container` with a white top border at 100%), a 1px white inner border at 60%, and a soft white glow rising from the bottom inside.
- The sheen: a diagonal white gradient band (transparent → white 55% → transparent, 105°) that slides across every 7s.
- Colour behind it: the five coloured porcelain shapes sit under the sheet in the `Stack` and rise with it; the blur turns them into soft colour.
- Buttons on it: ink capsule; the second is a glass capsule (`BackdropFilter` blur 12, white at 40%, 1px white inner border).
- Performance: one `BackdropFilter` for the sheet; the button blur may be dropped on low-end Android if frames drop (keep the white 40% fill).

## The still life

Each shape is a `Container` with a `BoxDecoration`: spheres use a `RadialGradient` centred at (−0.32, −0.44) from near-white through a light tint to a slightly darker edge; the arch is a vertical rounded shape (top radius = half its width, bottom 16) with a `LinearGradient` at 160° and an inner doorway shape a shade darker; the capsule is two halves (lilac gradient, white gradient) in a `ClipRRect`, rotated 32°; the ring is a circle with a 10px white border. Shadows from **Motion** and the board; contact shadows are blurred ellipses under each shape that shrink as the shape rises. Exact sizes and colours are on the "Welcome, final" board; copy them, don't approximate.

## Motion

- Durations and curves from **Motion**: `Curves.easeOutCubic` is close to `ease-out-soft`; or `Cubic(0.2, 0.8, 0.2, 1)` exactly.
- Entrances: a staggered `AnimationController` per screen (or `flutter_animate` with `.fadeIn().slideY(begin: 0.03)` and 70–100ms delays). Run once per visit.
- Floating: one shared ticker with per-widget phase offsets so cards never move together.
- Reduced motion: if `MediaQuery.disableAnimationsOf(context)` (or the app's own setting) is true, skip entrances, floating, icon moves and the opening; keep instant state changes.
- Live Activities (iOS) and Live Updates (Android 16) mirror the queue and deliveries in the same type and pastels.

## Icons and the logo

- Ship the a as an SVG asset and as a `CustomPainter` (so it can blink: scale the eyes' Y to 0.12 for 90ms).
- App icon: white tile, the a centred; adaptive icon layers as in the README.

## Checks before any screen is done

- Pure white ground; no stray colours; at most three pastel touches above the fold.
- Text contrast 4.5:1 in Day and Night.
- 360 × 640 and 390 × 844 both fit; text scale 200% doesn't clip.
- Reduced motion leaves a complete screen.
- No diagnosis, condition, medicine-advice or diet words in any string (the existing script and AI checks run on copy too).
- The edge cases in the deep layers for that screen are handled.
