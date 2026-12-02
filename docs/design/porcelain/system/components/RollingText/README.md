# Rolling text

A line whose last words roll up and change on their own, with a pastel brushstroke drawing itself under the new words. Taken from Welcome direction B and now used in two places only:

- **Welcome headline:** "Health that / feels like / …" with the last line cycling home. / a deep breath. / your people. / Ba's chai. / you. every 2.6s. 46/52, weight 800, −2px. Brushstroke 9px in peach, lilac, blush, mint, sky print colours.
- **Under Today's greeting:** one line from the day's brief, every 3.2s ("4 things today. Swipe through them." → "Ba took her 9:00 tablets." → "Leave by 10:20 for Dr Mehta." → "Your blood test is in."). 17px `muted`, weight 500. Brushstroke 5px in the print colour of that kind (now peach, fam blush, visit sky, report mint).

Behaviour:
- The window is one line tall and clips. The new line slides up from below (110%) as the old one leaves upward (−110%), 0.7s `cubic-bezier(0.65, 0, 0.25, 1)`, fading over 0.5s.
- The brushstroke is one gentle curve (`M2 8 C70 2 170 2 298 7`) stretched to the words' width, sitting behind the text near the baseline. It draws left to right over 0.8s, starting 0.35s after the roll.
- At most five lines. On Today, lines come from the day's brief and never repeat a card's full content; tapping the line opens the matching card in the float stack.
- Pauses when the screen is off or the app is in the background. Screen readers get the first line only, plus "and 3 more" (no live region that keeps talking).
- Reduced motion: shows the first line with its brushstroke, still.
- Night: brushstrokes use the night print colours at 70%.

Flutter: see **Building it in Flutter**, item 10.
