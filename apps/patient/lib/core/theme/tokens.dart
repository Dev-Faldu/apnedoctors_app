import 'package:flutter/painting.dart';

/// Every colour, type style and size of the app lives here. No ad-hoc values anywhere else.
///
/// Design: "Kalighat pop" (docs/design/kalighat-pop). Values are the board's CSS values.
abstract final class AdColors {
  static const paper = Color(0xFFFAFAFA); // the page: soft white (the chosen system, 2026-11-30)
  static const paperClear = Color(0x00FAFAFA); // the page at 0 alpha, for fades into it
  static const vermilion = Color(0xFFC8302B); // brand, primary
  static const ink = Color(0xFF1A1410);
  static const haldi = Color(0xFFEFB12A); // turmeric
  static const green = Color(0xFF62A65A);
  static const indigo = Color(0xFF5674C4);
  static const heart = Color(0xFFE0484E);

  // supporting tones from kp.css
  static const body = Color(0xFF4A3F36);
  static const muted = Color(0xFF6B5E52);
  static const line = Color(0xFFEDEDED); // a hairline on soft white
  static const pink = Color(0xFFF59AA0);
  static const white = Color(0xFFFFFFFF);

  // doorway (N01Welcome)
  static const doorwayTop = Color(0xFFFFE9D2);
  static const doorwayBottom = Color(0xFFFFF6EC);
  static const marigold = Color(0xFFF08A2B);
  static const toranString = Color(0xFF7A4B12);

  // fields and quiet states (kp.css .field, .btn.off)
  static const fieldBorder = Color(0xFFE3E3E3);
  static const disabledFill = Color(0xFFEDEDED);
  static const focusRing = Color(0x24C8302B); // vermilion at 14%

  // Get started (G03): field states, tick, error text
  static const placeholder = Color(0xFF9A8D7C); // typed-text hint, never body copy
  static const lockedFill = Color(0xFFF3F3F3); // a field or button that can't be used right now
  static const lockedBorder = Color(0xFFE6E6E6);
  static const ring = Color(0x1FC8302B); // vermilion at 12%, around a focused or wrong field
  static const errorText = Color(0xFFA3221D); // deep vermilion: 6.6:1 on paper
  static const tick = Color(0xFF3F7F38); // "looks right": 4.9:1 against white
  static const okFill = Color(0xFFEEF6EC); // a verified code's tiles
  static const okText = Color(0xFF2F6A29); // on okFill: 5.9:1

  // About you (G05)
  static const softLine = Color(0xFFF2F2F2); // dividers inside white cards
  static const scrim = Color(0x731A1410); // ink at 45%, behind a sheet
  static const noteFill = Color(0xFFFFF3D6); // haldi tint behind a gentle "not this way" note
  static const whiteClear = Color(0x00FFFFFF); // white at 0 alpha, for fades into a white card

  // Her space (HS1): a blush that fills the top of the screen, chalk for days still to come, cream stickers
  static const herBlush = Color(0xFFFCE6E3);
  static const herChalk = Color(0xFFE29AA0);
  static const herCream = Color(0xFFFFF9F2);
  static const stickerShadow = Color(0x241A1410); // ink at 14%, under a die-cut sticker

  // Your emergency card (GS7): the deeper indigo and leaf a card can be, so white words read on them (AA)
  static const cardIndigo = Color(0xFF3F5AA6); // 6.4:1 with white
  static const cardLeaf = Color(0xFF3F7F38); // 4.9:1 with white
  static const cardShade = Color(0x2B000000); // the card's shadow on the paper

  // Notifications (GS8): the living lock screen at night, and a tap on it
  static const lockTop = Color(0xFF1C1730);
  static const lockBottom = Color(0xFF3A2B4F);
  static const noteCard = Color(0xF0FFFFFF); // white at 94%
  static const tileOn = Color(0xFFFFF1CC); // a haldi wash behind a kind that's on

  // Today: India's sky through the day (night reuses the lock screen's)
  static const skyDawnTop = Color(0xFFF6B3A0);
  static const skyDawnBottom = Color(0xFFFFE3C4);
  static const skyDayTop = Color(0xFFFFE7AE);
  static const skyDuskTop = Color(0xFFD9503F);
  static const skyDuskBottom = Color(0xFFF4A25B);
  static const doorWood = Color(0xFF9E2A24); // the temple doors' deep vermilion

  // Today's aura: India's colours for glowing light (rani pink and jamun purple join the palette)
  static const rani = Color(0xFFE0457B); // rani pink
  static const raniText = Color(0xFFB0175A); // rani for words on white: 6.4:1
  static const jamun = Color(0xFF4A2C7A); // jamun purple
  static const peach = Color(0xFFFFB39A);
  static const cream = Color(0xFFFFF1DC);
  static const mist = Color(0xFFD9E3FF); // a pale sky, by day
  static const night = Color(0xFF15111F); // the deepest night, under the aura
  static const zari = Color(0xFFF5C451); // gold thread: the light the rangoli is drawn in
  static const glassInk = Color(0xE61A1410); // ink at 90%, the floating bar

  // Partners (PR0–PR5, docs/product/specs/pro.md): ink is the pro colour; each kind has its accent
  static const proIndigo = Color(0xFF2E3B8F); // the partner side's action colour: white words on it at 10:1
  static const proWash = Color(0xFFEDEFFA); // a chosen tile or an attached document, on the partner side
  static const proInk = Color(0xFF0E0E0E);
  static const proPharmacy = Color(0xFFFFB8E0);
  static const proLab = Color(0xFFFF9F5A);
  static const proHospital = Color(0xFFA9D6FF);
  static const proInkLift = Color(0xFF25201C); // the ink card's lit corner
  static const paperSoft = Color(0xFFE3DCCF); // body words on ink: 14:1
  static const paperDim = Color(0xFFB9B0A3); // quieter words on ink: 9:1
  static const proSurface = Color(0x14FFFFFF); // a tile on ink: white at 8%
  static const proLine = Color(0x2EFFFFFF); // a tile's edge on ink: white at 18%
  static const proBad = Color(0xFFF59AA0); // what to fix, on ink: 9:1
  static const proGood = Color(0xFF9BD88F); // done, on ink: 12:1
  static const black40 = Color(0x66000000); // a card's shadow on ink

  // avatar tints on the "doctors online" chip
  static const avatarIndigo = Color(0xFFDCE3F5);
  static const avatarRose = Color(0xFFF9D9D6);
  static const avatarLeaf = Color(0xFFD7EBD3);
}

abstract final class AdFonts {
  static const anek = 'AnekLatin';
  static const anekExt = 'AnekLatinExt';
  static const kaushan = 'KaushanScript';
}

/// The colours of Google's "G", as their branding guidelines set them.
abstract final class GoogleBrand {
  static const blue = Color(0xFF4285F4);
  static const red = Color(0xFFEA4335);
  static const yellow = Color(0xFFFBBC05);
  static const green = Color(0xFF34A853);
}

/// Anek Latin is a variable font (wght 100–800, wdth 75–125, default wght 500), so every style sets
/// its axes explicitly. CSS `font-stretch: 112%` is `wdth 112`.
TextStyle anek({
  required double size,
  double weight = 400,
  double width = 100,
  double? height,
  double letterSpacing = 0,
  Color color = AdColors.ink,
}) {
  return TextStyle(
    fontFamily: AdFonts.anek,
    fontFamilyFallback: const [AdFonts.anekExt],
    fontSize: size,
    fontWeight: FontWeight.values[((weight / 100).round() - 1).clamp(0, 8)],
    fontVariations: [FontVariation('wght', weight), FontVariation('wdth', width)],
    height: height,
    leadingDistribution: TextLeadingDistribution.even, // CSS half-leading
    letterSpacing: letterSpacing,
    color: color,
  );
}

abstract final class AdType {
  /// Welcome headline: 50px, line-height .94, letter-spacing -1.6, width 112%, weight 800.
  static TextStyle display({bool compact = false}) =>
      anek(size: compact ? 40 : 50, weight: 800, width: 112, height: .94, letterSpacing: -1.6);

  /// Body copy (`.lede`): 17px / 1.45, body ink. 16px on short screens.
  static TextStyle lede({bool compact = false}) => anek(size: compact ? 16 : 17, height: 1.45, color: AdColors.body);

  static final button = anek(size: 19, weight: 800, width: 110, height: 21 / 19, color: AdColors.white);
  static final link = anek(size: 15, weight: 700, height: 17 / 15);
  static final linkUnderlined = link.copyWith(decoration: TextDecoration.underline, decorationColor: AdColors.ink);
  static final chip = anek(size: 15, weight: 700, height: 17 / 15);
  static final avatar = anek(size: 11, weight: 800, height: 1);
  static final bubble = anek(size: 16, weight: 800, height: 1);

  /// Screen headlines below Welcome's (lowercase, as on Welcome): 34px, wide and heavy.
  static TextStyle headline({bool compact = false}) =>
      anek(size: compact ? 30 : 34, weight: 800, width: 112, height: 1.02, letterSpacing: -.8);

  /// Typed into fields (kp.css .field): 19px, weight 600.
  static final field = anek(size: 19, weight: 600, height: 1.2);
  static final fieldPrefix = anek(size: 19, weight: 700, height: 1.2);
  static final otpDigit = anek(size: 28, weight: 800, width: 100, height: 1.1);

  /// Errors and hints under a field: 16px so they are body-size readable.
  static final error = anek(size: 16, weight: 600, height: 1.35, color: AdColors.vermilion);
  static final hint = anek(size: 16, height: 1.35, color: AdColors.muted);
  static final buttonDisabled = anek(size: 19, weight: 800, width: 110, height: 21 / 19, color: AdColors.muted);
}

/// Get started (G03) and the screens built on kp.css `.btn`, `.field`, `.lab`.
abstract final class KpType {
  /// The screen headline: 46 px / .94, wide and heavy. 36 px on a short phone with the keyboard open.
  static TextStyle h1({bool compact = false}) =>
      anek(size: compact ? 36 : 46, weight: 800, width: 112, height: .94, letterSpacing: compact ? -1 : -1.4);

  /// A field's label: 14 px bold, muted.
  static final label = anek(size: 14, weight: 700, height: 16 / 14, color: AdColors.muted);

  /// The +91 in the phone field.
  static final countryCode = anek(size: 20, weight: 700, width: 105, height: 22 / 20);

  /// Digits of the phone number, each drawn in its own slot.
  static final digits = anek(size: 24, weight: 600, width: 104, height: 1.25);

  /// A digit in a code tile.
  static final codeDigit = anek(size: 30, weight: 800, width: 105, height: 1.15);

  /// The number in the "sent to" pill.
  static final pillNumber = anek(size: 17, weight: 700, height: 1.2);
  static final pillAction = anek(size: 15, weight: 800, height: 1.2, color: AdColors.vermilion);

  /// A row title in a choices card ("Send it again") and its quiet second line.
  static final rowTitle = anek(size: 17, weight: 700, height: 1.25);
  static final rowSub = anek(size: 14, height: 1.35, color: AdColors.muted);
  static final cardTitle = anek(size: 15, weight: 800, height: 1.2);

  /// A good outcome under a field ("Verified").
  static final helpGood = anek(size: 16, weight: 700, height: 1.35, color: AdColors.okText);

  /// The line under a field: body size, so it reads as easily as the rest.
  static final help = anek(size: 16, height: 1.35, color: AdColors.muted);
  static final helpBad = anek(size: 16, weight: 600, height: 1.35, color: AdColors.errorText);

  /// kp.css `.btn`: 18 px, heavy and wide.
  static final button = anek(size: 18, weight: 800, width: 110, height: 20 / 18, color: AdColors.white);
  static final buttonOff = button.copyWith(color: AdColors.muted);

  /// The Google button's label: 17 px bold, normal width.
  static final google = anek(size: 17, weight: 700, height: 19 / 17);

  /// The "or" between the two ways in.
  static final or = anek(size: 14, weight: 700, height: 16 / 14, color: AdColors.muted);

  /// The fine print and its links.
  static final terms = anek(size: 14, height: 1.45, color: AdColors.muted);
  static final termsLink = terms.copyWith(
    color: AdColors.ink,
    fontWeight: FontWeight.w700,
    fontVariations: const [FontVariation('wght', 700), FontVariation('wdth', 100)],
    decoration: TextDecoration.underline,
    decorationColor: AdColors.ink,
  );

  /// "Already have an account? Sign in": the question quiet, the way in strong.
  static final signIn = anek(size: 16, weight: 600, height: 1.25, color: AdColors.body);
  static final signInStrong = anek(size: 16, weight: 800, height: 1.25, color: AdColors.vermilion);

  /// The ink pill that slides in when the phone is offline.
  static final offline = anek(size: 15, weight: 700, height: 1.3, color: AdColors.paper);

  // ---- About you (G05) ----

  /// What the a says in its speech bubble (kp.css `.bub`): 20 px, heavy, a little wide. 17 px in the top bar.
  static TextStyle bubble({bool compact = false}) =>
      anek(size: compact ? 17 : 20, weight: 800, width: 108, height: 1.15);

  /// The line under a headline that says why we ask: body size.
  static final why = anek(size: 16, height: 1.45, color: AdColors.body);

  /// A name as it is typed.
  static final nameInput = anek(size: 22, weight: 600, height: 1.2);
  static final namePlaceholder = nameInput.copyWith(color: AdColors.placeholder);

  /// A small grey word beside a label ("optional").
  static final labelAside = anek(size: 14, weight: 600, height: 16 / 14, color: AdColors.muted);

  /// The birthday wheel: the chosen month and year, and the ones around it.
  static final wheelChosen = anek(size: 24, weight: 800, width: 104, height: 1.1, color: AdColors.white);
  static final wheelOther = anek(size: 20, weight: 600, height: 1.1, color: AdColors.muted);

  /// "That makes you 22."
  static final ageLine = anek(size: 17, weight: 700, height: 1.3);
  static final ageLineNumber = anek(size: 17, weight: 800, height: 1.3, color: AdColors.vermilion);

  /// The big age on "about how old are you?".
  static final bigAge = anek(size: 104, weight: 800, width: 118, height: .92, letterSpacing: -3);
  static final bigAgeUnit = anek(size: 16, weight: 700, height: 1.2, color: AdColors.muted);

  /// An answer to pick ("Woman").
  static final choice = anek(size: 19, weight: 700, height: 1.2);

  /// An underlined way to answer differently ("Only know your age?").
  static final textLink = anek(
    size: 16,
    weight: 700,
    height: 1.25,
  ).copyWith(decoration: TextDecoration.underline, decorationColor: AdColors.ink, decorationThickness: 1.6);

  /// The confirm sheet's question.
  static final sheetTitle = anek(size: 30, weight: 800, width: 112, height: .98, letterSpacing: -.8);

  /// The card of what you told us.
  static final cardName = anek(size: 26, weight: 800, width: 108, height: 1.1);
  static final cardKey = anek(size: 16, weight: 600, height: 1.3, color: AdColors.muted);
  static final cardValue = anek(size: 17, weight: 800, height: 1.3);

  // ---- Your health, your rules (G06) ----

  /// A promise's name ("What we keep").
  static final promiseTitle = anek(size: 17, weight: 800, height: 1.2);

  /// An optional use and the line under it: both body size.
  static final toggleTitle = anek(size: 16, weight: 700, height: 1.3);
  static final toggleSub = anek(size: 16, height: 1.35, color: AdColors.muted);

  /// Inside the dashed circle where the seal will land ("sealed when you agree").
  static final sealSpot = anek(size: 14, weight: 700, height: 1.05, color: AdColors.muted);

  /// The privacy notice: a section's heading, and a blank still to be filled ("[NAME]").
  static final noticeHeading = anek(size: 18, weight: 800, width: 108, height: 1.25);
  static final noticeBlank = anek(size: 16, weight: 800, height: 1.45);

  /// Childline's number on See you at 13.
  static final helpline = anek(size: 24, weight: 800, width: 105, height: 1.1, color: AdColors.vermilion);

  // ---- Your emergency card (GS7) ----

  /// Small capitals on the card ("EMERGENCY", "BLOOD"), spaced like a printed card.
  static final cardLabel = anek(size: 14, weight: 800, width: 115, height: 1, letterSpacing: 1.6);

  /// The blood group, the biggest thing on the card.
  static final cardBlood = anek(size: 64, weight: 800, width: 118, height: .9, letterSpacing: -1.5);

  /// The name on the card, and a contact's name on its back.
  static final cardHolder = anek(size: 24, weight: 800, width: 110, height: 1.05);
  static final cardContact = anek(size: 18, weight: 800, width: 106, height: 1.1);

  /// A number, a pill, a quiet line on the card.
  static final cardNumber = anek(size: 16, weight: 700, width: 104, height: 1.2);
  static final cardPill = anek(size: 14, weight: 700, height: 1.15);
  static final cardQuiet = anek(size: 14, weight: 600, height: 1.25);

  /// A blood group to pick, inside its drop.
  static final dropGroup = anek(size: 22, weight: 800, width: 108, height: 1);

  // ---- Notifications (GS8) ----

  /// The lock screen's clock and date.
  static final lockTime = anek(size: 60, weight: 700, width: 104, height: 1, color: AdColors.white, letterSpacing: -1);
  static final lockDate = anek(size: 16, weight: 600, height: 1.2, color: AdColors.white);

  /// A tap on the lock screen: who it's from, and what it says.
  static final noteApp = anek(size: 13, weight: 800, height: 1.1, color: AdColors.muted);
  static final noteText = anek(size: 15, weight: 600, height: 1.25);

  /// A kind of tap to say yes to.
  static final tileLabel = anek(size: 16, weight: 700, height: 1.2);

  // ---- Today, the aura ----

  /// "good evening" thin and tall; the name huge and wide: one family, two voices.
  static final helloThin = anek(size: 30, weight: 300, width: 75, height: 1.05, letterSpacing: .2);
  static final helloName = anek(size: 72, weight: 800, width: 125, height: .9, letterSpacing: -2.5);

  /// A widget's big number ("13") and the small word beside it.
  /// Her day, big in the middle of her ring (sized to the ring).
  static final ringDay = anek(size: 72, weight: 800, width: 112, height: .9, letterSpacing: -2);
  static final widgetNumber = anek(size: 84, weight: 800, width: 75, height: .86, letterSpacing: -2);
  static final widgetLabel = anek(size: 14, weight: 800, width: 115, height: 1, letterSpacing: 1.4);

  /// A section's label in caps over cards ("FOR YOU", "YOUR CARD"), and the date on Today: 13 px, muted.
  static final sectionLabel = anek(size: 13, weight: 800, height: 1.1, letterSpacing: 1.6, color: AdColors.muted);
  static final widgetLine = anek(size: 16, weight: 600, height: 1.25);

  /// The date chip, and the typed suggestion in the Ask widget.
  static final chipText = anek(size: 14, weight: 700, height: 1.1);
  static final typed = anek(size: 20, weight: 700, width: 104, height: 1.2);

  // ---- Today ----

  /// The greeting, Today's headline: the biggest words in the app after Welcome.
  static final greeting = anek(size: 50, weight: 800, width: 114, height: .92, letterSpacing: -1.6);
  static final todayDate = anek(size: 16, weight: 700, height: 1.2);

  /// A tile's name, and the small line under it.
  static final tileTitle = anek(size: 20, weight: 800, width: 110, height: 1.05);
  static final tileSub = anek(size: 16, weight: 600, height: 1.25, color: AdColors.body);

  /// The Ask bar's hint, a suggestion, a tab's name.
  static final askHint = anek(size: 17, weight: 700, height: 1.2, color: AdColors.muted);
  static final suggestion = anek(size: 16, weight: 700, height: 1.2);
  static final tab = anek(size: 13, weight: 700, height: 1.1, color: AdColors.muted);

  /// A message in the Ask sheet.
  static final message = anek(size: 16, weight: 500, height: 1.4);

  // ---- Her space (HS1) ----

  /// The tilted sticker on her ring ("day 13"): heavy and wide, the number bigger.
  static final daySticker = anek(size: 17, weight: 800, width: 110, height: 1, color: AdColors.white);
  static final dayStickerNumber = anek(size: 26, weight: 800, width: 112, height: 1, color: AdColors.haldi);

  /// "her space" in the top bar.
  static final spaceTitle = anek(size: 19, weight: 800, width: 110, height: 1.1);

  /// A mood sticker's name, under it.
  static final stickerLabel = anek(size: 16, weight: 700, height: 1.15);

  /// A day to pick: the weekday small, the date big.
  static final tileDay = anek(size: 14, weight: 700, height: 1.1, color: AdColors.muted);
  static final tileDate = anek(size: 24, weight: 800, width: 108, height: 1.05);

  // ---- Find and book (FB1–FB5, PR10) ----

  /// A doctor's name, in its own case (never lowercased): heavy and wide.
  static final doctorName = anek(size: 32, weight: 800, width: 110, height: 1.02, letterSpacing: -.6);

  /// The initials in a doctor's round, small and big.
  static final initials = anek(size: 18, weight: 800, width: 110, height: 1);
  static final initialsBig = anek(size: 30, weight: 800, width: 110, height: 1);

  /// A free time to pick.
  static final slot = anek(size: 17, weight: 800, height: 1.1);

  /// The visit ticket: the day, and the time big.
  static final ticketDay = anek(size: 22, weight: 800, width: 108, height: 1.1);
  static final ticketTime = anek(size: 44, weight: 800, width: 112, height: .95, letterSpacing: -1.2);

  /// A status in a small pill.
  static final pill = anek(size: 14, weight: 800, height: 1.1);

  /// The word in the ticket's round stamp (BOOKED): a mark, not reading text, so smaller than body.
  static final stamp = anek(size: 11, weight: 800, width: 115, height: 1, letterSpacing: 1.4, color: AdColors.okText);
}

/// The one card in the app (the chosen system: soft white, floating cards): pure white, no border, lifted on a soft
/// shadow. [card] for cards and fields, [lift] for small things (chips, a raised button), [deep] for the ink objects.
abstract final class AdShadow {
  static const card = [
    BoxShadow(color: Color(0x0D1A1410), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x381A1410), blurRadius: 28, spreadRadius: -16, offset: Offset(0, 12)),
  ];
  static const lift = [BoxShadow(color: Color(0x401A1410), blurRadius: 12, spreadRadius: -8, offset: Offset(0, 4))];
  static const deep = [BoxShadow(color: Color(0x8C1A1410), blurRadius: 28, spreadRadius: -16, offset: Offset(0, 14))];
}

abstract final class AdSpace {
  static const side = 24.0; // every screen's side margin
}
