# Button

Every action is a capsule: ink for the main action, white and floating for the second, a muted underlined link for the third.

- **Ink capsule:** `ink` fill, `ink-on` label (`row` style), height `button-h` 52 (56 full width at the bottom of a screen), `radius-pill`, `float-ink` shadow. In cards it may carry a check in a 32px soft circle. In Pro the fill is `pro-ink`.
- **White capsule:** `card` fill, `ink` label, `float-chrome` shadow, no border. May carry one riso icon (Later: the clock with `lilac-print`).
- **Link:** `label` style, `muted`, underlined with 4px offset, 44px tall hit area.
- **Done state:** after an action that can be undone, the buttons become a `mint` capsule: an ink circle whose check draws itself (`draw`), "Taken at 9:02" in `mint-deep`, and a white Undo.
- Press: scale to 0.97 for 150ms. Never a coloured primary button; never `brand` vermilion on a button. Emergency actions use `sos` (see SOS).
