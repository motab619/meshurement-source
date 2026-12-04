// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/database/app_database.dart';
import '../../data/radio/mesh_radio.dart';
import '../../providers.dart';
import '../../services/base_node.dart';
import '../../services/gps_service.dart';
import '../../services/pro_entitlement.dart';
import '../../services/radio_roles.dart';
import '../../services/rig_math.dart';
import '../../services/session_manager.dart';
import '../screens/guided/guided_test_flow.dart';
import '../screens/pro_paywall_screen.dart';
import '../../utils/constants.dart';
import '../../utils/user_errors.dart';
import 'airtime_explainer.dart';
import 'beacon_status.dart';
import 'session_radios.dart';
import '../screens/radio_setup_screen.dart';
import '../screens/rig_profiles_screen.dart';
import 'create_map_dialog.dart';
import 'get_started_card.dart' show onLastGetStartedStep;
import '../../utils/app_info.dart';
import '../screens/base_logger_screen.dart';
import 'network/network_providers.dart';
import 'network/network_start_form.dart';
import 'connection_banner.dart' show showConnectDialog;
import '../live/details/end_session.dart' show endedSessionIdProvider;
import '../live/details/ended_session_report.dart';
import '../live/details/live_details_content.dart';
import '../../services/live/live_mode.dart' show chosenStartModeProvider;
import '../panel/panel.dart';
import '../panel_screens/start/node_lcd.dart';
import '../panel_screens/start/start_kit.dart';

/// Sessions of a map, newest first (for the "earlier sessions used another
/// base" note).
final _mapSessionsProvider =
    StreamProvider.autoDispose.family<List<Session>, int>((ref, mapId) {
  return ref.watch(databaseProvider).watchSessionsForMap(mapId);
});

class SessionPanel extends ConsumerStatefulWidget {
  const SessionPanel({super.key, this.onClose});

  /// Set when the panel is docked beside the map (iPad, Duo unfolded:
  /// [WindowClass.sidePanel]) rather than in a bottom sheet: no drag
  /// handle, it fills its column, and the header gets a close button.
  final VoidCallback? onClose;

  bool get docked => onClose != null;

  @override
  ConsumerState<SessionPanel> createState() => _SessionPanelState();
}

class _SessionPanelState extends ConsumerState<SessionPanel> {
  final _nameController = TextEditingController();
  int? _mapId;

  /// Base radio picked by hand when Radio Setup has none (mesh node number).
  int? _pickedBaseNum;
  bool _ping = true;
  int? _mobileRigId;
  int? _baseRigId;
  bool _rigsLoaded = false;
  bool _busy = false;

  /// Why the last Start Session tap failed (shown under the button).
  String? _startError;

  /// The start form's mode: Link test (our base node on MeshTest) or
  /// Survey (listen to the mesh, `NetworkStartForm`). Kept apart (D5);
  /// the shared [chosenStartModeProvider] (remembered in
  /// [startModePrefKey]), so the Live screen and the panel agree.
  bool get _networkMode =>
      ref.watch(chosenStartModeProvider) == StartMode.survey;

  /// What the node can do right now, for the Ready block and the mode the
  /// panel opens on.
  StartSuggestion _suggestion() {
    final radio = ref.read(meshRadioProvider);
    final connected = ref.read(meshLinkStateProvider).valueOrNull ==
        RadioConnectionState.ready;
    final roles = ref.read(radioRolesProvider);
    final myNum = radio.myNodeId;
    final baseNum = _chosenBaseNum;
    return suggestStart(
      connected: connected,
      onPublicChannel: connected && radio.onPublicChannel,
      baseKnown: baseNum != null,
      onBase: connected &&
          myNum != null &&
          (baseNum == myNum || roles.roleOfNode(myNum) == RadioRole.base),
    );
  }

  /// The hardware profile pickers are open (folded until asked for).
  bool _showRigs = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  int get _pingIntervalSec =>
      ref.read(sessionManagerProvider).requestedPingIntervalSec();

  /// The preset (and channel) are set on the radios in Radio Setup. The
  /// panel rebuilds on return to show the radio's new preset.
  Future<void> _openRadioSetup() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RadioSetupScreen()),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(activeSessionProvider).valueOrNull;
    final c = PanelColors.of(context);

    // Recording: the one live details view (live view 1.1), the same
    // content the Live screen's details sheet shows.
    if (session != null) {
      if (widget.docked) return LiveDetailsContent(onClose: widget.onClose);
      return DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) =>
            LiveDetailsContent(scrollController: scrollController),
      );
    }

    Widget content(ScrollController? scrollController) {
      // Not a lazy ListView: the whole start flow is two panels, and the
      // procedure under the mode panel must exist even below the fold.
      return SingleChildScrollView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.docked)
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.hairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            Row(
              children: [
                const Expanded(
                  child: Silkscreen('Start a test',
                      key: ValueKey('session-panel-title')),
                ),
                if (widget.docked)
                  IconButton(
                    key: const ValueKey('session-panel-close'),
                    tooltip: 'Close',
                    icon: Icon(Icons.close, color: c.silkscreen),
                    onPressed: widget.onClose,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ..._startForm(context),
          ],
        ),
      );
    }

    if (widget.docked) return content(null);
    return DraggableScrollableSheet(
      initialChildSize: 0.5,
      minChildSize: 0.3,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) => content(scrollController),
    );
  }

  // ─── Status lines ────────────────────────────────────

  Widget _statusLine(String text,
      {bool problem = false, Key? key, Color? color}) {
    final c = PanelColors.of(context);
    return PanelLine(text,
        key: key, color: color ?? (problem ? c.fix : c.muted));
  }

  GpsState get _gps =>
      ref.watch(gpsStatusProvider).valueOrNull ??
      ref.read(gpsServiceProvider).state;

  /// The base radio the next session will use: the Radio Setup base, else
  /// the one picked by hand.
  int? get _chosenBaseNum =>
      ref.read(radioRolesProvider).nodeOf(RadioRole.base) ?? _pickedBaseNum;

  /// The base picker for when Node Setup recorded no base: known nodes,
  /// grouped (your base, heard directly, others). Empty when none is known.
  Widget? _basePicker(MeshRadio radio) {
    final roles = ref.watch(radioRolesProvider);
    final nodes = ref.watch(nodesProvider).valueOrNull ?? const [];
    final mobileNum = roles.nodeOf(RadioRole.mobile);
    final options = buildBaseNodeOptions(
      radioNodes: radio.nodes.values,
      dbNodes: nodes,
      myNum: radio.myNodeId,
      baseNum: null,
      excludeNums: {if (mobileNum != null) mobileNum},
    );
    if (!options.any((o) => o.nodeNum == _pickedBaseNum)) _pickedBaseNum = null;
    if (options.isEmpty) return null;
    final c = PanelColors.of(context);
    return DropdownButtonFormField<int>(
      key: ValueKey('base-pick-${options.length}'),
      initialValue: _pickedBaseNum,
      isExpanded: true,
      itemHeight: null,
      decoration: const InputDecoration(
        labelText: 'Or pick the base node (the one that stays put)',
      ),
      // The closed field shows the name only: the menu entries' second
      // line (id, last heard) spilled below the field's border.
      selectedItemBuilder: (context) => [
        for (final (i, o) in options.indexed) ...[
          if (i == 0 || options[i - 1].group != o.group)
            const SizedBox.shrink(),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(o.label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ],
      items: [
        for (final (i, o) in options.indexed) ...[
          if (i == 0 || options[i - 1].group != o.group)
            DropdownMenuItem<int>(
              enabled: false,
              child: Text(
                switch (o.group) {
                  BaseNodeGroup.yourBase => 'YOUR BASE',
                  BaseNodeGroup.direct => 'HEARD DIRECTLY',
                  BaseNodeGroup.other => 'OTHER NODES ON THE MESH',
                },
                style: PanelText.silkscreen(context, color: c.muted),
              ),
            ),
          // Two lines, not one wrapped one: on a phone every entry
          // ("Name  (SHRT · !id · direct · 22d ago)") broke mid-detail
          // and the menu read as a wall of text (first run on the A16).
          DropdownMenuItem(
            value: o.nodeNum,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(o.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (o.detail.isNotEmpty)
                    Text(
                      o.detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PanelText.body(context, color: c.muted)
                          .copyWith(fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
      onChanged: (v) => setState(() => _pickedBaseNum = v),
    );
  }

  /// One-line amber note when the map's newest session used a different
  /// base radio than this one will. Not a block: moving to a new base is
  /// legitimate, but comparisons assume the same base position.
  Widget? _baseMismatchNote(int? mapId, int? baseNum) {
    if (mapId == null || baseNum == null) return null;
    final sessions =
        ref.watch(_mapSessionsProvider(mapId)).valueOrNull ?? const [];
    if (sessions.isEmpty) return null;
    final maps = ref.watch(coverageMapsProvider).valueOrNull ?? const [];
    final mapBase =
        maps.where((m) => m.id == mapId).map((m) => m.baseNodeId).firstOrNull;
    final localId = sessions
            .map((s) => s.baseNodeId)
            .firstWhere((id) => id != null, orElse: () => null) ??
        mapBase;
    if (localId == null) return null;
    final nodes = ref.watch(nodesProvider).valueOrNull ?? const [];
    final prev = nodes.where((n) => n.id == localId).firstOrNull;
    if (prev == null || prev.nodeId == baseNum) return null;
    final label = radioIdentityLabel(prev.nodeId,
        dbNode: prev, live: ref.read(meshRadioProvider).nodes[prev.nodeId]);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'Earlier sessions on this map used $label. Comparisons across '
        'sessions assume the same base position.',
        key: const ValueKey('base-mismatch'),
        style: PanelText.body(context, color: PanelColors.of(context).fix),
      ),
    );
  }

  // ─── Start form ──────────────────────────────────────

  void _setMode(StartMode mode) =>
      ref.read(chosenStartModeProvider.notifier).choose(mode);

  /// The mode panel: what the connected node is on (LCD), F1 Survey /
  /// F2 Link test, and F3 Plan a test (the guided test).
  Widget _modePanel() {
    final linkReady = ref.watch(meshLinkStateProvider).valueOrNull ==
        RadioConnectionState.ready;
    final isPro = ref.watch(isProProvider).valueOrNull ??
        ref.read(proEntitlementProvider).isPro;
    final survey = _networkMode;
    return PanelSurface(
      key: const ValueKey('start-mode-panel'),
      headerLeft: AppInfo.displayName,
      headerRight: linkReady ? 'Node · Live' : 'Node · Off',
      footer: 'Select a mode, then follow the checklist',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          gutter(const NodeLcd()),
          const SizedBox(height: 16),
          ..._readyBlock(),
          gutter(const Silkscreen('Mode')),
          const SizedBox(height: 10),
          gutter(KeyedSubtree(
            key: const ValueKey('session-mode'),
            child: PanelKeyRow(keys: [
              PanelKey(
                key: const ValueKey('session-mode-survey'),
                legend: 'F1',
                title: 'Survey',
                description: 'Map a mesh. Drive and log every node you hear.',
                selected: survey,
                onPressed: () => _setMode(StartMode.survey),
              ),
              PanelKey(
                key: const ValueKey('session-mode-link'),
                legend: 'F2',
                title: 'Link test',
                description:
                    'Test your own link. Base and mobile, private channel.',
                selected: !survey,
                onPressed: () => _setMode(StartMode.linkTest),
              ),
            ]),
          )),
          const SizedBox(height: 12),
          // The guided test, a full key like the two modes and under the
          // same name as on the Coverage tab. Pro: tagged for a free user.
          gutter(PanelKey(
            key: const ValueKey('guided-test-row'),
            legend: 'F3',
            title: 'Plan a test',
            description: 'Compare antennas, range settings or nodes. '
                'The app walks you through each step.',
            trailing: isPro ? null : const PanelTag('Pro'),
            onPressed: () => GuidedTestFlow.open(context, mapId: _mapId),
          )),
        ],
      ),
    );
  }

  /// "Ready now": what is set up, in one sentence, and the one key that
  /// starts it. Empty when nothing can start yet without a choice (the
  /// procedure below then says what to fix).
  List<Widget> _readyBlock() {
    ref.watch(meshLinkStateProvider);
    ref.watch(radioRolesProvider);
    final suggestion = _suggestion();
    final radio = ref.read(meshRadioProvider);
    final c = PanelColors.of(context);
    Widget block(String sentence, {Widget? action, Color? color}) =>
        KeyedSubtree(
          key: const ValueKey('start-ready'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              gutter(const Silkscreen('Ready now')),
              const SizedBox(height: 8),
              gutter(PanelLine(sentence,
                  key: const ValueKey('start-ready-line'), color: color)),
              if (action != null) ...[
                const SizedBox(height: 10),
                gutter(action),
              ],
              const SizedBox(height: 16),
            ],
          ),
        );
    switch (suggestion) {
      case StartSuggestion.connect:
        return const [];
      case StartSuggestion.onBase:
        return [
          block(
              'This is your base node. Connect to the node you carry to '
              'start a link test.',
              color: c.fix),
        ];
      case StartSuggestion.setUpNodes:
        return [
          block(
            'No base node yet. Set up a base and a mobile for a link test, '
            'or choose Survey to map a mesh.',
            action: Align(
              alignment: Alignment.centerLeft,
              child: PanelButton(
                key: const ValueKey('start-ready-setup'),
                label: 'Open Node Setup',
                onPressed: _openRadioSetup,
              ),
            ),
          ),
        ];
      case StartSuggestion.survey:
        if (!_networkMode) {
          return [
            block(
              'Your node is on a mesh\'s own channel. It can survey that '
              'mesh now; a link test needs your private test channel.',
              action: Align(
                alignment: Alignment.centerLeft,
                child: PanelButton(
                  key: const ValueKey('start-ready-survey'),
                  label: 'Survey this mesh',
                  onPressed: () => _setMode(StartMode.survey),
                ),
              ),
            ),
          ];
        }
        return [
          block('Your node is on a mesh\'s own channel: ready to survey it. '
              'Check the list below and start the drive.'),
        ];
      case StartSuggestion.linkTest:
        final maps = ref.watch(baseMapsProvider);
        final mapId = maps.any((m) => m.id == _mapId)
            ? _mapId
            : (maps.isNotEmpty ? maps.last.id : null);
        if (mapId == null) {
          return [
            block('Base and mobile are set up for a link test. Make a map '
                '(step 4) and it can start.'),
          ];
        }
        final mapName = maps.firstWhere((m) => m.id == mapId).name;
        final preset = radio.currentPreset;
        final relays =
            RadioRoles.relayHopsIn(ref.read(sharedPreferencesProvider));
        final what = [
          'Base and mobile are set up',
          if (preset != null) ' on ${preset.displayName}',
          if (relays > 0) ', with $relays ${relays == 1 ? 'relay' : 'relays'}',
          '. One tap records a link test on "$mapName".',
        ].join();
        return [
          block(
            what,
            action: RecKey(
              key: const ValueKey('start-quick'),
              label: 'Start link test',
              onPressed: _busy
                  ? null
                  : () {
                      setState(() => _mapId = mapId);
                      _setMode(StartMode.linkTest);
                      _startSession();
                    },
            ),
          ),
          if (radio.protocol != RadioProtocol.meshcore) ...[
            gutter(PanelKeySecondary(
              key: const ValueKey('start-add-relay'),
              legend: '+',
              title: relays > 0 ? 'Add another relay' : 'Add a relay',
              onPressed: _openRadioSetup,
            )),
            const SizedBox(height: 16),
          ],
        ];
    }
  }

  List<Widget> _startForm(BuildContext context) {
    return [
      _modePanel(),
      const SizedBox(height: 20),
      if (_networkMode)
        const NetworkStartForm()
      else
        ..._baseStartForm(context),
    ];
  }

  List<Widget> _baseStartForm(BuildContext context) {
    final c = PanelColors.of(context);
    final radio = ref.read(meshRadioProvider);
    final connected = ref.watch(meshLinkStateProvider).valueOrNull ==
        RadioConnectionState.ready;
    final public = connected && radio.onPublicChannel;
    final ready = connected && !public;
    // Base sessions go on base maps; network maps are for drives.
    final maps = ref.watch(baseMapsProvider);
    if (_mapId != null && !maps.any((m) => m.id == _mapId)) _mapId = null;
    _mapId ??= maps.isNotEmpty ? maps.last.id : null;

    final effectiveSec = ref
        .read(sessionManagerProvider)
        .effectivePingIntervalSec(_pingIntervalSec);
    final prefs = ref.read(sharedPreferencesProvider);
    // "Direct only" is offered with relays in the test mesh (Meshtastic).
    final relays = RadioRoles.relayHopsIn(prefs);
    final directOnly = AppConstants.probeDirectOnly(prefs);
    // MeshCore: the ping is a trace, and it is also the base beacon.
    final meshCore = radio.protocol == RadioProtocol.meshcore;

    // Built first: it loads the remembered choices the summary reads.
    final rigPickers = _rigPickers();
    final rigs = ref.watch(rigProfilesProvider).valueOrNull ?? const [];
    String rigName(int? id) =>
        rigs.where((r) => r.id == id).map((r) => r.name).firstOrNull ?? 'None';
    final rigsChosen = _mobileRigId != null || _baseRigId != null;
    final rigSummary = !rigsChosen
        ? 'Antennas and cables, for comparing setups.'
        : 'Mobile: ${rigName(_mobileRigId)} · Base: ${rigName(_baseRigId)}';

    // The node, and whether the phone is on the base by mistake.
    final roles = ref.watch(radioRolesProvider);
    final myNum = radio.myNodeId;
    final setupBase = roles.nodeOf(RadioRole.base);
    final baseNum = _chosenBaseNum;
    final onBase = connected &&
        myNum != null &&
        (baseNum == myNum || roles.roleOfNode(myNum) == RadioRole.base);
    final nodes = ref.watch(nodesProvider).valueOrNull ?? const [];
    final baseLabel = baseNum == null
        ? null
        : radioIdentityLabel(baseNum,
            dbNode: nodes.where((n) => n.nodeId == baseNum).firstOrNull,
            live: radio.nodes[baseNum]);

    final nodeStep = ProcedureStep(
      number: '1',
      label: 'Node connected',
      status: !connected
          ? 'Fix'
          : onBase
              ? 'Check'
              : 'OK',
      statusKind:
          connected && !onBase ? ProcedureStatus.ok : ProcedureStatus.fix,
      subtitle: connected ? '${radio.displayName} over Bluetooth' : null,
      action: !connected
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                PanelLine(
                  'Connect your node first: tap No node at the top of this '
                  'screen, or the key below.',
                  color: c.fix,
                ),
                PanelButton(
                  key: const ValueKey('start-connect'),
                  label: 'Connect a node',
                  onPressed: () => showConnectDialog(context),
                ),
              ],
            )
          : onBase
              ? PanelLine(
                  'Your phone is connected to the base node. Connect to the '
                  'node you carry before recording.',
                  color: c.fix)
              : null,
    );

    final channelStep = !connected
        ? const ProcedureStep(
            number: '2',
            label: 'Test channel',
            status: 'Wait',
            statusKind: ProcedureStatus.wait,
          )
        : public
            ? ProcedureStep(
                number: '2',
                label: 'Test channel',
                status: 'Fix',
                statusKind: ProcedureStatus.fix,
                subtitle: meshCore
                    ? 'Your node is on the public mesh settings. Run Node '
                        'Setup to put both nodes on a private test '
                        'frequency first.'
                    : 'Your node is on the public channel. Run Node Setup '
                        'to put both nodes on the private test channel '
                        'first.',
                action: PanelButton(
                  key: const ValueKey('start-open-node-setup'),
                  label: 'Open Node Setup',
                  onPressed: _openRadioSetup,
                ),
              )
            : ProcedureStep(
                number: '2',
                label: 'Test channel',
                status: 'OK',
                statusKind: ProcedureStatus.ok,
                subtitle: 'Range setting: '
                    '${radio.currentPreset?.displayName ?? 'not known yet'}',
                action: PanelButton(
                  key: const ValueKey('start-change-range'),
                  label: 'Change',
                  onPressed: _openRadioSetup,
                ),
              );

    final picker = ready && setupBase == null ? _basePicker(radio) : null;
    final mismatch = ready ? _baseMismatchNote(_mapId, baseNum) : null;
    final baseStep = !ready
        ? const ProcedureStep(
            number: '3',
            label: 'Base node',
            status: 'Wait',
            statusKind: ProcedureStatus.wait,
          )
        : ProcedureStep(
            number: '3',
            label: 'Base node',
            status: baseNum == null ? 'Fix' : 'OK',
            statusKind:
                baseNum == null ? ProcedureStatus.fix : ProcedureStatus.ok,
            subtitle: baseLabel,
            action: (baseNum == null || picker != null || mismatch != null)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Only until a base is picked (A16 first run: the
                      // warning stayed under a picked base).
                      if (baseNum == null)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            'No base node set up — run Settings → Node Setup',
                            key: const ValueKey('no-setup-base'),
                            style: PanelText.body(context, color: c.fix),
                          ),
                        ),
                      if (picker != null) ...[
                        const SizedBox(height: 8),
                        picker,
                      ],
                      if (mismatch != null) mismatch,
                    ],
                  )
                : null,
          );

    final mapStep = ProcedureStep(
      number: '4',
      label: 'Map',
      status: _mapId != null ? 'OK' : 'New',
      statusKind: _mapId != null ? ProcedureStatus.ok : ProcedureStatus.fix,
      subtitle:
          maps.isEmpty ? 'No coverage maps yet. Make one to start.' : null,
      action: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (maps.isNotEmpty) ...[
            const SizedBox(height: 6),
            DropdownButtonFormField<int>(
              key: const ValueKey('start-map-pick'),
              initialValue: _mapId,
              isExpanded: true,
              itemHeight: null,
              decoration: const InputDecoration(labelText: 'Coverage map'),
              items: [
                for (final m in maps)
                  DropdownMenuItem(
                      value: m.id, child: Text(m.name, softWrap: true)),
              ],
              onChanged: (v) => setState(() => _mapId = v),
            ),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: PanelButton(
              key: const ValueKey('start-new-map'),
              label: 'New map',
              onPressed: !ready
                  ? null
                  : () async {
                      final id = await showCreateMapDialog(context, ref);
                      if (id != null && mounted) setState(() => _mapId = id);
                    },
            ),
          ),
        ],
      ),
    );

    final gps = _gps;
    final gpsLine = gpsStatusLine(gps);
    final gpsStep = ProcedureStep(
      number: '5',
      label: 'GPS fix',
      status: switch (gps.status) {
        GpsStatus.fix => gpsLine.problem ? 'Check' : 'OK',
        GpsStatus.searching || GpsStatus.unknown => 'Wait',
        GpsStatus.notAsked => 'Ask',
        GpsStatus.denied || GpsStatus.off => 'Fix',
      },
      statusKind: switch (gps.status) {
        GpsStatus.fix =>
          gpsLine.problem ? ProcedureStatus.fix : ProcedureStatus.ok,
        GpsStatus.searching ||
        GpsStatus.unknown ||
        GpsStatus.notAsked =>
          ProcedureStatus.wait,
        GpsStatus.denied || GpsStatus.off => ProcedureStatus.fix,
      },
      action: Text(
        gpsStepText(gpsLine.text),
        key: const ValueKey('gps-status'),
        style: PanelText.body(context, color: gpsLine.problem ? c.fix : null),
      ),
    );

    final hardwareStep = ProcedureStep(
      number: '6',
      label: 'Hardware profile',
      status: rigsChosen ? 'Set' : 'Optional',
      statusKind: rigsChosen ? ProcedureStatus.info : ProcedureStatus.wait,
      subtitle: rigSummary,
      action: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!_showRigs && !rigsChosen)
            Align(
              alignment: Alignment.centerLeft,
              child: PanelButton(
                key: const ValueKey('hardware-profiles'),
                label: 'Choose profiles',
                color: c.body,
                onPressed: () => setState(() => _showRigs = true),
              ),
            )
          else ...[
            const SizedBox(height: 8),
            ...rigPickers,
          ],
        ],
      ),
    );

    // The ping switch's sentence, with what changed it.
    final pingWarn = meshCore && !_ping;
    final pingDetail =
        '${meshCore ? 'A link check every ${AppConstants.formatSeconds(effectiveSec)}: did it come back, and '
            'how well each node heard the other. On MeshCore it is also the '
            'base beacon.' : 'A small test message every ${AppConstants.formatSeconds(effectiveSec)}; its reply needs the '
            'link to work both ways.'}'
        '${meshCore && !_ping ? ' Off: nothing from the base is recorded.' : ''}'
        ' Interval is in Settings.';
    final pingLabel = meshCore ? 'Check the link to the base' : 'Ping the base';
    final optionsSummary = [
      if (_nameController.text.trim().isNotEmpty)
        _nameController.text.trim()
      else
        'Name',
      _ping
          ? '${meshCore ? 'Link check' : 'Ping'} every ${AppConstants.formatSeconds(effectiveSec)}'
          : (meshCore ? 'Link checks off' : 'Pings off'),
      if (_ping && !meshCore && relays > 0 && directOnly) 'Direct only',
    ].join(' · ');

    final options = PanelDisclosure(
      key: const ValueKey('session-options'),
      title: 'Options',
      summary: optionsSummary,
      initiallyExpanded: pingWarn,
      children: [
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Session name (optional)',
            hintText: 'e.g., Walk to the park',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        PanelToggle(
          key: const ValueKey('start-ping'),
          label: pingLabel,
          detail: pingDetail,
          detailColor: pingWarn ? c.fix : null,
          value: _ping,
          onChanged: (v) => setState(() => _ping = v),
        ),
        if (_ping && !meshCore && relays > 0)
          PanelToggle(
            key: const ValueKey('direct-only'),
            label: 'Direct only',
            detail: 'Pings may not pass through your '
                '${relays == 1 ? 'relay' : '$relays relays'}, so only direct '
                'contact with the base counts. Needs a base logger: a bare '
                'base node\'s pings can still be relayed.',
            value: directOnly,
            onChanged: (v) async {
              await prefs.setBool(AppConstants.prefProbeDirectOnly, v);
              if (mounted) setState(() {});
            },
          ),
        if (_ping && connected) AirtimeExplainer.forRadio(radio.currentPreset),
      ],
    );

    // Required: steps 1 to 4. GPS asks for permission at the start, and
    // its refusal is worded there (start-error).
    final String? reason = !connected
        ? 'Step 1 must read OK: connect your node.'
        : onBase
            ? 'Step 1: connect to the node you carry, not the base.'
            : public
                ? 'Step 2 must read OK: put the node on the test channel.'
                : baseNum == null
                    ? 'Step 3 must read OK: choose the base node.'
                    : _mapId == null
                        ? 'Step 4 must read OK: make a map.'
                        : null;
    final canStart = reason == null && !_busy;

    final ended = ref.watch(endedSessionIdProvider) != null;
    // First run, last step of the Get started card: say so here, where the
    // card's "Go to Live" lands (first run 2026-11-07: "leaves you hanging").
    final lastStep = onLastGetStartedStep(ref);
    return [
      if (ended) ...[
        const EndedSessionReport(),
        const SizedBox(height: 20),
      ],
      PanelSurface(
        key: const ValueKey('link-test-procedure'),
        headerLeft: 'Link test',
        headerRight: 'Procedure 2 · Pre-test',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (lastStep) ...[
              gutter(const PanelNote(
                key: ValueKey('start-last-step'),
                title: 'Last step',
                text: 'Pick the map, leave the base behind, then tap Start '
                    'session.',
              )),
              const SizedBox(height: 14),
            ],
            ProcedureList(steps: [
              nodeStep,
              channelStep,
              baseStep,
              mapStep,
              gpsStep,
              hardwareStep,
            ]),
            const SizedBox(height: 10),
            gutter(options),
            gutter(const BaseBeaconAgeNotice()),
            if (ref.watch(notificationsAllowedProvider).valueOrNull != true)
              gutter(_statusLine('Out-of-range alerts need notifications.')),
            const SizedBox(height: 18),
            gutter(RecKey(
              key: const ValueKey('start-session'),
              label: 'Start session',
              onPressed: canStart ? _startSession : null,
            )),
            if (reason != null)
              gutter(Center(
                child: PanelLine(reason,
                    key: const ValueKey('start-reason'), small: true),
              )),
            if (_startError case final error?)
              gutter(Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error,
                  key: const ValueKey('start-error'),
                  style: PanelText.body(context, color: c.fix),
                ),
              )),
            if (!meshCore) ...[
              const SizedBox(height: 14),
              gutter(PanelKeySecondary(
                key: const ValueKey('base-logger-row'),
                legend: 'F4',
                title: 'Be the base logger',
                onPressed: () => BaseLoggerScreen.open(context),
              )),
              gutter(const PanelLine(
                  'Use this device at the base instead: it answers the '
                  'walker\'s pings, so each one shows both directions.',
                  small: true)),
            ],
          ],
        ),
      ),
    ];
  }

  Future<void> _saveRigChoice(SharedPreferences prefs, String key, int? id) =>
      id == null ? prefs.remove(key) : prefs.setInt(key, id);

  List<Widget> _rigPickers() {
    final rigs = ref.watch(rigProfilesProvider).valueOrNull ?? const [];
    final prefs = ref.read(sharedPreferencesProvider);
    if (!_rigsLoaded) {
      _rigsLoaded = true;
      _mobileRigId = prefs.getInt(AppConstants.prefLastMobileRig);
      _baseRigId = prefs.getInt(AppConstants.prefLastBaseRig);
    }
    // Forget choices whose rig was archived.
    if (rigs.isNotEmpty || ref.read(rigProfilesProvider).hasValue) {
      if (!rigs.any((r) => r.id == _mobileRigId)) _mobileRigId = null;
      if (!rigs.any((r) => r.id == _baseRigId)) _baseRigId = null;
    }

    Widget picker(
        String label, String role, int? value, ValueChanged<int?> onChanged) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: DropdownButtonFormField<int?>(
          key: ValueKey('$role-$value-${rigs.length}'),
          initialValue: value,
          isExpanded: true,
          itemHeight: null,
          decoration: InputDecoration(
            labelText: label,
            isDense: true,
          ),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('None')),
            for (final r in rigs)
              if (r.role == role || r.role == rigRoleEither || r.id == value)
                DropdownMenuItem<int?>(
                  value: r.id,
                  child: Text(
                    '${r.name} (${formatGainDb(netGainDb(r))})',
                    softWrap: true,
                  ),
                ),
          ],
          onChanged: onChanged,
        ),
      );
    }

    return [
      picker('Mobile hardware profile', rigRoleMobile, _mobileRigId,
          (v) => setState(() => _mobileRigId = v)),
      picker('Base hardware profile', rigRoleBase, _baseRigId,
          (v) => setState(() => _baseRigId = v)),
      Align(
        alignment: Alignment.centerLeft,
        // Pro gate: creating a rig is Pro; picking existing rigs stays free.
        child: ProGate(
          feature: ProFeature.rigProfiles,
          freeAllowed:
              (ref.watch(rigProfilesProvider).valueOrNull?.length ?? 0) <
                  freeHardwareProfiles,
          onUnlocked: _newRig,
          builder: (context, unlocked, activate) => PanelButton(
            key: const ValueKey('start-new-rig'),
            onPressed: activate,
            label: unlocked
                ? 'New hardware profile'
                : 'New hardware profile (Pro)',
          ),
        ),
      ),
    ];
  }

  Future<void> _newRig() async {
    final id = await showRigEditor(context, ref);
    if (id == null || !mounted) return;
    // Assign to the role it fits; mobile first if both are empty.
    final rig = await ref.read(databaseProvider).getRigProfile(id);
    setState(() {
      if (rig?.role == rigRoleBase ||
          (rig?.role == rigRoleEither && _mobileRigId != null)) {
        _baseRigId = id;
      } else {
        _mobileRigId = id;
      }
    });
  }

  /// The base's beacon is recorded as switched off (Stop after a session,
  /// or set up without one). A session would still run on pings alone, so
  /// ask rather than refuse. True = go ahead.
  Future<bool> _confirmBeaconOff() async {
    // MeshCore: the beacon is the link check itself (the switch above).
    if (ref.read(meshRadioProvider).protocol == RadioProtocol.meshcore) {
      return true;
    }
    final roles = ref.read(radioRolesProvider);
    final beacon = roles.baseBeacon;
    final off = roles.nodeOf(RadioRole.base) != null &&
        beacon != null &&
        (beacon.kind == BeaconKind.none || beacon.intervalSec <= 0);
    if (!off) return true;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Base beacon is off'),
        content: const Text(
            'Your base is not sending its beacon (it was stopped after a '
            'session, or set up without one). Pings still measure the link, '
            'but nothing from the base itself will be recorded and gaps '
            'will not count as dead zones. Start it with Node Setup, or '
            'from the beacon card while connected to the base.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Start anyway')),
        ],
      ),
    );
    return go == true && mounted;
  }

  Future<void> _startSession() async {
    if (!await _confirmBeaconOff()) return;
    setState(() {
      _busy = true;
      _startError = null;
    });
    try {
      await ref.read(sessionManagerProvider).startSession(
            coverageMapId: _mapId!,
            baseMeshNodeId: _chosenBaseNum,
            name: _nameController.text.trim(),
            pingIntervalSec: _ping ? _pingIntervalSec : 0,
            mobileRigId: _mobileRigId,
            baseRigId: _baseRigId,
          );
      ref.read(endedSessionIdProvider.notifier).state = null;
      final prefs = ref.read(sharedPreferencesProvider);
      await _saveRigChoice(prefs, AppConstants.prefLastMobileRig, _mobileRigId);
      await _saveRigChoice(prefs, AppConstants.prefLastBaseRig, _baseRigId);
      // Started, but positions only come once GPS has a fix: say so.
      final gps = ref.read(gpsServiceProvider).state;
      if (gps.status != GpsStatus.fix && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Recording, but GPS has no fix yet. Packets get a '
              'position once it does; move to open sky if it takes long.'),
        ));
      }
      // A one-off platform note (Android: battery settings), queued
      // after the GPS one so neither hides the other.
      final notice = ref.read(sessionManagerProvider).startNotice;
      if (notice != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(notice),
          duration: const Duration(seconds: 12),
          action: SnackBarAction(label: 'OK', onPressed: () {}),
        ));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _startError = switch (e) {
              SessionStartError() => e.message,
              // Refusals worded for the user (e.g. a MeshCore session with
              // neither beacon nor link checks) pass through userMessage.
              _ => userMessage(e, doing: 'starting the session'),
            });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
