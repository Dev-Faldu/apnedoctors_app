import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../../core/theme/tokens.dart';
import '../get_started/phone_code_sender.dart' show SendCopy;

/// GS7 your emergency card (the whole app, decided, 2026-11-29): the card that speaks for you when you can't. A
/// collectible you build answer by answer and make your own; kept on the phone so it works offline, and in your
/// account (`public.save_emergency_card`) so it follows you.

enum BloodGroup {
  aPos('A+', 'A', true),
  aNeg('A-', 'A', false),
  bPos('B+', 'B', true),
  bNeg('B-', 'B', false),
  abPos('AB+', 'AB', true),
  abNeg('AB-', 'AB', false),
  oPos('O+', 'O', true),
  oNeg('O-', 'O', false);

  const BloodGroup(this.server, this.letters, this.positive);
  final String server;
  final String letters;
  final bool positive;

  /// As printed on the card: a real minus sign.
  String get printed => '$letters${positive ? '+' : '−'}';

  /// As a screen reader says it.
  String get spoken => '$letters ${positive ? 'positive' : 'negative'}';

  static BloodGroup? from(Object? s) {
    for (final b in values) {
      if (b.server == s) return b;
    }
    return null;
  }
}

/// Who someone is to you. The server keeps the same words.
enum Relation {
  mumma('mumma', 'Mumma'),
  papa('papa', 'Papa'),
  didi('didi', 'Didi'),
  bhai('bhai', 'Bhai'),
  partner('partner', 'Partner'),
  friend('friend', 'Friend'),
  other('other', 'Someone else');

  const Relation(this.server, this.label);
  final String server;
  final String label;

  static Relation? from(Object? s) {
    for (final r in values) {
      if (r.server == s) return r;
    }
    return null;
  }
}

/// The colour you pick for your card: its paper, and the ink and accent that read on it (WCAG AA for the words).
enum CardColour {
  vermilion('vermilion', 'Vermilion', AdColors.vermilion, AdColors.white, AdColors.haldi),
  haldi('haldi', 'Haldi', AdColors.haldi, AdColors.ink, AdColors.vermilion),
  indigo('indigo', 'Indigo', AdColors.cardIndigo, AdColors.white, AdColors.haldi),
  green('green', 'Leaf', AdColors.cardLeaf, AdColors.white, AdColors.haldi),
  ink('ink', 'Ink', AdColors.ink, AdColors.white, AdColors.haldi);

  const CardColour(this.server, this.label, this.paper, this.onPaper, this.accent);
  final String server;
  final String label;
  final Color paper;

  /// The words on the card.
  final Color onPaper;
  final Color accent;

  static CardColour from(Object? s) => values.firstWhere((c) => c.server == s, orElse: () => vermilion);
}

@immutable
class CardContact {
  const CardContact({required this.name, required this.relation, required this.phone});
  final String name;
  final Relation relation;

  /// Ten digits, an Indian mobile number.
  final String phone;

  /// "98765 43210", as Indians write it.
  String get printed => phone.length == 10 ? '${phone.substring(0, 5)} ${phone.substring(5)}' : phone;

  Map<String, String> toJson() => {'name': name, 'relation': relation.server, 'phone': phone};

  static CardContact? fromJson(Object? j) {
    if (j is! Map) return null;
    final r = Relation.from(j['relation']);
    final name = j['name'], phone = j['phone'];
    if (r == null || name is! String || phone is! String) return null;
    return CardContact(name: name, relation: r, phone: phone);
  }

  @override
  bool operator ==(Object other) =>
      other is CardContact && other.name == name && other.relation == relation && other.phone == phone;

  @override
  int get hashCode => Object.hash(name, relation, phone);
}

/// Everything on the card.
@immutable
class EmergencyCard {
  const EmergencyCard({
    this.blood,
    this.allergies = const [],
    this.conditions = const [],
    this.contacts = const [],
    this.colour = CardColour.vermilion,
  });

  final BloodGroup? blood;
  final List<String> allergies;
  final List<String> conditions;
  final List<CardContact> contacts;
  final CardColour colour;

  static const maxItems = 12, maxContacts = 2, maxLength = 40;

  EmergencyCard copyWith({
    BloodGroup? blood,
    bool clearBlood = false,
    List<String>? allergies,
    List<String>? conditions,
    List<CardContact>? contacts,
    CardColour? colour,
  }) => EmergencyCard(
    blood: clearBlood ? null : blood ?? this.blood,
    allergies: allergies ?? this.allergies,
    conditions: conditions ?? this.conditions,
    contacts: contacts ?? this.contacts,
    colour: colour ?? this.colour,
  );

  Map<String, Object?> toJson() => {
    'blood_group': blood?.server,
    'allergies': allergies,
    'conditions': conditions,
    'contacts': [for (final c in contacts) c.toJson()],
    'colour': colour.server,
  };

  /// A card from the server or the phone, read carefully: anything it can't understand is left out, never guessed.
  static EmergencyCard? fromJson(Object? j) {
    if (j is! Map) return null;
    List<String> words(Object? x) => [
      for (final w in (x is List ? x : const [])) ?(w is String && w.trim().isNotEmpty ? w : null),
    ];
    return EmergencyCard(
      blood: BloodGroup.from(j['blood_group']),
      allergies: words(j['allergies']),
      conditions: words(j['conditions']),
      contacts: [for (final c in (j['contacts'] is List ? j['contacts'] as List : const [])) ?CardContact.fromJson(c)],
      colour: CardColour.from(j['colour']),
    );
  }

  String encode() => jsonEncode(toJson());
  static EmergencyCard? decode(String? s) {
    if (s == null) return null;
    try {
      return fromJson(jsonDecode(s));
    } catch (_) {
      return null;
    }
  }
}

/// A word typed for a list, tidied the way the server tidies it (trimmed, spaces squeezed). Null: nothing to add.
/// Pure, so it is tested.
String? tidyItem(String typed) {
  final t = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (t.isEmpty) return null;
  return t.length > EmergencyCard.maxLength ? t.substring(0, EmergencyCard.maxLength).trimRight() : t;
}

/// [list] with [item] added at the end, unless it's already there (any case) or the list is full.
List<String> withItem(List<String> list, String item) =>
    list.length >= EmergencyCard.maxItems || list.any((x) => x.toLowerCase() == item.toLowerCase())
    ? list
    : [...list, item];

enum CardStep { blood, allergies, conditions, contacts, colour, ready }

/// The words of the card and its builder. Headlines lowercase, as everywhere in the app.
abstract final class CardCopy {
  static String headline(CardStep s) => switch (s) {
    CardStep.blood => 'your blood\ngroup?',
    CardStep.allergies => 'allergic to\nanything?',
    CardStep.conditions => 'anything a doctor\nshould know?',
    CardStep.contacts => 'who should\nthey call?',
    CardStep.colour => 'make it\nyours.',
    CardStep.ready => 'it speaks\nfor you now.',
  };

  static String lede(CardStep s, {required bool teen}) => switch (s) {
    CardStep.blood =>
      'If you ever can’t speak, this card tells a helper what matters. Not sure of your group? Skip it.',
    CardStep.allergies => 'Food, medicines, anything. Type one, add it, add another.',
    CardStep.conditions => 'Only what a doctor has already told you. Type one and add it.',
    CardStep.contacts =>
      teen
          ? 'Up to two people a helper can call for you. A parent is a good first one.'
          : 'Up to two people a helper can call for you.',
    CardStep.colour => 'Pick its colour. Tap the card to flip it, drag to tilt it.',
    CardStep.ready => 'It’s kept on this phone, so it works without internet. Change it any time.',
  };

  static const next = 'Continue';
  static const save = 'Save my card';
  static const saving = 'Saving';
  static const skipBlood = 'I don’t know yet';
  static const skipList = 'Nothing I know of';
  static const skipContacts = 'Not now';
  static const add = 'Add';
  static String remove(String what) => 'Remove $what';

  static const allergyLabel = 'An allergy';
  static const allergyHint = 'Type it here';
  static const conditionLabel = 'Something a doctor told you';
  static const conditionHint = 'Type it here';
  static const relationLabel = 'Who they are to you';
  static const nameLabel = 'Their name';
  static const nameHint = 'Name';
  static const numberHelp = 'A helper can call this number.';
  static const addContact = 'Add to my card';
  static const full = 'That’s the most a card can hold.';

  // on the card itself
  static const cardTitle = 'emergency';
  static const bloodTag = 'blood';
  static const noBlood = '?';
  static const allergicTo = 'allergic to';
  static const nothingYet = 'nothing added';
  static const whoToCall = 'who to call';
  static const doctorKnows = 'a doctor should know';
  static const call112 = 'in an emergency, call 112';
  static const nobodyYet = 'add someone';

  static const notSaved = 'That didn’t save. It’s kept on this phone; try again in a moment.';
  static const consentFirst = 'Agree to your rules first, then save your card.';
  static String refused(String word) => switch (word) {
    'consent_needed' => consentFirst,
    'contact_not_kept' => 'Check the numbers: Indian mobile numbers, ten digits.',
    'allergy_not_kept' || 'condition_not_kept' => 'Keep each one under 40 letters.',
    _ => notSaved,
  };

  /// Screen readers hear the whole card as words.
  static String spoken(EmergencyCard c, {required String name}) {
    final who = name.isEmpty ? 'Your emergency card.' : '$name’s emergency card.';
    final blood = c.blood == null ? ' Blood group not added.' : ' Blood group ${c.blood!.spoken}.';
    final allergies = c.allergies.isEmpty ? '' : ' Allergic to ${c.allergies.join(', ')}.';
    final conditions = c.conditions.isEmpty ? '' : ' A doctor should know: ${c.conditions.join(', ')}.';
    final call = c.contacts.isEmpty
        ? ''
        : ' Call ${c.contacts.map((p) => '${p.relation.label}, ${p.name}, ${p.printed.split('').join(' ')}').join('; ')}.';
    return '$who$blood$allergies$conditions$call';
  }
}

/// What happened when the card was saved.
sealed class CardResult {
  const CardResult();
}

/// Saved; setup goes on to [nextStep] ('notifications').
class CardSaved extends CardResult {
  const CardSaved(this.nextStep);
  final String nextStep;
}

class CardRefused extends CardResult {
  const CardRefused(this.word);
  final String word;
}

class CardFailed extends CardResult {
  const CardFailed(this.message);
  final String message;
}

/// Talks to the server about the card. Screens ask; tests swap in their own.
abstract class CardService {
  Future<CardResult> save(EmergencyCard card);

  /// Null when there's none, or it couldn't be read.
  Future<EmergencyCard?> load();
}

class SupabaseCardService implements CardService {
  SupabaseCardService(this.client, {this.timeout = const Duration(seconds: 15)});
  final SupabaseClient client;
  final Duration timeout;

  @override
  Future<CardResult> save(EmergencyCard card) async {
    try {
      final j = card.toJson();
      final r = await client
          .rpc<dynamic>(
            'save_emergency_card',
            params: {
              'blood_group': j['blood_group'],
              'allergies': j['allergies'],
              'conditions': j['conditions'],
              'contacts': j['contacts'],
              'colour': j['colour'],
            },
          )
          .timeout(timeout);
      final next = r is Map ? r['next_step'] : null;
      return next is String ? CardSaved(next) : const CardFailed(SendCopy.unreachable);
    } on PostgrestException catch (e) {
      return CardRefused(e.message);
    } catch (_) {
      return const CardFailed(CardCopy.notSaved);
    }
  }

  @override
  Future<EmergencyCard?> load() async {
    try {
      return EmergencyCard.fromJson(await client.rpc<dynamic>('my_emergency_card').timeout(timeout));
    } catch (_) {
      return null;
    }
  }
}

final cardServiceProvider = Provider<CardService>((ref) => SupabaseCardService(ref.read(supabaseProvider)));
