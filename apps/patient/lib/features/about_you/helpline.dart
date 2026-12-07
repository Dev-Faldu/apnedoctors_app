import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the phone's dialler with a number. Tests swap in their own.
typedef Dialler = Future<void> Function(String number);

final diallerProvider = Provider<Dialler>(
  (ref) => (number) async {
    try {
      await launchUrl(Uri(scheme: 'tel', path: number));
    } catch (_) {
      // no dialler (a tablet): the number is on the screen to call another way
    }
  },
);
