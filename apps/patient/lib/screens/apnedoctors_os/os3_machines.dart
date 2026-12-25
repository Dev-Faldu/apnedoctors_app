// ApneDoctors OS's machines (plan deep 20, "Partners and ApneDoctors OS: machines"): IM1 the imaging node and BR1 the
// bridge. IM1: studies arrive from the scanners through the bridge's DICOM receiver, matched to their order by the
// accession number the order carried; one that matches nothing is held for a person, never guessed; images stay in the
// hospital's archive (PACS). BR1: every bridge box, its machines, when each was last heard, and its version. Drawn on
// the sample hospital; the bridge itself is built and tested against simulators (`bridge/`).

import 'package:flutter/widgets.dart';

import '../../features/apnedoctors_os/apnedoctors_os.dart' show OsRole;
import '../atlas.dart';
import '../kit.dart';
import 'os_kit.dart';

const _part = 'Machines in the hospital';

final List<ScreenEntry> osMachineScreens = [
  osEntry(_part, 'IM1', 'Imaging node', (c) => const OsImagingNodePage()),
  osEntry(_part, 'BR1', 'The bridge', (c) => const OsBridgePage()),
];

class _Study {
  _Study(this.what, this.accession, this.arrived, this.patient);
  final String what;
  final String accession;
  final String arrived;

  /// Null when the accession matched no order: held for a person.
  String? patient;
}

class OsImagingNodePage extends StatefulWidget {
  const OsImagingNodePage({super.key});

  @override
  State<OsImagingNodePage> createState() => _OsImagingNodePageState();
}

class _OsImagingNodePageState extends State<OsImagingNodePage> {
  final _studies = [
    _Study('CT head, plain', 'SAH-24-1188', '10:12 am', 'Imran Khan'),
    _Study('Chest X-ray, PA', 'SAH-24-1191', '10:20 am', 'Sunita Rao'),
    _Study('Ultrasound abdomen', 'SAH-24-11?3', '10:26 am', null),
  ];

  @override
  Widget build(BuildContext context) {
    final held = _studies.where((s) => s.patient == null).toList();
    return DetailScaffold(
      title: 'Imaging node',
      hero: const Txt.sub(
        'Studies from the scanners, matched to their order by the accession number. Images stay in your archive.',
        muted: true,
      ),
      sections: [
        if (held.isNotEmpty)
          Section(
            'Held for a person',
            child: Stacked([
              for (final s in held)
                PorcelainCard(
                  child: Stacked([
                    StatePill('Matches no order', tone: Tone.warning),
                    Txt.row(s.what),
                    Txt.sub('Accession as sent: ${s.accession} · ${s.arrived}', muted: true),
                    const Txt.sub(
                      'We never guess whose it is. Match it to an order on the radiology desk.',
                      muted: true,
                    ),
                    CapsuleButton(
                      label: 'Match it to Meera Joshi’s order',
                      tone: CapsuleTone.white,
                      expand: true,
                      onPressed: () => setState(() => s.patient = 'Meera Joshi (matched by you)'),
                    ),
                  ], gap: 6),
                ),
            ]),
          ),
        Section(
          'In today',
          child: Stacked([
            for (final s in _studies.where((s) => s.patient != null))
              ListRow(
                leading: const OsCircle(RisoGlyph.camera),
                title: s.what,
                subtitle: '${s.patient} · ${s.arrived}',
                onTap: () => to(context, 'OS10'),
              ),
          ], gap: 8),
        ),
      ],
      action: dock('Open the radiology desk', () => to(context, 'OS10')),
    );
  }
}

class OsBridgePage extends StatelessWidget {
  const OsBridgePage({super.key});

  static const _boxes = [
    ('Lab, ground floor', 'v1.0 · heard 1 min ago', ['Haematology analyser (ASTM)', 'Biochemistry analyser (HL7)']),
    ('Radiology', 'v1.0 · heard 2 min ago', ['CT scanner (DICOM)', 'X-ray (DICOM)']),
    ('ICU', 'v1.0 · not heard for 3 hours', ['Bedside monitors (HL7)']),
  ];

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'The bridge',
    hero: const Txt.sub(
      'The boxes beside your machines. Each signs what it sends; unpairing one stops it at once.',
      muted: true,
    ),
    sections: [
      for (final (where, health, machines) in _boxes)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PorcelainCard(
            child: Stacked([
              StatePill(
                health.contains('not heard') ? 'Not heard' : 'Healthy',
                tone: health.contains('not heard') ? Tone.warning : Tone.done,
              ),
              Txt.row(where),
              Txt.sub(health, muted: true),
              for (final m in machines) Txt.sub('· $m'),
            ], gap: 4),
          ),
        ),
      const Txt.sub(
        'Only with each machine’s own interface and the maker’s permission, never around a lock.',
        muted: true,
      ),
    ],
    action: dock('Connect a box', () => to(context, 'MC3')),
  );
}

/// Who opens these: the admin, lab and radiology (each sees only theirs in the real app).
const osMachineRoles = [OsRole.admin, OsRole.lab, OsRole.radiology];
