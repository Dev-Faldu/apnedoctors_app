// Every screen of the five apps, by its plan ID (docs/product/plan/every-screen.md and plan/deep), in one list you can
// open: the test build starts here (--dart-define=ATLAS=true) so the founder can see every screen. Each screen fills
// with sample people until its backend is wired.
import 'apnedoctors_os/os1_hospital.dart';
import 'apnedoctors_os/os2_work.dart';
import 'apnedoctors_os/os3_machines.dart';
import 'apnedoctors_os/os4_abroad.dart';
import 'partners/partners11_shared.dart';
import 'patient/p3_devices.dart';
import 'patient/p4_discover.dart';
import 'patient/p4_gang.dart';
import 'patient/p4_plans_system.dart';
import 'patient/p4_profile.dart';
import 'patient/p5_abroad.dart';
import 'patient/p5_abroad_live.dart';
import 'patient/p4_sos.dart';
import 'pro/pro12_network_more.dart';
import 'trust/trust1_console.dart';
import 'trust/trust2_abroad.dart';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../app/frame_meter.dart' show frameMeterOn;

import 'kit.dart';
import 'patient/p1_getting_in.dart';
import 'patient/p1_home_ask.dart';
import 'patient/p2_find_book.dart';
import 'patient/p2_referral.dart';
import 'partners/partners2_pharmacy.dart';
import 'partners/partners3_stock.dart';
import 'partners/partners4_lab.dart';
import 'partners/partners5_lab_results.dart';
import 'partners/partners6_imaging.dart';
import 'partners/partners7_homecare.dart';
import 'partners/partners8_ambulance.dart';
import 'partners/partners9_bloodbank.dart';
import 'partners/partners10_equipment.dart';
import 'pro/pro10_lab_inbox.dart';
import 'pro/pro11_blood.dart';
import 'pro/pro13_messages.dart';
import 'patient/p2_medicines_order.dart';
import 'patient/p2_visit_care.dart';
import 'patient/p3_medicines.dart';
import 'patient/p3_records.dart';
import 'patient/p3_lab_live.dart';
import 'patient/p3_ambulance_live.dart';
import 'patient/p3_equipment_live.dart';
import 'patient/p3_quit_live.dart';
import 'patient/p3_stay_live.dart';
import 'patient/p3_opd_live.dart';
import 'patient/p3_homecare_live.dart';
import 'patient/p3_scan_live.dart';
import 'patient/p3_fam.dart';
import 'patient/p3_her.dart';
import 'patient/p4_insurance.dart';
import 'patient/p4_mind.dart';
import 'pro/pro1_getting_in.dart';
import 'pro/pro2_the_day.dart';
import 'pro/pro3_specialty.dart';
import 'pro/pro3_specialty2.dart';
import 'pro/pro4_network.dart';
import 'pro/pro5_pad.dart';
import 'pro/pro6_account.dart';
import 'pro/pro7_assistant.dart';
import 'pro/pro8_studio.dart';
import 'pro/pro9_machines.dart';
import 'partners/partners1_core.dart';

/// The test build opens on the atlas.
const atlasOn = bool.fromEnvironment('ATLAS');

/// One screen of the plan.
class ScreenEntry {
  const ScreenEntry(this.id, this.name, this.build, {required this.part, this.app = 'Patient app'});

  /// The plan's ID: "G7", "TODAY", "P12", "OS4".
  final String id;
  final String name;
  final WidgetBuilder build;
  final String app;

  /// The part of the plan it belongs to ("Getting in").
  final String part;
}

/// Every screen built so far, in the plan's order.
final List<ScreenEntry> allScreens = [
  ...gettingInScreens,
  ...homeAskScreens,
  ...findBookScreens,
  ...visitCareScreens,
  ...medicinesScreens,
  ...labPatientScreens,
  ...scanPatientScreens,
  ...homeCarePatientScreens,
  ...equipmentPatientScreens,
  ...quitScreens,
  ...ambulancePatientScreens,
  ...recordsScreens,
  ...famScreens,
  ...stayScreens,
  ...opdScreens,
  ...herScreens,
  ...insuranceScreens,
  ...mindScreens,
  ...proGettingInScreens,
  ...proDayScreens,
  ...proSpecialtyScreens,
  ...proSpecialtyScreens2,
  ...proPadScreens,
  ...proAccountScreens,
  ...proAssistantScreens,
  ...proStudioScreens,
  ...proMachineScreens,
  ...proNetworkScreens,
  ...referralScreens,
  ...partnerCoreScreens,
  ...orderScreens,
  ...pharmacyOrderScreens,
  ...pharmacyStockScreens,
  ...labWorkScreens,
  ...labResultScreens,
  ...imagingScreens,
  ...homeCareScreens,
  ...ambulanceScreens,
  ...bloodbankScreens,
  ...equipmentScreens,
  ...proLabInboxScreens,
  ...proBloodScreens,
  ...proMessagesScreens,
  ...osHospitalScreens,
  ...osWorkScreens,
  ...osMachineScreens,
  ...osAbroadScreens,
  ...trustScreens,
  ...trustAbroadScreens,
  ...partnerSharedScreens,
  ...proNetworkMoreScreens,
  ...devicePatientScreens,
  ...sosScreens,
  ...gangScreens,
  ...discoverScreens,
  ...profileScreens,
  ...plansSystemScreens,
  ...abroadLiveScreens,
  ...abroadScreens,
];

ScreenEntry? screenById(String id) {
  for (final s in allScreens) {
    if (s.id == id) return s;
  }
  return null;
}

/// The atlas's day / night.
final atlasNight = ValueNotifier(false);

/// How the real app looks (PF5): day, night or auto (follows the phone). Null in the atlas, which has its own switch.
final appLook = ValueNotifier<PorcelainMode?>(null);

/// Motion stopped in the real app even when the phone's own setting leaves it on (PF5).
final appReduceMotion = ValueNotifier(false);

/// The routes: the atlas and each screen.
List<RouteBase> atlasRoutes() => [
  GoRoute(path: '/atlas', builder: (context, state) => const AtlasHome()),
  GoRoute(
    path: '/s/:id',
    pageBuilder: (context, state) {
      final id = state.pathParameters['id']!;
      final entry = screenById(id);
      return CustomTransitionPage(
        key: state.pageKey,
        name: '/s/$id',
        transitionDuration: PorcelainTimes.glide,
        reverseTransitionDuration: PorcelainTimes.quick,
        // the new page covers the last one in its first half, so the two never read through each other, while its
        // parts rise in (Entrance); reduced motion, at once (Porcelain's motion, rule 7)
        transitionsBuilder: (context, a, _, child) => !porcelainMotion(context) || appReduceMotion.value
            ? child
            : FadeTransition(
                opacity: CurvedAnimation(
                  parent: a,
                  curve: const Interval(0, .5, curve: Curves.easeOut),
                  reverseCurve: Curves.easeIn,
                ),
                child: child,
              ),
        child: ListenableBuilder(
          listenable: Listenable.merge([atlasNight, appLook, appReduceMotion]),
          builder: (context, _) {
            final page = PorcelainScope(
              mode: appLook.value ?? (atlasNight.value ? PorcelainMode.night : PorcelainMode.day),
              child: entry == null ? _Missing(id) : Builder(builder: entry.build),
            );
            if (!appReduceMotion.value) return page;
            final mq = MediaQuery.of(context);
            return MediaQuery(data: mq.copyWith(disableAnimations: true), child: page);
          },
        ),
      );
    },
  ),
];

class _Missing extends StatelessWidget {
  const _Missing(this.id);
  final String id;

  @override
  Widget build(BuildContext context) => FullMoment(
    hero: const ACircle(),
    title: '$id comes next',
    line: 'This screen is in the plan and is being built.',
    onClose: () => back(context),
  );
}

/// The list of every screen: by app, then by part. Tap one to open it; Day / Night at the top.
class AtlasHome extends StatelessWidget {
  const AtlasHome({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: atlasNight,
    builder: (context, night, _) => PorcelainScope(
      mode: night ? PorcelainMode.night : PorcelainMode.day,
      child: _AtlasPage(night: night),
    ),
  );
}

class _AtlasPage extends StatelessWidget {
  const _AtlasPage({required this.night});
  final bool night;

  @override
  Widget build(BuildContext context) {
    final parts = <String, List<ScreenEntry>>{};
    for (final s in allScreens) {
      parts.putIfAbsent('${s.app} · ${s.part}', () => []).add(s);
    }
    return DetailScaffold(
      title: 'Every screen',
      hero: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Txt.row('${allScreens.length} of 412 screens built'),
          const Txt.sub('Each fills with sample people until its backend is wired. Tap one to open it.', muted: true),
          const SizedBox(height: 6),
          CapsuleButton(
            label: 'Open the app as people will',
            onPressed: () => context.go('/'),
            tone: CapsuleTone.white,
          ),
          CapsuleButton(
            label: night ? 'Day' : 'Night',
            onPressed: () => atlasNight.value = !night,
            tone: CapsuleTone.white,
          ),
          // how smoothly it runs on this phone: refresh rate, frames on time, the slowest (from the phone's own timings)
          ValueListenableBuilder(
            valueListenable: frameMeterOn,
            builder: (context, on, _) => CapsuleButton(
              label: on ? 'Hide the frame meter' : 'Show the frame meter',
              onPressed: () => frameMeterOn.value = !on,
              tone: CapsuleTone.white,
            ),
          ),
        ],
      ),
      sections: [
        for (final MapEntry(key: name, value: list) in parts.entries)
          Section(
            name,
            child: ListCard(
              indent: 16,
              children: [
                for (final s in list) ListRow(title: s.name, subtitle: s.id, onTap: () => context.push('/s/${s.id}')),
              ],
            ),
          ),
      ],
    );
  }
}
