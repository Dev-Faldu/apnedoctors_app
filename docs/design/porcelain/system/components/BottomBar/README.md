# BottomBar

The patient app's navigation: a floating white capsule with Today, Discover, the Ask orb, Fam and Care in five equal slots.

- Capsule: 18px from each side, 28px above the bottom edge, height `bar-h` 72, `radius-pill`, `card` at 92% with a background blur, `float-bar` shadow so its edges fade into the page. No border.
- Slots: equal width (a five-column grid), icon 26 + `tab` label 11, 4px apart. Active: `ink` with its riso print; inactive: `muted`, line only.
- **Ask orb:** `orb` 68px, raised 30px above the bar, plain `card` white, `float-orb` shadow only (no ring, no inner shading), the logo a at 38px inside. Drifts 2px. While something waits for a yes, a slow soft ring pulses around it and its accessible name says how many ("Ask, 2 things waiting for your yes"). In Pro and Partners the label is Assistant and a thin 2px ring takes the role fill.
- Content scrolls under the bar with a 150px white fade behind it.
- Desktop (ApneDoctors OS, trust console) uses a left rail of capsule items instead.
