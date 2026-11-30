// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'rig_math.dart';

/// How much a stock preset's figures can be trusted.
enum PresetConfidence {
  high('High'),
  medium('Medium'),
  low('Low');

  final String label;
  const PresetConfidence(this.label);
}

/// A common node as it ships: its stock antenna, coax and connectors, ready
/// to start a hardware profile from. Figures are vendor-stated (or our
/// estimates where the vendor publishes none), never measured by us; the
/// research is `docs/design/hardware-profiles/stock-configs.md` ("Suggested
/// profile entries"). Gains are for 915 MHz; [gainDbi868] is set where the
/// source gives a different 868 MHz figure.
class RigPreset {
  /// Stable id, used for widget keys and tests.
  final String id;

  /// Who makes the node (groups the picker).
  final String maker;

  /// Profile name the form is filled with.
  final String name;

  /// One of [supportedRadioModels].
  final String nodeModel;
  final String antennaName;
  final double gainDbi;
  final double? gainDbi868;

  /// A key of [cableTypes].
  final String cableType;
  final double cableLengthM;
  final int connectorCount;
  final PresetConfidence confidence;

  /// One line on where the figures come from.
  final String sourceNote;

  const RigPreset({
    required this.id,
    required this.maker,
    required this.name,
    required this.nodeModel,
    required this.antennaName,
    required this.gainDbi,
    this.gainDbi868,
    required this.cableType,
    required this.cableLengthM,
    required this.connectorCount,
    required this.confidence,
    required this.sourceNote,
  });

  /// Antenna gain for a radio on [frequencyMHz] (null: unknown, 915 figure).
  double gainFor(double? frequencyMHz) =>
      gainDbi868 != null && isEu868(frequencyMHz) ? gainDbi868! : gainDbi;

  /// The preset as a rig, at [frequencyMHz] (connectors at 0.1 dB each).
  RigSpec specFor(double? frequencyMHz) => RigSpec(
        name: name,
        radioModel: nodeModel,
        antennaName: antennaName,
        antennaGainDbi: gainFor(frequencyMHz),
        cableType: cableType,
        cableLengthM: cableLengthM,
        connectorCount: connectorCount,
      );
}

/// True when [frequencyMHz] lies in the 863–870 MHz (EU 868) band.
bool isEu868(double? frequencyMHz) =>
    frequencyMHz != null && frequencyMHz >= 863 && frequencyMHz <= 870;

/// Stock nodes offered by "Start from a common node", grouped by maker.
const List<RigPreset> rigPresets = [
  // ─── Seeed ───
  RigPreset(
    id: 't1000e',
    maker: 'Seeed',
    name: 'T1000-E, built-in antenna',
    nodeModel: 'Seeed T1000-E',
    antennaName: 'Internal PCB antenna',
    gainDbi: 0.4,
    cableType: 'none',
    cableLengthM: 0,
    connectorCount: 0,
    confidence: PresetConfidence.medium,
    sourceNote: 'FCC filing figure; Seeed says at least 1.3 dBi. No coax.',
  ),
  RigPreset(
    id: 'solar-p1',
    maker: 'Seeed',
    name: 'Solar Node P1, stock antenna',
    nodeModel: 'Seeed Solar Node P1',
    antennaName: 'Stock rubber rod (2 dBi)',
    gainDbi: 2.0,
    cableType: 'micro113',
    cableLengthM: 0.06,
    connectorCount: 2,
    confidence: PresetConfidence.medium,
    sourceNote: 'Vendor gain; internal pigtail assumed like the L1\'s 60 mm.',
  ),
  RigPreset(
    id: 'solar-p1-kit-cable',
    maker: 'Seeed',
    name: 'Solar Node P1, antenna on kit cable',
    nodeModel: 'Seeed Solar Node P1',
    antennaName: 'Stock rubber rod (2 dBi)',
    gainDbi: 2.0,
    cableType: 'rg174',
    cableLengthM: 0.36,
    connectorCount: 3,
    confidence: PresetConfidence.low,
    sourceNote: 'Vendor gain; 300 mm kit cable taken as RG-174, internal '
        'pigtail counted with it.',
  ),
  RigPreset(
    id: 'wio-l1',
    maker: 'Seeed',
    name: 'Wio Tracker L1, stock antenna',
    nodeModel: 'Wio Tracker L1',
    antennaName: 'Stock antenna',
    gainDbi: 2.0,
    cableType: 'micro113',
    cableLengthM: 0.06,
    connectorCount: 2,
    confidence: PresetConfidence.low,
    sourceNote: 'Gain not published; we assume 2 dBi. 60 mm lead from the '
        'vendor\'s part list.',
  ),
  RigPreset(
    id: 'wio-l1-pro',
    maker: 'Seeed',
    name: 'Wio Tracker L1 Pro, stock antenna',
    nodeModel: 'Wio Tracker L1 Pro',
    antennaName: 'Stock antenna (3 dBi)',
    gainDbi: 3.0,
    cableType: 'micro113',
    cableLengthM: 0.06,
    connectorCount: 2,
    confidence: PresetConfidence.medium,
    sourceNote: 'Vendor gain; internal cable assumed.',
  ),
  // ─── Heltec ───
  RigPreset(
    id: 'heltec-v3',
    maker: 'Heltec',
    name: 'Heltec V3, boxed spring antenna',
    nodeModel: 'Heltec V3',
    antennaName: 'Spring antenna on U.FL lead',
    gainDbi: 2.0,
    gainDbi868: 1.9,
    cableType: 'micro113',
    cableLengthM: 0.03,
    connectorCount: 1,
    confidence: PresetConfidence.low,
    sourceNote: 'Antenna supplier\'s chamber peak; owners\' VSWR readings '
        'suggest nearer -1 dBi.',
  ),
  RigPreset(
    id: 'heltec-t114',
    maker: 'Heltec',
    name: 'Heltec T114, bare board',
    nodeModel: 'Heltec T114',
    antennaName: 'Spring antenna on U.FL lead',
    gainDbi: 2.0,
    cableType: 'micro113',
    cableLengthM: 0.03,
    connectorCount: 1,
    confidence: PresetConfidence.low,
    sourceNote: 'Inferred: same spring antenna as the Heltec V3.',
  ),
  RigPreset(
    id: 'heltec-t114-shell',
    maker: 'Heltec',
    name: 'Heltec T114, shell kit',
    nodeModel: 'Heltec T114',
    antennaName: 'Shell kit rubber rod',
    gainDbi: 0,
    gainDbi868: -1.5,
    cableType: 'micro113',
    cableLengthM: 0.1,
    connectorCount: 2,
    confidence: PresetConfidence.low,
    sourceNote: 'Vendor-measured rod, identity inferred; pigtail length '
        'assumed.',
  ),
  // ─── Muzi Works ───
  RigPreset(
    id: 'muzi-h1-stubby',
    maker: 'Muzi Works',
    name: 'Muzi Works H1, stubby',
    nodeModel: 'Muzi Works H1',
    antennaName: 'Stubby',
    gainDbi: 0,
    cableType: 'micro113',
    cableLengthM: 0.1,
    connectorCount: 2,
    confidence: PresetConfidence.low,
    sourceNote: 'Gain not published (0 dBi assumed); 10 cm pigtail from the '
        'case design.',
  ),
  RigPreset(
    id: 'muzi-h1-whip',
    maker: 'Muzi Works',
    name: 'Muzi Works H1, 17 cm whip',
    nodeModel: 'Muzi Works H1',
    antennaName: '17 cm whip',
    gainDbi: 2.15,
    cableType: 'micro113',
    cableLengthM: 0.1,
    connectorCount: 2,
    confidence: PresetConfidence.low,
    sourceNote: 'Nominal half-wave gain (none published); 10 cm pigtail from '
        'the case design.',
  ),
  // ─── RAK ───
  RigPreset(
    id: 'rak-rubber',
    maker: 'RAK',
    name: 'RAK4631 starter kit, rubber antenna',
    nodeModel: 'RAK4631',
    antennaName: 'Rubber antenna (2 dBi)',
    gainDbi: 2.0,
    cableType: 'micro113',
    cableLengthM: 0.1,
    connectorCount: 2,
    confidence: PresetConfidence.medium,
    sourceNote: 'Vendor label (datasheet peak 3.4 dBi); pigtail assumed.',
  ),
  RigPreset(
    id: 'rak-pcb',
    maker: 'RAK',
    name: 'RAK4631 starter kit, PCB antenna',
    nodeModel: 'RAK4631',
    antennaName: 'PCB antenna',
    gainDbi: 0,
    cableType: 'micro113',
    cableLengthM: 0.1,
    connectorCount: 1,
    confidence: PresetConfidence.medium,
    sourceNote: 'Vendor peak 0.8 dBi at 42 % efficiency, rounded down; '
        'built-in 100 mm lead.',
  ),
  // ─── LILYGO ───
  RigPreset(
    id: 't-echo',
    maker: 'LILYGO',
    name: 'T-Echo, stock stubby',
    nodeModel: 'T-Echo',
    antennaName: '60 mm stubby',
    gainDbi: -1,
    gainDbi868: 0,
    cableType: 'micro113',
    cableLengthM: 0.05,
    connectorCount: 2,
    confidence: PresetConfidence.low,
    sourceNote: 'Our estimate from measured mismatch; internal lead assumed.',
  ),
  RigPreset(
    id: 't-beam-sma',
    maker: 'LILYGO',
    name: 'T-Beam v1.1 / v1.2, SMA on board',
    nodeModel: 'T-Beam',
    antennaName: 'Stock 180 mm whip',
    gainDbi: -1,
    cableType: 'none',
    cableLengthM: 0,
    connectorCount: 1,
    confidence: PresetConfidence.low,
    sourceNote: 'Our estimate: about 2 dBi nominal minus 3 dB mismatch.',
  ),
  RigPreset(
    id: 't-beam-ufl',
    maker: 'LILYGO',
    name: 'T-Beam v1.2, U.FL board',
    nodeModel: 'T-Beam',
    antennaName: 'Stock 180 mm whip',
    gainDbi: -1,
    cableType: 'micro113',
    cableLengthM: 0.1,
    connectorCount: 2,
    confidence: PresetConfidence.low,
    sourceNote: 'Our estimate: about 2 dBi nominal minus 3 dB mismatch; '
        'U.FL adapter lead assumed 0.1 m.',
  ),
  RigPreset(
    id: 't-beam-supreme',
    maker: 'LILYGO',
    name: 'T-Beam Supreme, stock antenna',
    nodeModel: 'T-Beam Supreme',
    antennaName: 'Stock 88 mm antenna',
    gainDbi: 0,
    cableType: 'none',
    cableLengthM: 0,
    connectorCount: 1,
    confidence: PresetConfidence.medium,
    sourceNote: 'Supplier-measured peak -0.09 dBi (sold as 2 dBi).',
  ),
];

/// [rigPresets] grouped by maker, in list order.
Map<String, List<RigPreset>> get rigPresetsByMaker {
  final out = <String, List<RigPreset>>{};
  for (final p in rigPresets) {
    (out[p.maker] ??= []).add(p);
  }
  return out;
}
