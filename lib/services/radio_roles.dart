// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/radio/meshcore/meshcore_presets.dart';
import '../data/radio/mesh_radio.dart';
import 'base_node.dart';

/// What a radio is for: the base stays put and sends the beacon; the
/// mobile is carried and connected to the phone while mapping.
enum RadioRole {
  base('Base'),
  mobile('Mobile');

  final String label;
  const RadioRole(this.label);

  RadioRole get other => this == base ? mobile : base;
}

/// Where a relay's position came from: its own GPS, or a pin dropped from
/// the phone's fix ("I'm at this relay").
enum RelayPositionSource {
  nodeGps('node_gps'),
  pin('pin');

  final String dbValue;
  const RelayPositionSource(this.dbValue);

  static RelayPositionSource? fromDb(String? v) {
    for (final s in values) {
      if (s.dbValue == v) return s;
    }
    return null;
  }
}

/// A relay node of a test mesh: a Meshtastic node set up by Node Setup as a
/// CLIENT relaying everything on the MeshTest channel and placed between the mobile and the
/// base. Remembered by node number, with its Bluetooth id once learned.
@immutable
class RelayNode {
  final int nodeNum;

  /// Its name when it was set up ("MeshTest Relay 1" when renamed).
  final String name;

  /// 1 to [RadioRoles.maxRelays]: its number in "Relay 1" / RLY1. Kept
  /// when other relays are removed, so names never change under a node.
  final int index;
  final String? deviceId;

  /// Last known position, and where it came from.
  final double? lat;
  final double? lon;
  final RelayPositionSource? positionSource;
  final DateTime? positionAt;

  /// The mobile node whose key Node Setup put in this relay's admin list
  /// (null: no grant).
  final int? remoteAdminNode;

  const RelayNode({
    required this.nodeNum,
    required this.name,
    required this.index,
    this.deviceId,
    this.lat,
    this.lon,
    this.positionSource,
    this.positionAt,
    this.remoteAdminNode,
  });

  /// "Relay 1".
  String get label => 'Relay $index';

  bool get hasPosition => lat != null && lon != null;

  RelayNode copyWith({
    String? name,
    String? deviceId,
    double? lat,
    double? lon,
    RelayPositionSource? positionSource,
    DateTime? positionAt,
    int? remoteAdminNode,
    bool clearRemoteAdmin = false,
  }) =>
      RelayNode(
        nodeNum: nodeNum,
        name: name ?? this.name,
        index: index,
        deviceId: deviceId ?? this.deviceId,
        lat: lat ?? this.lat,
        lon: lon ?? this.lon,
        positionSource: positionSource ?? this.positionSource,
        positionAt: positionAt ?? this.positionAt,
        remoteAdminNode:
            clearRemoteAdmin ? null : (remoteAdminNode ?? this.remoteAdminNode),
      );

  Map<String, dynamic> toJson() => {
        'node': nodeNum,
        'name': name,
        'index': index,
        if (deviceId != null) 'ble': deviceId,
        if (lat != null) 'lat': lat,
        if (lon != null) 'lon': lon,
        if (positionSource != null) 'pos_source': positionSource!.dbValue,
        if (positionAt != null) 'pos_at': positionAt!.millisecondsSinceEpoch,
        if (remoteAdminNode != null) 'admin_node': remoteAdminNode,
      };

  static RelayNode? fromJson(Object? json) {
    if (json is! Map) return null;
    final node = json['node'], index = json['index'];
    if (node is! int || index is! int) return null;
    final at = json['pos_at'];
    return RelayNode(
      nodeNum: node,
      name: json['name'] as String? ?? '',
      index: index,
      deviceId: json['ble'] as String?,
      lat: (json['lat'] as num?)?.toDouble(),
      lon: (json['lon'] as num?)?.toDouble(),
      positionSource: RelayPositionSource.fromDb(json['pos_source'] as String?),
      positionAt: at is int ? DateTime.fromMillisecondsSinceEpoch(at) : null,
      remoteAdminNode: json['admin_node'] as int?,
    );
  }
}

/// Which radio is the base and which the mobile, remembered by node
/// number (known once connected) and Bluetooth id (known from a scan, so
/// the connect list can tag radios before connecting).
///
/// Radio Setup assigns roles; connecting to a radio with a known node
/// number fills in its Bluetooth id.
class RadioRoles extends ChangeNotifier {
  static const mobileNodeKey = 'mobile_node_num';
  static const baseDeviceKey = 'base_ble_id';
  static const mobileDeviceKey = 'mobile_ble_id';
  static const basePresetKey = 'base_preset_id';
  static const mobilePresetKey = 'mobile_preset_id';
  static const baseRegionKey = 'base_region';
  static const mobileRegionKey = 'mobile_region';

  /// Frequency slot and transmit power the radio in each role was left on
  /// by Radio Setup (from the radio's own settings; absent when unknown).
  /// The base's power is also updated by a remote base change, forgotten
  /// when another node becomes the base or the base is restored from a
  /// backup, and copied into each session ([baseTxPowerIn]). 0 is the
  /// firmware's "maximum allowed" (shown as "Max").
  static const baseSlotKey = 'base_frequency_slot';
  static const mobileSlotKey = 'mobile_frequency_slot';
  static const baseTxPowerKey = 'base_tx_power_dbm';
  static const mobileTxPowerKey = 'mobile_tx_power_dbm';

  /// Centre frequency (MHz) each radio was left on, where the protocol
  /// sets an exact one (MeshCore); absent when unknown.
  static const baseFrequencyKey = 'base_frequency_mhz';
  static const mobileFrequencyKey = 'mobile_frequency_mhz';

  /// The beacon Radio Setup last wrote to the base (kind name, interval in
  /// seconds, when it was switched on in ms since epoch).
  static const baseBeaconKindKey = 'base_beacon_kind';
  static const baseBeaconIntervalKey = 'base_beacon_interval_sec';
  static const baseBeaconSinceKey = 'base_beacon_since_ms';

  /// When Radio Setup last wrote the base (each write restarts it, which
  /// restarts Range Test's 8-hour clock), ms since epoch.
  static const baseRestartedKey = 'base_restarted_ms';

  /// The mobile node number whose public key Radio Setup put in the base's
  /// `security.admin_key` (guided test, design §5): that mobile may change
  /// the base over the mesh. Absent when no grant was made.
  static const remoteAdminNodeKey = 'base_remote_admin_node';

  /// The relay nodes of the test mesh, as a JSON list of [RelayNode].
  static const relaysKey = 'relay_nodes_v1';

  /// At most this many relays (test mesh requirements §3).
  static const maxRelays = 6;

  /// Relays that need no Pro (requirements §9): the 2nd to 6th do.
  static const freeRelays = 1;

  /// The airtime floor counts at most this many relays: the probe's hop
  /// limit never goes above the LoRa hop limit Node Setup writes (3).
  static const maxRelayHops = 3;

  /// Everything this class stores (kept by "Erase all app data": the roles
  /// describe how the radios are configured, not recorded data).
  static const prefKeys = {
    relaysKey,
    remoteAdminNodeKey,
    baseNodePrefKey,
    mobileNodeKey,
    baseDeviceKey,
    mobileDeviceKey,
    basePresetKey,
    mobilePresetKey,
    baseRegionKey,
    mobileRegionKey,
    baseSlotKey,
    mobileSlotKey,
    baseTxPowerKey,
    mobileTxPowerKey,
    baseFrequencyKey,
    mobileFrequencyKey,
    baseBeaconKindKey,
    baseBeaconIntervalKey,
    baseBeaconSinceKey,
    baseRestartedKey,
  };

  /// When Radio Setup last restarted the base, or null.
  DateTime? get baseRestartedAt {
    final ms = _prefs.getInt(baseRestartedKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  final SharedPreferences _prefs;

  RadioRoles(this._prefs);

  static String _nodeKey(RadioRole r) =>
      r == RadioRole.base ? baseNodePrefKey : mobileNodeKey;
  static String _deviceKey(RadioRole r) =>
      r == RadioRole.base ? baseDeviceKey : mobileDeviceKey;

  static String _presetKey(RadioRole r) =>
      r == RadioRole.base ? basePresetKey : mobilePresetKey;
  static String _regionKey(RadioRole r) =>
      r == RadioRole.base ? baseRegionKey : mobileRegionKey;
  static String _slotKey(RadioRole r) =>
      r == RadioRole.base ? baseSlotKey : mobileSlotKey;
  static String _txPowerKey(RadioRole r) =>
      r == RadioRole.base ? baseTxPowerKey : mobileTxPowerKey;
  static String _frequencyKey(RadioRole r) =>
      r == RadioRole.base ? baseFrequencyKey : mobileFrequencyKey;

  int? nodeOf(RadioRole role) => _prefs.getInt(_nodeKey(role));

  /// Preset id / region Radio Setup last wrote to the radio in [role]
  /// (the base can't be read back once the phone is on the mobile).
  String? presetOf(RadioRole role) => _prefs.getString(_presetKey(role));
  String? regionOf(RadioRole role) => _prefs.getString(_regionKey(role));

  /// Frequency slot (1-based) / transmit power (dBm) the radio in [role]
  /// was left on by Radio Setup; null when unknown.
  int? slotOf(RadioRole role) => _prefs.getInt(_slotKey(role));
  int? txPowerOf(RadioRole role) => _prefs.getInt(_txPowerKey(role));

  /// The base's remembered TX power (dBm, 0 = Max), only when [baseNodeNum]
  /// is the node it was remembered for (the Radio Setup base); else null.
  static int? baseTxPowerIn(SharedPreferences prefs, int? baseNodeNum) {
    if (baseNodeNum == null || prefs.getInt(baseNodePrefKey) != baseNodeNum) {
      return null;
    }
    return prefs.getInt(baseTxPowerKey);
  }

  /// Forget the base's TX power (it was restored from a backup, so the
  /// app no longer knows what it runs at).
  Future<void> clearBaseTxPower() async {
    if (!_prefs.containsKey(baseTxPowerKey)) return;
    await _prefs.remove(baseTxPowerKey);
    notifyListeners();
  }

  /// Centre frequency (MHz) the radio in [role] was left on by Radio
  /// Setup; null when unknown.
  double? frequencyOf(RadioRole role) => _prefs.getDouble(_frequencyKey(role));

  /// Remember what Radio Setup just wrote to the radio in [role]. A null
  /// slot, power or frequency forgets the old one (it is no longer known).
  Future<void> recordSetup(
    RadioRole role, {
    required String presetId,
    required String region,
    int? frequencySlot,
    int? txPowerDbm,
    double? frequencyMHz,
  }) async {
    await _prefs.setString(_presetKey(role), presetId);
    await _prefs.setString(_regionKey(role), region);
    Future<void> setOrRemove(String key, int? v) =>
        v == null ? _prefs.remove(key) : _prefs.setInt(key, v);
    await setOrRemove(_slotKey(role), frequencySlot);
    await setOrRemove(_txPowerKey(role), txPowerDbm);
    if (frequencyMHz == null) {
      await _prefs.remove(_frequencyKey(role));
    } else {
      await _prefs.setDouble(_frequencyKey(role), frequencyMHz);
    }
    notifyListeners();
  }

  /// The beacon the base was last set up with, or null when unknown (set up
  /// before beacon kinds, or never).
  static ({BeaconKind kind, int intervalSec, DateTime? since})? beaconIn(
      SharedPreferences prefs) {
    final kind = prefs.getString(baseBeaconKindKey);
    if (kind == null) return null;
    // The beacon starts over whenever Radio Setup writes the base (it
    // reboots), so the later of its start and the last restart is shown.
    var since = prefs.getInt(baseBeaconSinceKey);
    final restarted = prefs.getInt(baseRestartedKey);
    if (since != null && restarted != null && restarted > since) {
      since = restarted;
    }
    return (
      kind: BeaconKind.fromDb(kind),
      intervalSec: prefs.getInt(baseBeaconIntervalKey) ?? 0,
      since: since == null ? null : DateTime.fromMillisecondsSinceEpoch(since),
    );
  }

  ({BeaconKind kind, int intervalSec, DateTime? since})? get baseBeacon =>
      beaconIn(_prefs);

  /// The mobile node the base accepts remote changes from, or null when no
  /// grant was made, or it was made for a radio that is no longer the
  /// mobile (the key is per radio, so a new mobile needs a new grant).
  int? get remoteAdminMobileNode {
    final granted = _prefs.getInt(remoteAdminNodeKey);
    if (granted == null) return null;
    final mobile = nodeOf(RadioRole.mobile);
    return mobile != null && mobile != granted ? null : granted;
  }

  /// The mobile node whose key the base holds, as recorded, even when the
  /// mobile has changed since (what a revoke or a put-back must remove).
  int? get remoteAdminGrantedNode => _prefs.getInt(remoteAdminNodeKey);

  /// Radio Setup just put [mobileNode]'s key in the base's admin list.
  Future<void> recordRemoteAdmin(int mobileNode) async {
    await _prefs.setInt(remoteAdminNodeKey, mobileNode);
    notifyListeners();
  }

  /// Forget the grant (the base was set up again without one, or put back
  /// the way it was).
  Future<void> clearRemoteAdmin() async {
    if (!_prefs.containsKey(remoteAdminNodeKey)) return;
    await _prefs.remove(remoteAdminNodeKey);
    notifyListeners();
  }

  /// The base was just restarted (Range Test's 8-hour clock starts over).
  Future<void> recordBaseRestart() async {
    await _prefs.setInt(
        baseRestartedKey, DateTime.now().millisecondsSinceEpoch);
    notifyListeners();
  }

  static final StreamController<({BeaconKind kind, int intervalSec})>
      _beaconChanges = StreamController.broadcast(sync: true);

  /// Every beacon [recordBeacon] remembers, from any instance (Radio Setup
  /// makes its own). A recording MeshCore session listens, so a new trace
  /// beacon interval takes effect at once.
  static Stream<({BeaconKind kind, int intervalSec})> get beaconChanges =>
      _beaconChanges.stream;

  /// Remember the beacon just written to the base. Writing restarts the
  /// radio (and the base may be a different radio than last time), so the
  /// beacon's start date is now (field, 2026-10-27: a new base showed the
  /// old base's date).
  Future<void> recordBeacon(BeaconConfig beacon) async {
    final kind = beacon.activeKind;
    final now = DateTime.now().millisecondsSinceEpoch;
    await _prefs.setString(baseBeaconKindKey, kind.dbValue);
    await _prefs.setInt(baseBeaconIntervalKey,
        kind == BeaconKind.none ? 0 : beacon.intervalSec);
    await _prefs.setInt(baseRestartedKey, now);
    if (kind == BeaconKind.none) {
      await _prefs.remove(baseBeaconSinceKey);
    } else {
      await _prefs.setInt(baseBeaconSinceKey, now);
    }
    notifyListeners();
    _beaconChanges.add((
      kind: kind,
      intervalSec: kind == BeaconKind.none ? 0 : beacon.intervalSec,
    ));
  }

  /// Why the two radios can't hear each other, judging from what Radio
  /// Setup wrote to each, or null when they match (or aren't both set up).
  /// Different presets or regions mean different modulation / frequency:
  /// the radios decode nothing from each other, which looks exactly like
  /// being out of range.
  String? setupMismatch() {
    final bp = presetOf(RadioRole.base), mp = presetOf(RadioRole.mobile);
    final br = regionOf(RadioRole.base), mr = regionOf(RadioRole.mobile);
    if (bp != null &&
        mp != null &&
        MeshCoreModulations.ladderId(bp) != MeshCoreModulations.ladderId(mp)) {
      return 'preset: base $bp, mobile $mp';
    }
    // MeshCore has no regions (the stored one is a community title, empty
    // on the test frequency): the modulation and frequency decide below.
    final meshcore = (bp ?? mp ?? '').startsWith('MC_');
    if (!meshcore && br != null && mr != null && br != mr) {
      return 'region: base $br, mobile $mr';
    }
    // Same preset and region normally means the same slot (both hash the
    // shared channel name); a different one is a radio set by hand.
    final bs = slotOf(RadioRole.base), ms = slotOf(RadioRole.mobile);
    if (bs != null && ms != null && bs != ms) {
      return 'frequency slot: base $bs, mobile $ms';
    }
    // Exact frequencies (MeshCore), compared to the kHz.
    final bf = frequencyOf(RadioRole.base), mf = frequencyOf(RadioRole.mobile);
    if (bf != null &&
        mf != null &&
        (bf * 1000).round() != (mf * 1000).round()) {
      return 'frequency: base ${formatFrequencyMHz(bf)} MHz, '
          'mobile ${formatFrequencyMHz(mf)} MHz';
    }
    return null;
  }

  String? deviceOf(RadioRole role) => _prefs.getString(_deviceKey(role));

  RadioRole? roleOfNode(int? nodeNum) {
    if (nodeNum == null) return null;
    for (final r in RadioRole.values) {
      if (nodeOf(r) == nodeNum) return r;
    }
    return null;
  }

  RadioRole? roleOfDevice(String? deviceId) {
    if (deviceId == null || deviceId.isEmpty) return null;
    for (final r in RadioRole.values) {
      if (deviceOf(r) == deviceId) return r;
    }
    return null;
  }

  /// Role of a connected (or last connected) radio.
  RadioRole? roleOf(MeshRadio radio) =>
      roleOfNode(radio.myNodeId) ?? roleOfDevice(radio.descriptor?.id);

  /// Record that this radio has [role]. If it held the other role, that is
  /// cleared (a radio can't be both).
  Future<void> assign(RadioRole role, {int? nodeNum, String? deviceId}) async {
    final other = role.other;
    // A relay becoming the base or mobile is no longer a relay.
    final list = relays;
    final kept = [
      for (final r in list)
        if (!(nodeNum != null && r.nodeNum == nodeNum) &&
            !(deviceId != null &&
                deviceId.isNotEmpty &&
                r.deviceId == deviceId))
          r,
    ];
    if (kept.length != list.length) await _saveRelays(kept);
    if (nodeNum != null) {
      if (nodeOf(other) == nodeNum) {
        await _prefs.remove(_nodeKey(other));
        if (other == RadioRole.base) await _prefs.remove(baseTxPowerKey);
      }
      // A different radio becoming the base holds no grant yet, and its
      // TX power is not known until it is set up.
      final before = nodeOf(role);
      if (role == RadioRole.base && before != null && before != nodeNum) {
        await _prefs.remove(remoteAdminNodeKey);
        await _prefs.remove(baseTxPowerKey);
      }
      await _prefs.setInt(_nodeKey(role), nodeNum);
    }
    if (deviceId != null && deviceId.isNotEmpty) {
      if (deviceOf(other) == deviceId) await _prefs.remove(_deviceKey(other));
      await _prefs.setString(_deviceKey(role), deviceId);
    }
    notifyListeners();
  }

  /// Forget that [nodeNum] is the base or mobile (its settings were put
  /// back the way they were), so the connect list and mismatch banner stop
  /// naming it.
  Future<void> clearNode(int nodeNum) async {
    final list = relays;
    if (list.any((r) => r.nodeNum == nodeNum)) {
      await _saveRelays([
        for (final r in list)
          if (r.nodeNum != nodeNum) r
      ]);
    }
    for (final r in RadioRole.values) {
      if (nodeOf(r) != nodeNum) continue;
      await _prefs.remove(_nodeKey(r));
      await _prefs.remove(_deviceKey(r));
      await _prefs.remove(_presetKey(r));
      await _prefs.remove(_regionKey(r));
      await _prefs.remove(_slotKey(r));
      await _prefs.remove(_txPowerKey(r));
      await _prefs.remove(_frequencyKey(r));
      if (r == RadioRole.base) {
        await _prefs.remove(baseBeaconKindKey);
        await _prefs.remove(baseBeaconIntervalKey);
        await _prefs.remove(baseBeaconSinceKey);
        await _prefs.remove(remoteAdminNodeKey);
      }
    }
    notifyListeners();
  }

  /// Bluetooth id → node number of the nodes this phone has connected to
  /// (newest last, at most [_maxKnownDevices]), so the connect list can say
  /// which node a row is ("!202a") whatever name Bluetooth shows for it.
  static const knownDevicesKey = 'known_node_devices_v1';
  static const _maxKnownDevices = 30;

  Map<String, int> get _knownDevices {
    final raw = _prefs.getString(knownDevicesKey);
    if (raw == null) return {};
    try {
      return {
        for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
          if (e.value is int) e.key: e.value as int,
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> _rememberDevice(String? deviceId, int? nodeNum) async {
    if (deviceId == null || deviceId.isEmpty || nodeNum == null) return;
    final known = _knownDevices;
    if (known[deviceId] == nodeNum && known.keys.last == deviceId) return;
    known
      ..remove(deviceId)
      ..[deviceId] = nodeNum;
    while (known.length > _maxKnownDevices) {
      known.remove(known.keys.first);
    }
    await _prefs.setString(knownDevicesKey, jsonEncode(known));
  }

  /// The node number behind a Bluetooth id: the base, the mobile, a relay,
  /// or any node connected before. Null for a node never connected.
  int? nodeOfDevice(String? deviceId) {
    if (deviceId == null || deviceId.isEmpty) return null;
    final role = roleOfDevice(deviceId);
    if (role != null && nodeOf(role) != null) return nodeOf(role);
    return relayOfDevice(deviceId)?.nodeNum ?? _knownDevices[deviceId];
  }

  /// After connecting: if the radio's node number has a role, remember its
  /// Bluetooth id too (radios set up before ids were stored, or iOS handing
  /// out a new id).
  Future<void> learn(MeshRadio radio) async {
    final id = radio.descriptor?.id;
    await _rememberDevice(id, radio.myNodeId);
    final relay = relayOfNode(radio.myNodeId);
    if (relay != null) {
      if (id != null && id.isNotEmpty && relay.deviceId != id) {
        await putRelay(relay.copyWith(deviceId: id));
      }
      return;
    }
    final role = roleOfNode(radio.myNodeId);
    if (role == null || id == null || deviceOf(role) == id) return;
    await assign(role, deviceId: id);
  }

  // ─── Relays (test mesh) ───────────────────────────────────────────

  /// The relay nodes in [prefs], in the order they were added.
  static List<RelayNode> relaysIn(SharedPreferences prefs) {
    final raw = prefs.getString(relaysKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return [
        for (final j in list)
          if (RelayNode.fromJson(j) case final r?) r,
      ];
    } catch (_) {
      return const [];
    }
  }

  /// The relay nodes of the test mesh, in the order they were added.
  List<RelayNode> get relays => relaysIn(_prefs);

  /// How many relays the airtime floor and the probe's hop limit count
  /// (at most [maxRelayHops]).
  static int relayHopsIn(SharedPreferences prefs) {
    final n = relaysIn(prefs).length;
    return n > maxRelayHops ? maxRelayHops : n;
  }

  /// The hop limit a test node's own packets (base beacon, NodeInfo,
  /// position) are sent with: one hop per relay of the test mesh (at most
  /// [maxRelayHops]), 1 without relays. Pings set their own per packet;
  /// replies follow the request's hops (firmware
  /// `getHopLimitForResponse`). Was the firmware default 3 until
  /// 2026-11-26 (Meshtastic LLC's airtime request): on a frequency the
  /// public mesh shares, its nodes relay what they can't decrypt.
  static int testHopLimitIn(SharedPreferences prefs) {
    final n = relayHopsIn(prefs);
    return n < 1 ? 1 : n;
  }

  int get testHopLimit => testHopLimitIn(_prefs);

  RelayNode? relayOfNode(int? nodeNum) {
    if (nodeNum == null) return null;
    for (final r in relays) {
      if (r.nodeNum == nodeNum) return r;
    }
    return null;
  }

  RelayNode? relayOfDevice(String? deviceId) {
    if (deviceId == null || deviceId.isEmpty) return null;
    for (final r in relays) {
      if (r.deviceId == deviceId) return r;
    }
    return null;
  }

  /// The relay a connected (or last connected) radio is, if any.
  RelayNode? relayOf(MeshRadio radio) =>
      relayOfNode(radio.myNodeId) ?? relayOfDevice(radio.descriptor?.id);

  /// Whether another relay can be added at all ([maxRelays]).
  bool get canAddRelay => relays.length < maxRelays;

  /// Adding the next relay needs Pro: one relay is free (requirements §9).
  /// Setting up an existing relay again never does.
  bool nextRelayNeedsPro() => relays.length >= freeRelays;

  /// The lowest relay number not in use (1 to [maxRelays]), for naming.
  int get nextRelayIndex {
    final used = {for (final r in relays) r.index};
    for (var i = 1; i <= maxRelays; i++) {
      if (!used.contains(i)) return i;
    }
    return maxRelays + 1;
  }

  /// Remember [relay] (a new one, or one set up again: matched by node
  /// number). A node that was the base or the mobile stops being it. Throws
  /// a [StateError] when [maxRelays] are recorded already.
  Future<void> putRelay(RelayNode relay) async {
    final list = relays;
    final at = list.indexWhere((r) => r.nodeNum == relay.nodeNum);
    if (at < 0 && list.length >= maxRelays) {
      throw StateError('A test mesh has at most $maxRelays relay nodes. '
          'Remove one first.');
    }
    final next = [...list];
    if (at < 0) {
      next.add(relay);
    } else {
      next[at] = relay;
    }
    // One node, one role: drop the same Bluetooth id from other relays.
    final id = relay.deviceId;
    if (id != null && id.isNotEmpty) {
      next.removeWhere((r) => r.nodeNum != relay.nodeNum && r.deviceId == id);
    }
    for (final role in RadioRole.values) {
      if (nodeOf(role) == relay.nodeNum) {
        await _prefs.remove(_nodeKey(role));
        await _prefs.remove(_deviceKey(role));
      } else if (id != null && id.isNotEmpty && deviceOf(role) == id) {
        await _prefs.remove(_deviceKey(role));
      }
    }
    await _saveRelays(next);
    notifyListeners();
  }

  /// Forget the relay [nodeNum] (its settings stay as they are; see the
  /// test mesh put-back checklist for restoring them).
  Future<void> removeRelay(int nodeNum) async {
    final list = relays;
    if (!list.any((r) => r.nodeNum == nodeNum)) return;
    await _saveRelays([
      for (final r in list)
        if (r.nodeNum != nodeNum) r
    ]);
    notifyListeners();
  }

  /// Remember where relay [nodeNum] is (its own GPS, or a pin).
  Future<void> setRelayPosition(int nodeNum,
      {required double lat,
      required double lon,
      required RelayPositionSource source,
      DateTime? at}) async {
    final relay = relayOfNode(nodeNum);
    if (relay == null) return;
    await putRelay(relay.copyWith(
        lat: lat,
        lon: lon,
        positionSource: source,
        positionAt: at ?? DateTime.now()));
  }

  Future<void> _saveRelays(List<RelayNode> list) => list.isEmpty
      ? _prefs.remove(relaysKey)
      : _prefs.setString(
          relaysKey, jsonEncode([for (final r in list) r.toJson()]));
}
