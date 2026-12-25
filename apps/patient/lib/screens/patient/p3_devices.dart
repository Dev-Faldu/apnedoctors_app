// DEV, your devices (plan deep 20, "Pro and patient: machines"): a home BP cuff, glucometer, oximeter, scale or
// thermometer over standard Bluetooth (the Bluetooth SIG's own services) or through Health Connect and Apple Health.
// Readings are saved as measured to M9, never judged. Bluetooth waits for a phone build with it; until then each kind
// says so and readings are typed on M9.

import 'package:flutter/widgets.dart';

import '../atlas.dart';
import '../kit.dart';

const _part = 'Your devices';

ScreenEntry _e(String id, String name, WidgetBuilder b) => ScreenEntry(id, name, b, part: _part);

final List<ScreenEntry> devicePatientScreens = [_e('DEV', 'Your devices', (c) => const DevicesPage())];

/// A kind of home device and the standard Bluetooth service it speaks.
class HomeDevice {
  const HomeDevice(this.name, this.service, this.glyph);
  final String name;
  final String service;
  final RisoGlyph glyph;
}

const homeDevices = [
  HomeDevice('Blood pressure cuff', 'Blood Pressure 0x1810', RisoGlyph.pressure),
  HomeDevice('Glucometer', 'Glucose 0x1808', RisoGlyph.drop),
  HomeDevice('Pulse oximeter', 'Pulse Oximeter 0x1822', RisoGlyph.heart),
  HomeDevice('Weighing scale', 'Weight Scale 0x181D', RisoGlyph.steps),
  HomeDevice('Thermometer', 'Health Thermometer 0x1809', RisoGlyph.sun),
];

class DevicesPage extends StatelessWidget {
  const DevicesPage({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Your devices',
    hero: const Txt.sub(
      'Readings land in your records exactly as the device measured them. Nothing is judged; your doctor reads them.',
      muted: true,
    ),
    sections: [
      for (final d in homeDevices)
        ListRow(
          leading: IconCircle(glyph: d.glyph, kind: PorcelainKind.report),
          title: d.name,
          subtitle: d.service,
          chevron: false,
        ),
      const SizedBox(height: 12),
      const SoonCard(
        title: 'Pairing switches on soon',
        line:
            'It needs a phone build with Bluetooth, and Health Connect or Apple Health. Until then, type a reading as '
            'it shows on the device.',
      ),
    ],
    action: dock('Type a reading', () => to(context, 'M9')),
  );
}
