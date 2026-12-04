// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../providers.dart';
import '../../services/pro_entitlement.dart';
import '../../services/radio_roles.dart';
import '../../services/rig_math.dart';
import '../../services/rig_presets.dart';
import '../theme/app_theme.dart';
import 'pro_paywall_screen.dart';
import '../layout/window_class.dart';
import '../panel/panel.dart';
import '../panel_screens/settings/panel_rows.dart';

/// Settings → Hardware → Rig profiles.
class RigProfilesScreen extends ConsumerWidget {
  const RigProfilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rigs = ref.watch(rigProfilesProvider).valueOrNull ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Hardware profiles')),
      // Pro gate: only creating a rig beyond the free ones is gated (see
      // ProFeature.rigProfiles).
      floatingActionButton: ProGate(
        feature: ProFeature.rigProfiles,
        freeAllowed: rigs.length < freeHardwareProfiles,
        onUnlocked: () => showRigEditor(context, ref),
        builder: (context, unlocked, activate) => FloatingActionButton.extended(
          onPressed: activate,
          icon: Icon(unlocked ? Icons.add : Icons.lock_outline),
          label: Text(
              unlocked ? 'New hardware profile' : 'New hardware profile (Pro)'),
        ),
      ),
      body: WideColumn(
        child: rigs.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No hardware profiles yet. A hardware profile describes a '
                    'node, antenna and cable so sessions can be compared by '
                    'hardware.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.only(bottom: 88),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Silkscreen(
                        '${rigs.length} profile${rigs.length == 1 ? '' : 's'}'),
                  ),
                  for (final rig in rigs)
                    Dismissible(
                      key: ValueKey(rig.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: context.status.danger,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 16),
                        child:
                            Icon(Icons.archive, color: context.status.onDanger),
                      ),
                      confirmDismiss: (_) => _confirmArchive(context, rig),
                      onDismissed: (_) =>
                          ref.read(databaseProvider).archiveRigProfile(rig.id),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border(
                              bottom: BorderSide(
                                  color: PanelColors.of(context).hairline)),
                        ),
                        child: ListTile(
                          minVerticalPadding: 12,
                          title: Text(rig.name, style: panelRowTitle(context)),
                          subtitle: Text(
                              [
                                if (rig.radioModel.isNotEmpty) rig.radioModel,
                                '${rig.antennaGainDbi.toStringAsFixed(1)} dBi antenna',
                              ].join(' · '),
                              style: PanelText.body(context)),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              PanelReadout(formatGainDb(netGainDb(rig)),
                                  size: 17),
                              Text('NET GAIN',
                                  style: PanelText.silkscreen(context).copyWith(
                                      fontSize: 9.5, letterSpacing: 1.6)),
                            ],
                          ),
                          onTap: () => showRigEditor(context, ref, rig: rig),
                        ),
                      ),
                    ),
                  if (!(ref.watch(isProProvider).valueOrNull ??
                      ref.read(proEntitlementProvider).isPro))
                    const Padding(
                      key: ValueKey('rig-free-note'),
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: PanelNote(
                        title: 'Free',
                        text: 'Up to $freeHardwareProfiles hardware profiles '
                            'at a time. Archiving one (swipe left) makes room, '
                            "but an archived profile can't be brought back "
                            'yet. Pro allows more.',
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Future<bool> _confirmArchive(BuildContext context, RigProfile rig) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Archive "${rig.name}"?'),
        content: const Text(
            'It disappears from this list and the pickers, and can\'t be '
            'brought back yet. Sessions that used it keep their recorded '
            'hardware details.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Archive')),
        ],
      ),
    );
    return ok ?? false;
  }
}

/// Opens the add/edit form. Returns the saved rig's id, or null if cancelled.
Future<int?> showRigEditor(
  BuildContext context,
  WidgetRef ref, {
  RigProfile? rig,
  String role = rigRoleEither,
}) {
  return Navigator.push<int>(
    context,
    MaterialPageRoute(builder: (_) => RigEditScreen(rig: rig, role: role)),
  );
}

class RigEditScreen extends ConsumerStatefulWidget {
  final RigProfile? rig;
  final String role;

  const RigEditScreen({super.key, this.rig, this.role = rigRoleEither});

  @override
  ConsumerState<RigEditScreen> createState() => _RigEditScreenState();
}

class _RigEditScreenState extends ConsumerState<RigEditScreen> {
  late final TextEditingController _name;
  late final TextEditingController _antenna;
  late final TextEditingController _gain;
  late final TextEditingController _length;
  late final TextEditingController _connLoss;
  late final TextEditingController _notes;
  late String _radio;
  late String _role;
  late String _cable;
  late int _connectors;

  @override
  void initState() {
    super.initState();
    final r = widget.rig;
    _name = TextEditingController(text: r?.name ?? '');
    _radio = r?.radioModel ?? '';
    _antenna = TextEditingController(text: r?.antennaName ?? '');
    _gain = TextEditingController(text: _num(r?.antennaGainDbi ?? 0));
    _length = TextEditingController(text: _num(r?.cableLengthM ?? 0));
    _connLoss = TextEditingController(text: _num(r?.connectorLossDb ?? 0.1));
    _notes = TextEditingController(text: r?.notes ?? '');
    _role = r?.role ?? widget.role;
    _cable = r?.cableType ?? 'none';
    _connectors = r?.connectorCount ?? 0;
    // New rig: fill in the model the radio reports.
    if (r == null && _radio.isEmpty) {
      _radio = _detectedModel();
      _autoFilled = _radio.isNotEmpty;
    }
  }

  /// Field controller of the radio model Autocomplete.
  TextEditingController? _radioField;

  /// The model field holds the detected model (so a role change updates it).
  bool _autoFilled = false;

  /// Model reported by the radio this rig is for: the base (when the role
  /// is Base and we know which radio that is), else the connected radio.
  /// Empty if unknown.
  String _detectedModel() {
    final radio = ref.read(meshRadioProvider);
    final num = _role == rigRoleBase
        ? ref.read(radioRolesProvider).nodeOf(RadioRole.base)
        : radio.myNodeId;
    if (num == null) return '';
    return radioModelName(radio.nodes[num]?.hwModel ?? '');
  }

  /// Stock preset the form was last filled from.
  RigPreset? _preset;

  /// Name a stock setup put in the Name field (replaced by the next one).
  String? _presetName;

  /// The connected radio's frequency, MHz, when it reports a region (picks
  /// a preset's 868 MHz gain); null when unknown.
  double? _radioFrequencyMHz() {
    final radio = ref.read(meshRadioProvider);
    if (radio.regionName.isEmpty) return null;
    return radio.radioSettings?.frequencyMHz ?? radio.regionFrequencyMHz;
  }

  /// The stock setups of hardware [model] (empty when none).
  static List<RigPreset> _presetsOf(String model) => [
        for (final p in rigPresets)
          if (p.nodeModel == model) p
      ];

  /// A hardware model was picked from the suggestions: fill in its stock
  /// antenna and cable. One stock setup on a new profile fills at once;
  /// otherwise (several setups, or a profile being edited) the choice is
  /// asked, and dismissing it keeps the values as they are.
  Future<void> _offerPresetsFor(String model) async {
    final presets = _presetsOf(model);
    if (presets.isEmpty) return;
    if (presets.length == 1 && widget.rig == null) {
      _applyPreset(presets.single, _radioFrequencyMHz());
      return;
    }
    await _pickPreset(model: model);
  }

  Future<void> _pickPreset({String? model}) async {
    final freq = _radioFrequencyMHz();
    final groups =
        model == null ? rigPresetsByMaker : {model: _presetsOf(model)};
    final picked = await showModalBottomSheet<RigPreset>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.75,
        child: ListView(
          key: const ValueKey('rig-preset-list'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                  model == null
                      ? 'Start from a common node'
                      : 'Fill in the stock antenna and cable',
                  style: Theme.of(ctx).textTheme.titleMedium),
            ),
            for (final entry in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(entry.key,
                    style: Theme.of(ctx)
                        .textTheme
                        .labelLarge
                        ?.copyWith(color: Theme.of(ctx).colorScheme.primary)),
              ),
              for (final p in entry.value)
                ListTile(
                  key: ValueKey('rig-preset-${p.id}'),
                  title: Text(p.name),
                  subtitle: Text('${p.antennaName} · '
                      '${p.confidence.label.toLowerCase()} confidence'),
                  trailing: Text(formatGainDb(p.specFor(freq).netGainDb)),
                  onTap: () => Navigator.pop(ctx, p),
                ),
            ],
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    _applyPreset(picked, freq);
  }

  void _applyPreset(RigPreset p, double? freq) {
    final spec = p.specFor(freq);
    setState(() {
      _preset = p;
      // The name follows the stock setup until the user types their own.
      if (_name.text.trim().isEmpty || _name.text == _presetName) {
        _name.text = spec.name;
        _presetName = spec.name;
      }
      _setRadio(spec.radioModel, auto: false);
      _antenna.text = spec.antennaName;
      _gain.text = _num(spec.antennaGainDbi);
      _cable = spec.cableType;
      _length.text = _num(spec.cableLengthM);
      _connectors = spec.connectorCount;
      _connLoss.text = _num(spec.connectorLossDb);
      if (_notes.text.trim().isEmpty) {
        _notes.text = 'From the ${p.name} preset: ${p.sourceNote}';
      }
    });
  }

  /// What the filled preset rests on, shown under the fields.
  Widget _presetInfo(BuildContext context, RigPreset p) {
    final freq = _radioFrequencyMHz();
    final g868 = p.gainDbi868;
    final String? bandLine;
    if (g868 == null) {
      bandLine = null;
    } else if (isEu868(freq)) {
      bandLine = 'Your node is on 868 MHz, so the antenna\'s 868 MHz figure '
          '(${_num(g868)} dBi) is used; ${_num(p.gainDbi)} dBi at 915 MHz.';
    } else {
      bandLine = 'At 868 MHz this antenna is ${_num(g868)} dBi.';
    }
    final c = PanelColors.of(context);
    final small = PanelText.body(context);
    return Container(
      key: const ValueKey('rig-preset-info'),
      decoration: BoxDecoration(
        color: c.accentInk.withValues(alpha: 0.06),
        border: Border(
          left: BorderSide(color: c.accentInk, width: 3),
          top: BorderSide(color: c.accentInk),
          right: BorderSide(color: c.accentInk),
          bottom: BorderSide(color: c.accentInk),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 8, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Filled from: ${p.name}',
                style: panelRowTitle(context, color: c.accentInk)),
            const SizedBox(height: 4),
            Text('Confidence: ${p.confidence.label}. ${p.sourceNote}',
                style: small),
            if (bandLine != null) ...[
              const SizedBox(height: 4),
              Text(bandLine, style: small),
            ],
            const SizedBox(height: 4),
            Text(
                'Maker\'s figures or our estimates, not measured. Change '
                'them if you know better.',
                style: small),
          ],
        ),
      ),
    );
  }

  void _setRadio(String model, {required bool auto}) {
    _radio = model;
    _autoFilled = auto;
    _radioField?.text = model;
  }

  @override
  void dispose() {
    for (final c in [_name, _antenna, _gain, _length, _connLoss, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  static double _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;

  RigSpec get _spec => RigSpec(
        name: _name.text.trim(),
        antennaGainDbi: _parse(_gain),
        cableType: _cable,
        cableLengthM: _parse(_length),
        connectorCount: _connectors,
        connectorLossDb: _parse(_connLoss),
      );

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Give the profile a name')));
      return;
    }
    final db = ref.read(databaseProvider);
    final now = DateTime.now();
    int id;
    if (widget.rig == null) {
      id = await db.insertRigProfile(RigProfilesCompanion.insert(
        name: name,
        role: Value(_role),
        radioModel: Value(_radio.trim()),
        antennaName: Value(_antenna.text.trim()),
        antennaGainDbi: Value(_parse(_gain)),
        cableType: Value(_cable),
        cableLengthM: Value(_parse(_length)),
        connectorCount: Value(_connectors),
        connectorLossDb: Value(_parse(_connLoss)),
        notes: Value(_notes.text.trim()),
        createdAt: now,
        updatedAt: now,
      ));
    } else {
      id = widget.rig!.id;
      await db.updateRigProfile(
        id,
        RigProfilesCompanion(
          name: Value(name),
          role: Value(_role),
          radioModel: Value(_radio.trim()),
          antennaName: Value(_antenna.text.trim()),
          antennaGainDbi: Value(_parse(_gain)),
          cableType: Value(_cable),
          cableLengthM: Value(_parse(_length)),
          connectorCount: Value(_connectors),
          connectorLossDb: Value(_parse(_connLoss)),
          notes: Value(_notes.text.trim()),
        ),
      );
    }
    if (mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final spec = _spec;
    final net = spec.netGainDb;
    const decimal =
        TextInputType.numberWithOptions(decimal: true, signed: true);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.rig == null
            ? 'New hardware profile'
            : 'Edit hardware profile'),
        actions: [TextButton(onPressed: _save, child: const Text('Save'))],
      ),
      body: PanelControlsTheme(
        child: WideColumn(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              LcdReadout(
                big: formatGainDb(net),
                lines: const [
                  LcdLine('Net gain', 'antenna − cable − connectors'),
                ],
                semanticLabel: 'Net gain ${formatGainDb(net)}',
              ),
              if (widget.rig == null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const ValueKey('rig-preset-picker'),
                  onPressed: _pickPreset,
                  icon: const Icon(Icons.list_alt),
                  label: const Text('Start from a common node'),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              const Silkscreen('Used as'),
              const SizedBox(height: 8),
              PanelSelector<String>(
                values: const [rigRoleMobile, rigRoleBase, rigRoleEither],
                selected: _role,
                label: (v) => switch (v) {
                  rigRoleMobile => 'Mobile',
                  rigRoleBase => 'Base',
                  _ => 'Either',
                },
                onChanged: (v) => setState(() {
                  _role = v;
                  if (_autoFilled) _setRadio(_detectedModel(), auto: true);
                }),
              ),
              const SizedBox(height: 12),
              Autocomplete<String>(
                initialValue: TextEditingValue(text: _radio),
                // A field already holding a full model name (the detected
                // node, or an earlier pick) lists every model, so the others
                // can still be found without clearing it first.
                optionsBuilder: (v) {
                  final q = v.text.trim().toLowerCase();
                  if (supportedRadioModels.any((m) => m.toLowerCase() == q)) {
                    return supportedRadioModels;
                  }
                  return supportedRadioModels
                      .where((m) => m.toLowerCase().contains(q));
                },
                onSelected: (v) {
                  _radio = v;
                  _autoFilled = false;
                  _offerPresetsFor(v);
                },
                fieldViewBuilder: (context, controller, focus, onSubmit) {
                  _radioField = controller;
                  final detected = _detectedModel();
                  // Free text: any typed value is kept, suggestions are optional.
                  return TextField(
                    controller: controller,
                    focusNode: focus,
                    onChanged: (v) {
                      _radio = v;
                      _autoFilled = false;
                    },
                    decoration: InputDecoration(
                      labelText: 'Hardware model',
                      helperText: detected.isEmpty
                          ? null
                          : 'Reported by the '
                              '${_role == rigRoleBase ? 'base' : 'connected'} '
                              'node: $detected',
                      suffixIcon: detected.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.sensors),
                              tooltip: 'Use $detected',
                              onPressed: () => setState(
                                  () => _setRadio(detected, auto: true)),
                            ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _antenna,
                      decoration: const InputDecoration(labelText: 'Antenna'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _gain,
                      keyboardType: decimal,
                      decoration:
                          const InputDecoration(labelText: 'Gain (dBi)'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<String>(
                      // Keyed by value so a filled preset replaces the choice.
                      key: ValueKey('rig-cable-$_cable'),
                      initialValue: _cable,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Cable'),
                      items: [
                        for (final c in cableTypes)
                          DropdownMenuItem(
                            value: c.key,
                            child: Text(
                              c.lossDbPerM == 0
                                  ? c.label
                                  : '${c.label} (${c.lossDbPerM} dB/m)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _cable = v ?? 'none'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _length,
                      keyboardType: decimal,
                      decoration:
                          const InputDecoration(labelText: 'Length (m)'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Flexible(
                          child: Text('Connectors',
                              overflow: TextOverflow.ellipsis),
                        ),
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: _connectors > 0
                              ? () => setState(() => _connectors--)
                              : null,
                        ),
                        Text('$_connectors'),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => setState(() => _connectors++),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 100,
                    child: TextField(
                      controller: _connLoss,
                      keyboardType: decimal,
                      decoration: const InputDecoration(labelText: 'dB each'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
              if (_preset != null) ...[
                const SizedBox(height: 12),
                _presetInfo(context, _preset!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
