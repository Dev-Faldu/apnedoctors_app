import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../../core/theme/tokens.dart';
import '../companion/ai_gate.dart';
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

// ---- your card, from your words (GS7b) -------------------------------------------------------------------------

/// Words for filling the card by saying it (GS7b).
abstract final class WordsCopy {
  static const pill = 'Say it in your words';
  static const pillSub = 'I’ll fill your card. Only what you say goes on it.';
  static const title = 'tell me, like\nyou’d tell a friend.';
  static const lede = 'Your blood group, allergies, what a doctor told you, and who to call.';
  static const hint = 'I’m B+. Allergic to penicillin. Call Mumma, 98765 43210.';
  static const mic = 'To talk instead, tap the mic on your keyboard.';
  static const fill = 'Fill my card';
  static const reading = 'Reading';
  static const heardTitle = 'here’s what\nI heard.';
  static const heardLede = 'Only what you said. Remove anything that isn’t right.';
  static const blood = 'Blood group';
  static const allergies = 'Allergic to';
  static const conditions = 'A doctor told you';
  static const contacts = 'Who to call';
  static const apply = 'Put it on my card';
  static const again = 'Say it again';
  static const close = 'Close';
  static String remove(String what) => 'Remove $what';
  static const nothing =
      'I couldn’t find anything for your card in that. Try your blood group, an allergy, or who to call.';
  static const notReady = 'Filling your card from your words isn’t switched on yet. Tap your answers below for now.';
  static const failed = 'I couldn’t read that just now. Try again in a moment.';
  static const consent = 'Agree to your rules first, then I can read it.';
  static const slowDown = 'That’s a lot for one hour. Take a breath, then try again in a bit.';
  static String call(String number) => 'Call ${number.split('').join(' ')}';

  /// What a person may type at most (the server reads up to 1200 characters).
  static const maxLength = 600;
}

/// What the assistant made of someone's words.
sealed class CardRead {
  const CardRead();
}

/// What it heard: only things they said (the server checks every item against their words).
class CardHeard extends CardRead {
  const CardHeard(this.heard);
  final EmergencyCard heard;
}

/// The crisis screen answered: real help, with numbers to call; the card is left alone.
class CardScreened extends CardRead {
  const CardScreened(this.reply, this.call);
  final String reply;
  final List<String> call;
}

/// It couldn't read it: `not_ready`, `consent_needed`, `slow_down`, `needs_plan` (reading words comes with a paid
/// plan), `limit` (back at [resetsAt]), `failed` (and anything unknown reads as failed).
class CardReadProblem extends CardRead {
  const CardReadProblem(this.word, {this.which, this.resetsAt});
  final String word;
  final String? which;
  final DateTime? resetsAt;
}

/// The `ask` function's answer in card mode, read carefully. Pure, so every shape is tested.
CardRead cardReadFrom(Object? data) {
  if (data is! Map) return const CardReadProblem('failed');
  switch (data['kind']) {
    case 'card':
      final c = data['card'];
      if (c is! Map) return const CardReadProblem('failed');
      final contacts = <CardContact>[];
      for (final raw in (c['contacts'] is List ? c['contacts'] as List : const [])) {
        if (raw is! Map) continue;
        final phone = '${raw['phone'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
        final name = tidyItem('${raw['name'] ?? ''}');
        // only an Indian mobile, only with a name; an unknown relation is "someone else"
        if (name == null || !RegExp(r'^[6-9]\d{9}$').hasMatch(phone)) continue;
        contacts.add(CardContact(name: name, relation: Relation.from(raw['relation']) ?? Relation.other, phone: phone));
      }
      List<String> words(Object? x) => [
        for (final w in (x is List ? x : const [])) ?(w is String ? tidyItem(w) : null),
      ];
      return CardHeard(
        EmergencyCard(
          blood: BloodGroup.from(c['blood_group']),
          allergies: words(c['allergies']),
          conditions: words(c['conditions']),
          contacts: contacts,
        ),
      );
    case 'screen':
      final reply = data['reply'];
      if (reply is! String) return const CardReadProblem('failed');
      return CardScreened(reply, [
        for (final n in (data['call'] is List ? data['call'] as List : const [])) ?(n is String ? n : null),
      ]);
    case 'limit':
      return CardReadProblem(
        'limit',
        which: data['which'] == 'week' ? 'week' : 'window',
        resetsAt: data['resets_at'] is String ? DateTime.tryParse(data['resets_at'] as String)?.toUtc() : null,
      );
    case final String word
        when const {
          'not_ready',
          'consent_needed',
          'slow_down',
          'needs_parent',
          'needs_plan',
          'needs_credit',
        }.contains(word):
      return CardReadProblem(word);
    default:
      return const CardReadProblem('failed');
  }
}

/// Whether nothing at all was heard.
bool heardNothing(EmergencyCard h) =>
    h.blood == null && h.allergies.isEmpty && h.conditions.isEmpty && h.contacts.isEmpty;

/// What was heard, added to the card: a blood group they said replaces the one picked; allergies and what a doctor told
/// them are added once each (any case), up to the card's limit; people to call are added up to two, the same number
/// never twice. Nothing on the card is removed. Pure, so it is tested.
EmergencyCard mergeHeard(EmergencyCard card, EmergencyCard heard) {
  var allergies = card.allergies;
  for (final a in heard.allergies) {
    allergies = withItem(allergies, a);
  }
  var conditions = card.conditions;
  for (final c in heard.conditions) {
    conditions = withItem(conditions, c);
  }
  final contacts = [...card.contacts];
  for (final p in heard.contacts) {
    if (contacts.length >= EmergencyCard.maxContacts) break;
    if (contacts.any((c) => c.phone == p.phone)) continue;
    contacts.add(p);
  }
  return card.copyWith(blood: heard.blood, allergies: allergies, conditions: conditions, contacts: contacts);
}

/// Reads someone's words for their card. The screen asks; tests swap in their own.
abstract class CardReader {
  Future<CardRead> read(String words);
}

/// Through the `ask` edge function's card mode: the crisis screen first, then the model, then every item checked
/// against what they wrote, on the server.
class SupabaseCardReader implements CardReader {
  SupabaseCardReader(this.client, {this.timeout = const Duration(seconds: 40)});
  final SupabaseClient client;
  final Duration timeout;

  @override
  Future<CardRead> read(String words) async {
    final stop = await aiGate(client, words);
    if (stop != null) return cardReadFrom(stop);
    try {
      final r = await client.functions.invoke('ask', body: {'mode': 'card', 'text': words}).timeout(timeout);
      return cardReadFrom(r.data);
    } on FunctionException catch (e) {
      return cardReadFrom(e.details);
    } catch (_) {
      return const CardReadProblem('failed');
    }
  }
}

final cardReaderProvider = Provider<CardReader>((ref) => SupabaseCardReader(ref.read(supabaseProvider)));
