// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/database/app_database.dart';
import '../data/database/network_queries.dart';
import '../data/radio/mesh_radio.dart';
import 'diag_log.dart';
import 'gps_service.dart';
import 'network/network_trace_runner.dart';
import 'network/survey_quiet.dart';
import 'network/network_types.dart';
import 'network_track_recorder.dart';
import 'out_of_range_monitor.dart';
import 'packet_processor.dart';
import 'range_test_detector.dart';

/// A second node of the *other* protocol, connected next to the phone's
/// main node so one Survey drive records both meshes (field test
/// 2026-11-26: a phone on Meshtastic and a Wi-Fi iPad on MeshCore, and the
/// iPad lost its position half way).
///
/// It listens; the one thing it sends is the drive's automatic trace
/// routes when it is the Meshtastic node of the two (the same setting and
/// limits as on a main node; a MeshCore node sends nothing). It records only while the main node records a Survey
/// ([SessionMode.network]): its own session on the same map, with the
/// second node's protocol and radio settings, written by its own
/// [PacketProcessor], [NetworkTrackRecorder] and [NetworkTraceRunner] from
/// the phone's GPS. Link
/// tests, Node Setup and everything else stay on the main node.
class SecondNode extends ChangeNotifier {
  /// The second node's recording session while the app runs or was killed
  /// (ended or resumed at the next start).
  static const sessionPrefKey = 'second_node_session_id';

  /// `id|protocol|name` of the node to reconnect to at the next start.
  static const nodePrefKey = 'second_node_v1';

  final AppDatabase _db;
  final GpsService _gps;
  final MeshRadio _primary;
  final MeshRadio Function(RadioProtocol) _factory;
  final SharedPreferences _prefs;
  final RangeTestDetector _rangeTestDetector;
  final OutOfRangeMonitor _outOfRangeMonitor;
  final Session? Function() _activeSession;
  final bool _demo;
  final NetworkTraceRunner Function(
      MeshRadio radio, Stream<NetReception> receptions)? _traceRunner;

  SecondNode({
    required AppDatabase db,
    required GpsService gps,
    required MeshRadio primary,
    required MeshRadio Function(RadioProtocol) factory,
    required SharedPreferences prefs,
    required RangeTestDetector rangeTestDetector,
    required OutOfRangeMonitor outOfRangeMonitor,
    required Stream<Session?> sessions,
    required Session? Function() activeSession,
    bool demo = false,
    NetworkTraceRunner Function(
            MeshRadio radio, Stream<NetReception> receptions)?
        traceRunner,
  })  : _db = db,
        _traceRunner = traceRunner,
        _gps = gps,
        _primary = primary,
        _factory = factory,
        _prefs = prefs,
        _rangeTestDetector = rangeTestDetector,
        _outOfRangeMonitor = outOfRangeMonitor,
        _activeSession = activeSession,
        _demo = demo {
    _sessionSub = sessions.listen((_) => _sync());
  }

  StreamSubscription<Session?>? _sessionSub;
  StreamSubscription<RadioConnectionState>? _stateSub;
  StreamSubscription<dynamic>? _countSub;

  MeshRadio? _radio;

  /// The second node's radio, or null when none is connected or wanted.
  MeshRadio? get radio => _radio;

  RadioConnectionState get state =>
      _radio?.state ?? RadioConnectionState.disconnected;

  bool get isReady => state == RadioConnectionState.ready;

  /// A node was picked (it may still be connecting or reconnecting).
  bool get wanted => _radio != null;

  String get name => _radio?.displayName ?? _descriptor?.name ?? '';
  RadioProtocol? get protocol => _radio?.protocol;

  RadioDescriptor? _descriptor;

  /// Why the last [connect] failed, in the user's words.
  String? error;

  PacketProcessor? _processor;
  NetworkTrackRecorder? _track;
  Session? _session;
  NetworkTraceRunner? _traces;

  /// What the second node sends while it records: requests to the nodes in
  /// direct range when it is the Meshtastic one (zero-hop broadcast trace
  /// route), to nearby repeaters when it is the MeshCore one (same settings and limits as a
  /// main node of that protocol); null when it doesn't record.
  NetworkTraceRunner? get traces => _traces;

  /// A second node that will ask nearby nodes during the drive (zero-hop
  /// broadcast trace route): wanted, and the Meshtastic one of the two.
  bool get willTrace =>
      wanted &&
      _traceRunner != null &&
      (protocol ?? wantedProtocol) == RadioProtocol.meshtastic;

  /// A second node that will ask nearby repeaters during the drive: wanted,
  /// and the MeshCore one of the two.
  bool get willAskRepeaters =>
      wanted &&
      _traceRunner != null &&
      (protocol ?? wantedProtocol) == RadioProtocol.meshcore;

  /// The second node's session while it records.
  Session? get session => _session;
  bool get recording => _session != null;

  int _packets = 0;

  /// Packets stored from the second node in this recording.
  int get packets => _packets;

  /// The protocol a second node must speak: the one the main node doesn't.
  RadioProtocol get wantedProtocol =>
      _primary.protocol == RadioProtocol.meshtastic
          ? RadioProtocol.meshcore
          : RadioProtocol.meshtastic;

  /// Why [d] can't be the second node, or null when it can.
  String? whyNot(RadioDescriptor d) {
    if (_demo) return 'Demo mode uses its own node';
    if (_primary.descriptor?.id == d.id) {
      return 'That is your main node';
    }
    if (d.protocol == _primary.protocol) {
      return 'Your main node is already a ${_label(d.protocol)} node. The '
          'second node must be a ${_label(wantedProtocol)} one.';
    }
    return null;
  }

  static String _label(RadioProtocol p) =>
      p == RadioProtocol.meshcore ? 'MeshCore' : 'Meshtastic';

  /// Connect [d] as the second node (replacing the one before). Throws
  /// [StateError] with [whyNot], or what the link said.
  Future<void> connect(RadioDescriptor d) async {
    final why = whyNot(d);
    if (why != null) throw StateError(why);
    await disconnect();
    error = null;
    _descriptor = d;
    final radio = _factory(d.protocol);
    _radio = radio;
    _stateSub = radio.connectionState.listen((s) {
      notifyListeners();
      _sync();
    });
    await _prefs.setString(nodePrefKey, '${d.id}|${d.protocol.name}|${d.name}');
    DiagLog.instance.log('second', 'connecting ${d.protocol.name} ${d.name}');
    notifyListeners();
    try {
      await radio.connect(d);
    } catch (e) {
      error = 'Could not connect to ${d.name}.';
      DiagLog.instance.log('second', 'connect failed: $e');
      // Still wanted: the radio keeps retrying by itself when it had been
      // ready once; a node that never connected is let go.
      if (!radio.isReady && identical(_radio, radio)) {
        await _drop(forget: false);
      }
      notifyListeners();
      rethrow;
    }
    notifyListeners();
    await _sync();
  }

  /// Let the second node go (its recording ends with it).
  Future<void> disconnect() => _drop(forget: true);

  Future<void> _drop({required bool forget}) async {
    final radio = _radio;
    await _stopRecording();
    await _stateSub?.cancel();
    _stateSub = null;
    _radio = null;
    if (forget) {
      _descriptor = null;
      await _prefs.remove(nodePrefKey);
    }
    if (radio != null) {
      try {
        await radio.disconnect();
      } catch (e) {
        print('SecondNode: disconnect: $e');
      }
      await radio.dispose();
      DiagLog.instance.log('second', 'disconnected');
    }
    notifyListeners();
  }

  StreamSubscription<RadioConnectionState>? _restoreSub;

  /// At app start: end a recording the app was killed in (unless the main
  /// Survey is being resumed too, then [_sync] picks it up), and from now
  /// on reconnect to the remembered node whenever the main node is ready
  /// and no second node is connected (the main node's protocol is only
  /// known then).
  Future<void> restore() async {
    if (_demo) return;
    await _sync();
    _restoreSub ??= _primary.connectionState.listen((s) {
      if (s != RadioConnectionState.ready || _radio != null) return;
      final d = _remembered();
      if (d == null || whyNot(d) != null) return;
      unawaited(connect(d).catchError((Object _) {}));
    });
  }

  RadioDescriptor? _remembered() {
    final parts = (_prefs.getString(nodePrefKey) ?? '').split('|');
    if (parts.length < 3) return null;
    final protocol =
        RadioProtocol.values.where((p) => p.name == parts[1]).firstOrNull;
    if (protocol == null) return null;
    return RadioDescriptor(
        id: parts[0], protocol: protocol, name: parts.sublist(2).join('|'));
  }

  Future<void> _endOrphan() async {
    final id = _prefs.getInt(sessionPrefKey);
    if (id == null || _session?.id == id) return;
    await _prefs.remove(sessionPrefKey);
    final s = await _db.getSessionById(id);
    if (s != null && s.isActive) await _db.endSession(id);
  }

  Future<void> _syncing = Future.value();

  /// Record exactly while the main node records a Survey and the second
  /// node is ready (a link drop mid-drive is a link gap, not an end).
  Future<void> _sync() {
    return _syncing = _syncing.then((_) => _syncNow()).catchError((Object e) {
      print('SecondNode: $e');
    });
  }

  Future<void> _syncNow() async {
    final main = _activeSession();
    final radio = _radio;
    final wantOn = main != null && main.isNetwork && radio != null;
    if (!wantOn) {
      await _stopRecording();
      if (main == null || !main.isNetwork) await _endOrphan();
      return;
    }
    if (_session != null) {
      if (_session!.coverageMapId == main.coverageMapId) return;
      await _stopRecording();
    }
    if (!radio.isReady) return;
    await _startRecording(main, radio);
  }

  Future<void> _startRecording(Session main, MeshRadio radio) async {
    // The app was killed mid-drive and both recordings resume.
    Session? session;
    final old = _prefs.getInt(sessionPrefKey);
    if (old != null) {
      final s = await _db.getSessionById(old);
      if (s != null &&
          s.isActive &&
          s.coverageMapId == main.coverageMapId &&
          s.protocol == radio.protocol.name) {
        session = s;
      } else {
        await _endOrphan();
      }
    }
    if (session == null) {
      final id = await _db.createSession(
        coverageMapId: main.coverageMapId,
        name: main.name,
        mode: SessionMode.network,
        loraPreset: radio.currentPreset?.id ?? '',
        radioSettings: radio.radioSettings,
        protocol: radio.protocol.name,
        channelName: radio.primaryChannelName,
        // Unused since 1.2.0 (everything is free); true so an older app
      // version reading this data shows all of it.
      recordedWithPro: true,
      );
      session = await _db.getSessionById(id);
      if (session == null) return;
      await _prefs.setInt(sessionPrefKey, id);
    }
    _session = session;
    _packets = 0;
    final processor = PacketProcessor(
      db: _db,
      radio: radio,
      gps: _gps,
      rangeTestDetector: _rangeTestDetector,
      outOfRangeMonitor: _outOfRangeMonitor,
    )
      // Before it listens: a network session never touches the detector or
      // the monitor, which belong to the main node.
      ..networkSession = true
      ..activeSessionId = session.id;
    _processor = processor;
    _countSub = processor.networkReceptions.listen((_) {
      _packets++;
      notifyListeners();
    });
    processor.start();
    final track = NetworkTrackRecorder(
        db: _db, positions: _gps.positionStream, radio: radio);
    _track = track;
    await track.start(session.id);
    if (_traceRunner != null) {
      final traces = _traceRunner(radio, processor.networkReceptions)
        ..addListener(notifyListeners);
      _traces = traces;
      await traces.start(session);
    }
    unawaited(SurveyQuiet.silence(_prefs, radio));
    DiagLog.instance.log(
        'second',
        'recording #${session.id} map ${session.coverageMapId} '
            '${radio.protocol.name}');
    notifyListeners();
  }

  Future<void> _stopRecording() async {
    final session = _session;
    if (session == null) return;
    _session = null;
    final radio = _radio;
    if (radio != null) unawaited(SurveyQuiet.restore(_prefs, radio));
    await _countSub?.cancel();
    _countSub = null;
    await _track?.stop();
    _track = null;
    final traces = _traces;
    _traces = null;
    if (traces != null) {
      traces.removeListener(notifyListeners);
      await traces.stop(notify: false);
      traces.dispose();
    }
    final processor = _processor;
    _processor = null;
    if (processor != null) {
      processor.activeSessionId = null;
      await processor.flushLastHeard();
      processor.dispose();
    }
    await _db.endSession(session.id);
    await _prefs.remove(sessionPrefKey);
    DiagLog.instance.log('second', 'recording #${session.id} ended');
    notifyListeners();
  }

  @override
  void dispose() {
    _sessionSub?.cancel();
    _restoreSub?.cancel();
    _stateSub?.cancel();
    _countSub?.cancel();
    unawaited(_track?.stop());
    _traces?.removeListener(notifyListeners);
    _traces?.dispose();
    _processor?.dispose();
    final radio = _radio;
    _radio = null;
    if (radio != null) unawaited(radio.dispose());
    super.dispose();
  }
}
