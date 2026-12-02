# Glass sheet

The liquid-glass sheet at the bottom of Welcome. The founder asked for glass here, so it is the only glass in the app (the Ask orb stays plain white). Keep it refined: no pastel blobs on the page, no glossy toy look.

- Size: full width, 262px tall, top corners 34, grab handle (36 × 5, ink at 18%).
- Glass: vertical gradient from white at 26% to white at 42%, background blur 22 with saturation 200%. Edge: a 1.5px pure white line along the top, a 1px white inner border at 60%, a soft white glow rising from the bottom inside, and a faint outside shadow upward (ink at 6%, 40 blur).
- What glows through: five porcelain shapes sit behind the sheet (peach ball, lilac-and-white capsule, sky ball, mint ball, one tiny vermilion sphere) and rise with it. Only the blur makes them soft; never put soft blobs on the page itself.
- Sheen: a diagonal white band (105°, white 55% in the middle) sweeps across every 7s.
- Contents: ink capsule "Get started" (56px), glass capsule "I already have an account" (white at 40%, blur 12, 1px white inner border), Terms and Privacy line (13px `muted`).
- Entrance: slides up from below at 4.7s into Welcome (0.9s, `cubic-bezier(0.2, 0.9, 0.25, 1)`) and pushes the still life and headline up 110px in the same motion.
- Reduced motion: in place, no sheen. Reduce transparency (system setting): solid white sheet with a `hairline` top edge.
- Contrast: button text sits on the ink capsule or on white at 40% or more over pale shapes; check 4.5:1 on the real screen.

Flutter: see **Building it in Flutter**, "The glass sheet".
