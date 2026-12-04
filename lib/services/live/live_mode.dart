// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/database/network_queries.dart';
import '../../data/radio/mesh_radio.dart';
import '../../data/radio/meshcore/meshcore_presets.dart';
import '../../providers.dart';
import '../../ui/panel_screens/start/start_kit.dart';
import '../../ui/protocol_text.dart';
import '../../utils/user_errors.dart' show shortNodeId;
import '../radio_roles.dart';
import 'second_node_status.dart';

export '../../ui/panel_screens/start/start_kit.dart'
    show StartMode, StartSuggestion;

// The Live screen's read-only mode line (live view Step 0): recording and
// elapsed time, Survey or Link test (the chosen mode while idle), and for
// each connected node its mesh, range setting, channel, frequency, name
// and link. Never a control: the mode is changed only in the start sheet.

// ─── Node identity ─────────────────────────────────────

/// A name that is really an id: `!a385f0c1`, or 8+ hex digits (a MeshCore
/// node with no name shows its key as hex).
bool looksLikeRawId(String s) =>
    RegExp(r'^!?[0-9a-fA-F]{8,}$').hasMatch(s.trim());

/// The short id of [nodeNum]: Meshtastic `!a385` (the last four hex digits,
/// as everywhere in the app, [shortNodeId]); MeshCore the key prefix
/// `a3f2…` (the first two bytes of the public key: a MeshCore node number
/// is the key's first four bytes, big-endian).
String shortIdFor(int nodeNum, RadioProtocol protocol) =>
    protocol == RadioProtocol.meshcore
        ? '${((nodeNum >> 16) & 0xffff).toRadixString(16).padLeft(4, '0')}…'
        : shortNodeId(nodeNum);

/// How a node is named on the Live screen: [name] (its own long name, the
/// user's label…), else [fallbackName] (e.g. the Node Setup role name),
/// else its short id ([shortIdFor]). A name that is only an id
/// ([looksLikeRawId], e.g. 12 hex digits) is never used when a better
/// label exists. Empty only when nothing at all is known.
String nodeIdentityLabel({
  String? name,
  int? nodeNum,
  RadioProtocol protocol = RadioProtocol.meshtastic,
  String? fallbackName,
}) {
  for (final n in [name, fallbackName]) {
    final t = n?.trim() ?? '';
    if (t.isNotEmpty && !looksLikeRawId(t)) return t;
  }
  if (nodeNum != null) return shortIdFor(nodeNum, protocol);
  for (final n in [name, fallbackName]) {
    final t = n?.trim() ?? '';
    if (t.isNotEmpty) return t;
  }
  return '';
}

/// "Meshtastic" / "MeshCore" as an upper-case factual tag: "MESHTASTIC".
String meshTag(RadioProtocol p) => protocolLabel(p).toUpperCase();

/// The protocol of a stored `sessions.protocol` value.
RadioProtocol protocolOfName(String? name) =>
    name == RadioProtocol.meshcore.name
        ? RadioProtocol.meshcore
        : RadioProtocol.meshtastic;

/// The range setting's short display name: Meshtastic "Long Fast";
/// MeshCore the community the radio's settings match ("USA") when known,
/// else the ladder name ("Fast"). [presetId] is a stored id (a session's
/// `loraPreset`), used when [preset] is null. Null when nothing is known.
String? rangeSettingLabel(RadioProtocol protocol,
    {RadioPreset? preset, String? presetId, String regionName = ''}) {
  if (protocol == RadioProtocol.meshcore) {
    if (regionName.isNotEmpty) return regionName;
    final id = preset?.id ?? presetId;
    if (id == null || id.isEmpty) return null;
    final mod = MeshCoreModulations.byId(MeshCoreModulations.ladderId(id));
    return mod?.name ?? preset?.displayName ?? anyPresetDisplayName(id);
  }
  if (preset != null) return preset.displayName;
  if (presetId == null || presetId.isEmpty) return null;
  return anyPresetDisplayName(presetId);
}

// ─── Chosen mode ───────────────────────────────────────

/// What the start panel would offer now (see [suggestStart]), from the
/// connected node and Node Setup's roles (a base picked by hand in the
/// start form is not known here).
final startSuggestionProvider = Provider<StartSuggestion>((ref) {
  final radio = ref.watch(meshRadioProvider);
  final connected =
      (ref.watch(meshLinkStateProvider).valueOrNull ?? radio.state) ==
          RadioConnectionState.ready;
  final roles = ref.watch(radioRolesProvider);
  final myNum = radio.myNodeId;
  final baseNum = roles.nodeOf(RadioRole.base);
  return suggestStart(
    connected: connected,
    onPublicChannel: connected && radio.onPublicChannel,
    baseKnown: baseNum != null,
    onBase: connected &&
        myNum != null &&
        (baseNum == myNum || roles.roleOfNode(myNum) == RadioRole.base),
  );
});

/// The mode the user has chosen for the next session (Survey or Link
/// test): the remembered one ([startModePrefKey], the same pref the start
/// panel writes), else what the node can do now ([initialStartMode]).
/// [ChosenStartMode.choose] remembers a new choice. The session panel's
/// own copy keeps working; it can switch to this provider later.
final chosenStartModeProvider =
    NotifierProvider<ChosenStartMode, StartMode>(ChosenStartMode.new);

class ChosenStartMode extends Notifier<StartMode> {
  @override
  StartMode build() => initialStartMode(
      ref.watch(sharedPreferencesProvider), ref.watch(startSuggestionProvider));

  /// Remember [mode] (written to [startModePrefKey]).
  Future<void> choose(StartMode mode) async {
    state = mode;
    await writeStartMode(ref.read(sharedPreferencesProvider), mode);
  }
}

// ─── The mode line ─────────────────────────────────────

/// Which of the phone's nodes a line is about.
enum LiveNodeSlot { main, second }

/// One connected (or wanted) node on the mode line.
class LiveNodeLine {
  final LiveNodeSlot slot;
  final RadioProtocol protocol;

  /// "Long Fast", "USA"; null while unknown.
  final String? rangeSetting;

  /// The primary channel's name ("MeshTest", "LongFast"); empty if unknown.
  final String channelName;

  /// On a mesh's public channel; null while the node isn't ready.
  final bool? onPublicChannel;

  /// Centre frequency, MHz; null when unknown.
  final double? frequencyMHz;

  /// [nodeIdentityLabel] of the node.
  final String identity;

  /// Mesh node number, when known.
  final int? nodeNum;

  final RadioConnectionState link;

  const LiveNodeLine({
    required this.slot,
    required this.protocol,
    this.rangeSetting,
    this.channelName = '',
    this.onPublicChannel,
    this.frequencyMHz,
    this.identity = '',
    this.nodeNum,
    this.link = RadioConnectionState.disconnected,
  });

  bool get ready => link == RadioConnectionState.ready;

  /// "MESHTASTIC" (a factual tag, never branding).
  String get meshTag => protocolLabel(protocol).toUpperCase();

  /// "MESHTASTIC Long Fast" (just the tag while the setting is unknown).
  String get compact =>
      rangeSetting == null ? meshTag : '$meshTag $rangeSetting';

  /// "906.875" (MHz, three decimals), null when unknown.
  String? get frequencyLabel => frequencyMHz?.toStringAsFixed(3);

  /// "Public channel" / "Private channel"; null while unknown.
  String? get channelKind => onPublicChannel == null
      ? null
      : onPublicChannel!
          ? 'Public channel'
          : 'Private channel';

  /// "906.875 · LongFast": the second, smaller line of the mode line.
  String get detail => [
        if (frequencyLabel != null) frequencyLabel!,
        if (channelName.isNotEmpty) channelName,
      ].join(' · ');

  @override
  bool operator ==(Object other) =>
      other is LiveNodeLine &&
      other.slot == slot &&
      other.protocol == protocol &&
      other.rangeSetting == rangeSetting &&
      other.channelName == channelName &&
      other.onPublicChannel == onPublicChannel &&
      other.frequencyMHz == frequencyMHz &&
      other.identity == identity &&
      other.nodeNum == nodeNum &&
      other.link == link;

  @override
  int get hashCode => Object.hash(slot, protocol, rangeSetting, channelName,
      onPublicChannel, frequencyMHz, identity, nodeNum, link);
}

/// What the mode line says (see [liveModeLineProvider]).
class LiveModeLineData {
  final bool recording;

  /// When the recording started; null while idle.
  final DateTime? startedAt;

  /// The recording's mode, else the chosen one ([chosenStartModeProvider]).
  final StartMode mode;

  /// The main node first, then the second node of a two-node Survey.
  /// Empty when no node is connected or being connected.
  final List<LiveNodeLine> nodes;

  const LiveModeLineData({
    required this.recording,
    this.startedAt,
    required this.mode,
    this.nodes = const [],
  });

  LiveNodeLine? get main =>
      nodes.where((n) => n.slot == LiveNodeSlot.main).firstOrNull;
  LiveNodeLine? get second =>
      nodes.where((n) => n.slot == LiveNodeSlot.second).firstOrNull;

  /// "SURVEY" / "LINK TEST".
  String get modeWord => mode == StartMode.survey ? 'SURVEY' : 'LINK TEST';

  /// The one-line text: "SURVEY · MESHTASTIC Long Fast", with two nodes
  /// "SURVEY · MESHTASTIC Long Fast + MESHCORE USA"; just "SURVEY" with
  /// no node.
  String get text => nodes.isEmpty
      ? modeWord
      : '$modeWord · ${nodes.map((n) => n.compact).join(' + ')}';

  /// The details sheet's title: [text] with one node; with two only the
  /// meshes ("SURVEY · MESHTASTIC + MESHCORE"), since the mode line right
  /// above already names each node's settings (Andy 2026-11-30: the full
  /// two-node line wrapped mid-name).
  String get titleText => nodes.length < 2
      ? text
      : '$modeWord · ${nodes.map((n) => n.protocol == RadioProtocol.meshcore ? 'MESHCORE' : 'MESHTASTIC').join(' + ')}';

  /// The compact two-node form: "SURVEY · MT Long Fast + MC USA" (mesh
  /// initials), for narrow places; the same as [text] with one node.
  String get compactText => nodes.length < 2
      ? text
      : '$modeWord · ${nodes.map((n) => '${n.protocol == RadioProtocol.meshcore ? 'MC' : 'MT'}'
          '${n.rangeSetting == null ? '' : ' ${n.rangeSetting}'}').join(' + ')}';

  /// Time recorded at [now]: "12:40", "1:02:03"; null while idle.
  String? elapsedLabel(DateTime now) {
    final s = startedAt;
    if (!recording || s == null) return null;
    final d = now.difference(s);
    final total = d.isNegative ? 0 : d.inSeconds;
    final h = total ~/ 3600, m = (total ~/ 60) % 60, sec = total % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(sec)}' : '$m:${two(sec)}';
  }

  @override
  bool operator ==(Object other) =>
      other is LiveModeLineData &&
      other.recording == recording &&
      other.startedAt == startedAt &&
      other.mode == mode &&
      _listEq(other.nodes, nodes);

  @override
  int get hashCode => Object.hash(recording, startedAt, mode, nodes.length);

  static bool _listEq(List<LiveNodeLine> a, List<LiveNodeLine> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The node line for [radio] (live values; [session]'s stored ones while
/// the radio can't say).
LiveNodeLine liveNodeLineFor(
  MeshRadio radio, {
  required LiveNodeSlot slot,
  RadioConnectionState? link,
  Session? session,
  String? fallbackName,
}) {
  final state = link ?? radio.state;
  final ready = state == RadioConnectionState.ready;
  final protocol = session != null && !ready
      ? protocolOfName(session.protocol)
      : radio.protocol;
  final myNum = radio.myNodeId;
  return LiveNodeLine(
    slot: slot,
    protocol: protocol,
    rangeSetting: rangeSettingLabel(protocol,
        preset: radio.currentPreset,
        presetId: session?.loraPreset,
        regionName: ready ? radio.regionName : ''),
    channelName:
        ready ? radio.primaryChannelName : (session?.channelName ?? ''),
    onPublicChannel: ready ? radio.onPublicChannel : null,
    frequencyMHz: radio.radioSettings?.frequencyMHz ?? session?.frequencyMhz,
    identity: nodeIdentityLabel(
        name: radio.displayName,
        nodeNum: myNum,
        protocol: protocol,
        fallbackName: fallbackName),
    nodeNum: myNum,
    link: state,
  );
}

/// The mode line (see [LiveModeLineData]), live.
final liveModeLineProvider = Provider<LiveModeLineData>((ref) {
  final main = ref.watch(activeSessionProvider).valueOrNull;
  final chosen = ref.watch(chosenStartModeProvider);
  final radio = ref.watch(meshRadioProvider);
  final link = ref.watch(meshLinkStateProvider).valueOrNull ?? radio.state;
  // Rebuild on a name or preset change too (the node list is downloaded
  // after the link is up).
  ref.watch(connectProgressProvider);
  final second = ref.watch(secondNodeStatusProvider);
  final roles = ref.watch(radioRolesProvider);
  final mode = main == null
      ? chosen
      : main.isNetwork
          ? StartMode.survey
          : StartMode.linkTest;
  final role = roles.roleOf(radio);
  final nodes = <LiveNodeLine>[
    if (radio.descriptor != null || link != RadioConnectionState.disconnected)
      liveNodeLineFor(radio,
          slot: LiveNodeSlot.main,
          link: link,
          session: main,
          // In a Survey a node is never "the base" or "the mobile".
          fallbackName: mode == StartMode.linkTest ? role?.label : null),
    if (second.radio != null)
      liveNodeLineFor(second.radio!,
          slot: LiveNodeSlot.second,
          link: second.state,
          session: second.session,
          fallbackName: second.name),
  ];
  return LiveModeLineData(
    recording: main != null,
    startedAt: main?.startedAt,
    mode: mode,
    nodes: nodes,
  );
});
