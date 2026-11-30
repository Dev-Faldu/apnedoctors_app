import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/backend/backend.dart';
import '../../core/theme/tokens.dart';
import '../consent/consent_parts.dart' show KpSwitch;
import 'pro_art.dart' show ProType;

/// PR8 · the verified doctor (docs/product/specs/pro.md): their directory entry, and "Here for patients", the switch
/// that says "I'm here" every minute while their home is open (`set_doctor_presence`), so Welcome's live count
/// includes them. Off, leaving the screen, or the app going to the background: away at once (PR-35, PR-36).

/// A verified doctor's own entry.
@immutable
class MyDoctor {
  const MyDoctor({required this.fullName, this.online = false});
  final String fullName;
  final bool online;
}

/// Reads `my_doctor()`. Pure.
MyDoctor? myDoctorFrom(Object? raw) => raw is Map && raw['full_name'] is String
    ? MyDoctor(fullName: raw['full_name'] as String, online: raw['online'] == true)
    : null;

abstract class DoctorService {
  /// The signed-in person's verified entry, or null (not verified, or unreachable).
  Future<MyDoctor?> me();

  /// Here (true) or away (false). Whether the server took it.
  Future<bool> here(bool online);
}

class SupabaseDoctorService implements DoctorService {
  SupabaseDoctorService(this._client);
  final SupabaseClient _client;

  @override
  Future<MyDoctor?> me() async {
    try {
      return myDoctorFrom(await _client.rpc<dynamic>('my_doctor').timeout(const Duration(seconds: 10)));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> here(bool online) async {
    try {
      await _client
          .rpc<dynamic>('set_doctor_presence', params: {'online': online})
          .timeout(const Duration(seconds: 10));
      return true;
    } catch (_) {
      return false;
    }
  }
}

final doctorServiceProvider = Provider<DoctorService>((ref) => SupabaseDoctorService(ref.read(supabaseProvider)));

abstract final class DoctorCopy {
  static const title = 'Here for patients';
  static const offLine = 'When it’s on, people opening ApneDoctors see that a verified doctor is here.';
  static const onLine = 'Online now. You stay online while this screen is open.';
  static const failed = 'Couldn’t change that. Try again.';
  static const next = 'Patients can book you once your practice and hours are in.';
}

/// How often a doctor who is here says so (the server counts the last two minutes).
const presenceBeat = Duration(seconds: 60);

/// The switch card. Keeps them online while it's on screen and the app is in front; away otherwise.
class HereForPatients extends ConsumerStatefulWidget {
  const HereForPatients({super.key});

  @override
  ConsumerState<HereForPatients> createState() => _HereForPatientsState();
}

class _HereForPatientsState extends ConsumerState<HereForPatients> {
  bool _on = false;
  bool _busy = false;
  bool _known = false;
  String? _note;
  Timer? _beat;
  late final AppLifecycleListener _life;
  late final DoctorService _service;

  @override
  void initState() {
    super.initState();
    _service = ref.read(doctorServiceProvider);
    _life = AppLifecycleListener(onHide: _away, onShow: _back);
    _service.me().then((d) {
      if (!mounted) return;
      setState(() => _known = d != null);
      // still counted from a moment ago (the app was closed while on): carry on saying so while the home is open
      if (d?.online ?? false) _set(true);
    });
  }

  @override
  void dispose() {
    _beat?.cancel();
    _life.dispose();
    if (_on) unawaited(_service.here(false));
    super.dispose();
  }

  void _startBeat() {
    _beat?.cancel();
    _beat = Timer.periodic(presenceBeat, (_) => _service.here(true));
  }

  Future<void> _set(bool on) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _note = null;
    });
    final ok = await _service.here(on);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) {
        _on = on;
      } else {
        _note = DoctorCopy.failed;
      }
    });
    if (ok && on) {
      _startBeat();
    } else if (ok) {
      _beat?.cancel();
    }
  }

  // the app went to the background: away now, back on when it returns (the switch stays on)
  void _away() {
    if (!_on) return;
    _beat?.cancel();
    _service.here(false);
  }

  void _back() {
    if (!_on) return;
    _service.here(true);
    _startBeat();
  }

  @override
  Widget build(BuildContext context) {
    if (!_known) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      decoration: const BoxDecoration(
        color: AdColors.white,
        borderRadius: BorderRadius.all(Radius.circular(22)),
        boxShadow: AdShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _on ? AdColors.tick : AdColors.fieldBorder,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(child: Text(DoctorCopy.title, style: ProType.tileTitle)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Semantics(
                      liveRegion: true,
                      child: Text(_on ? DoctorCopy.onLine : DoctorCopy.offLine, style: ProType.tileSub),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              KpSwitch(
                value: _on,
                label: DoctorCopy.title,
                onColour: AdColors.proIndigo,
                onChanged: _busy ? null : _set,
              ),
            ],
          ),
          if (_note != null) ...[
            const SizedBox(height: 6),
            Semantics(liveRegion: true, child: Text(_note!, style: ProType.bad)),
          ],
        ],
      ),
    );
  }
}
