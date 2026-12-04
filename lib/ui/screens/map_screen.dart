// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart' show Position;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../data/database/app_database.dart';
import '../../data/radio/mesh_radio.dart';
import '../../demo/demo_mode.dart';
import '../../models/processed_signal_event.dart';
import '../../providers.dart';
import '../../services/range_test_detector.dart';
import '../../services/active_probe_service.dart';
import '../../utils/constants.dart';
import '../../utils/link_margin.dart';
import '../../utils/signal_color_mapper.dart';
import '../layout/window_class.dart';
import '../live/live.dart';
import '../live/shell/live_bottom_dock.dart';
import '../live/shell/live_layers.dart';
import '../live/shell/live_shell_state.dart';
import '../panel/panel.dart';
import '../panel_screens/live/live_chrome.dart';
import '../widgets/base_map_layers.dart';
import '../widgets/network/network_live.dart';
import '../widgets/network/network_map_layers.dart' show NetworkFilterChip;
import '../widgets/network/network_providers.dart'
    show networkFilterProvider, networkNodeLabel;
import '../widgets/beacon_status.dart';
import '../widgets/get_started_card.dart';
import '../widgets/range_test_dialog.dart';
import '../widgets/session_panel.dart';
import '../widgets/test_mesh_live_controls.dart';
import '../../services/link_asymmetry.dart' show roundTripReadout;
import '../widgets/out_back_readout.dart' show outBackText;

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final MapController _mapController = MapController();
  static const _maxDots = 5000;
  final List<CircleMarker> _signalDots = [];

  /// A relayed (hop count > 0) dot has been drawn: the legend explains the
  /// small dots only then.
  bool _hasRelayedDot = false;
  bool _centeredOnGps = false;

  /// The session panel docked beside the map ([WindowClass.sidePanel]
  /// windows only; a phone gets the bottom sheet).
  bool _panelDocked = false;

  /// The section the docked details open at (the demo's `charts`).
  LiveDetailsFocus? _dockFocus;

  /// Keeps the map (camera, dots, timers) when the panel docks or undocks
  /// and the map moves into or out of the row beside it.
  final _mapKey = GlobalKey(debugLabel: 'live-map');
  int? _dotsSessionId;
  bool _demoPanelShown = false;

  /// Where the phone is (blue dot) and whether the map follows it.
  Position? _myPos;
  bool _follow = true;
  StreamSubscription<Position>? _posSub;

  /// While recording, following resumes this long after the last touch: in
  /// a moving car a brushed or bumped screen shouldn't lose the map.
  static const _resumeFollowAfter = Duration(seconds: 15);
  Timer? _resumeFollow;

  /// Map orientation. North up by default; a two-finger twist rotates the
  /// map freely and the compass button puts north back. "Heading up" turns
  /// the map with the phone's compass instead (tester feedback, 2026-11-01)
  /// and goes with following: it is wanted (remembered) while the user has
  /// it on, and active only while the map also follows the phone. A pan
  /// suspends it with follow and it comes back with follow; a twist turns it
  /// off, since the user took the rotation over (Apple Maps behaviour).
  bool _headingWanted = false;
  bool get _headingActive => _headingSub != null;
  double _rotation = 0; // the camera's current rotation, degrees
  StreamSubscription<double?>? _headingSub;
  StreamSubscription<MapEvent>? _mapEvents;

  @override
  void initState() {
    super.initState();
    // Centre on the first GPS fix (or the last known one).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSessionDots(ref.read(sessionManagerProvider).activeSession);
      _mapEvents = _mapController.mapEventStream.listen((e) {
        final r = e.camera.rotation;
        if ((r - _rotation).abs() > 0.5 && mounted) {
          setState(() => _rotation = r);
        }
        // A twist by the user (not our own compass rotate) takes the
        // rotation over: heading up goes off and the map stays as turned.
        if (e is MapEventRotate &&
            _headingWanted &&
            e.source != MapEventSource.mapController &&
            e.source != MapEventSource.fitCamera) {
          _setHeadingWanted(false, keepRotation: true);
          _announce('Heading up off');
        }
      });
      if (DemoMode.enabled) return; // demo frames the recorded walk instead
      if (ref
              .read(sharedPreferencesProvider)
              .getBool(AppConstants.prefMapHeadingUp) ==
          true) {
        _setHeadingWanted(true);
      }
      final gps = ref.read(gpsServiceProvider);
      final pos = gps.lastPosition;
      if (pos != null) {
        _myPos = pos;
        _centerOn(pos.latitude, pos.longitude);
      }
      _posSub = gps.positionStream.listen((p) {
        if (!mounted) return;
        setState(() => _myPos = p);
        _centerOn(p.latitude, p.longitude);
        // Keep the phone in view while recording, unless the user panned.
        if (_follow && _centeredOnGps) {
          _mapController.move(
              LatLng(p.latitude, p.longitude), _mapController.camera.zoom);
        }
      }, onError: (_) {});
    });
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _resumeFollow?.cancel();
    _headingSub?.cancel();
    _mapEvents?.cancel();
    super.dispose();
  }

  /// The user moved a map: it stops following them (and pauses heading
  /// up) until they tap the locate button, or (while recording) until
  /// they leave the map alone for a while.
  void _userMovedMap() {
    _setFollow(false);
    _resumeFollow?.cancel();
    if (ref.read(sessionManagerProvider).activeSession != null) {
      _resumeFollow = Timer(_resumeFollowAfter, () {
        if (!mounted || _follow) return;
        _setFollow(true);
        final p = _myPos;
        if (p != null) {
          _mapController.move(
              LatLng(p.latitude, p.longitude), _mapController.camera.zoom);
        }
      });
    }
  }

  /// Turn heading-up on or off. On: the map follows the phone again and
  /// turns with the compass. Off: north goes back up, unless the user just
  /// twisted the map themselves ([keepRotation]).
  void _setHeadingWanted(bool on, {bool keepRotation = false}) {
    if (mounted) setState(() => _headingWanted = on);
    ref
        .read(sharedPreferencesProvider)
        .setBool(AppConstants.prefMapHeadingUp, on);
    if (on) {
      _recenter(); // following is part of heading up
    } else {
      _syncHeading();
      if (!keepRotation) _mapController.rotate(0);
    }
  }

  /// Following the phone on or off; heading up is active only while both
  /// it and following are on.
  void _setFollow(bool on) {
    if (mounted && _follow != on) setState(() => _follow = on);
    _syncHeading();
  }

  /// Subscribe to the compass while heading up is wanted and the map
  /// follows the phone; let go otherwise (the map stays as it is turned).
  void _syncHeading() {
    final want = _headingWanted && _follow && mounted;
    if (want == _headingActive) return;
    if (!want) {
      _headingSub?.cancel();
      _headingSub = null;
      if (mounted) setState(() {});
      return;
    }
    _headingSub = ref.read(headingSourceProvider).headings.listen((h) {
      if (h == null || !mounted || !_headingActive) return;
      // Map rotation is counter-clockwise degrees; facing east (90) means
      // turning the map -90 so east is up. Skip sub-degree jitter.
      final target = -h;
      var delta = (target - _mapController.camera.rotation) % 360;
      if (delta > 180) delta -= 360;
      if (delta.abs() < 1) return;
      _mapController.rotate(target);
    }, onError: (_) {});
    if (mounted) setState(() {});
  }

  /// The compass button: heading up → north up; rotated → north up;
  /// north up → heading up (and following). Each change of mode says so
  /// once: the same button means two things, and only trying it shows
  /// which (new-user walkthrough 2026-11-08).
  void _onCompassTap() {
    if (_headingActive) {
      _setHeadingWanted(false);
      _announce('North up');
    } else if (_rotation.abs() > 0.5) {
      if (_headingWanted) {
        _setHeadingWanted(false);
      } else {
        _mapController.rotate(0);
      }
      _announce('North up');
    } else {
      // Also a paused heading up at north (after a pan): it resumes.
      _setHeadingWanted(true);
      _announce('Heading up: the map turns with you');
    }
  }

  /// A short floating note for an orientation change, replacing any
  /// earlier one so quick taps never queue up.
  void _announce(String text) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        key: const ValueKey('compass-mode'),
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1500),
      ));
  }

  /// Heading up is on but the map stopped turning with the compass (the
  /// user panned): it comes back with following.
  bool get _headingPaused => _headingWanted && !_headingActive;

  String get _compassTooltip => _headingActive
      ? 'Heading up · tap for north up'
      : _headingPaused
          ? (_rotation.abs() > 0.5
              ? 'Heading up paused · center on me to resume, or tap for '
                  'north up'
              : 'Heading up paused · tap to resume')
          : _rotation.abs() > 0.5
              ? 'Tap for north up'
              : 'North up · tap to follow and turn with you';

  /// The Live colour key: on by default (never set = on), off only when
  /// the user turned it off in Settings → Display.
  bool get _legendOn =>
      ref.watch(showSignalLegendProvider) ||
      ref
              .read(sharedPreferencesProvider)
              .getBool(AppConstants.prefShowSignalLegend) ==
          null;

  /// "You are here" dot (the theme's cyan) with its accuracy ring.
  List<CircleMarker> get _myLocation {
    final p = _myPos;
    if (p == null) return const [];
    final here = LatLng(p.latitude, p.longitude);
    final hereColor = Theme.of(context).colorScheme.secondary;
    return [
      if (p.accuracy > 0)
        CircleMarker(
          point: here,
          radius: p.accuracy,
          useRadiusInMeter: true,
          color: hereColor.withValues(alpha: 0.15),
          borderColor: hereColor.withValues(alpha: 0.4),
          borderStrokeWidth: 1,
        ),
      CircleMarker(
        point: here,
        radius: 7,
        color: hereColor,
        borderColor: Colors.white,
        borderStrokeWidth: 2.5,
      ),
    ];
  }

  void _recenter() {
    _resumeFollow?.cancel();
    final p = _myPos;
    _setFollow(true);
    if (p != null) {
      _mapController.move(LatLng(p.latitude, p.longitude),
          math.max(_mapController.camera.zoom, AppConstants.defaultMapZoom));
    }
  }

  void _centerOn(double lat, double lon) {
    if (_centeredOnGps || !mounted) return;
    _centeredOnGps = true;
    _mapController.move(LatLng(lat, lon), AppConstants.defaultMapZoom);
  }

  /// The link margin scale of the recording's preset (else the node's),
  /// the one the readouts use ([liveMarginScale]).
  MarginScale get _marginScale => liveMarginScale(
      ref.read(sessionManagerProvider).activeSession,
      ref.read(meshRadioProvider));

  /// A dot for a received packet, coloured by the chosen metric.
  CircleMarker _dot(double lat, double lon, double? snr, int? rssi, int hops) {
    if (hops > 0) _hasRelayedDot = true;
    final metric = ref
            .read(sharedPreferencesProvider)
            .getString(AppConstants.prefColorMetric) ??
        'snr';
    final Color color;
    if (metric == 'rssi' && rssi != null) {
      color = SignalColorMapper.fromRssi(rssi);
    } else if (_marginScale.marginDb(snr: snr, rssi: rssi) case final m?) {
      color = SignalColorMapper.fromMargin(m);
    } else {
      color = SignalColorMapper.noData;
    }
    return CircleMarker(
      point: LatLng(lat, lon),
      radius: hops == 0 ? 7 : 4, // relayed packets drawn smaller
      color: color.withValues(alpha: 0.85),
      borderColor: Colors.black54,
      borderStrokeWidth: 1,
    );
  }

  void _addPingDot(PingSample s) {
    if (!s.hasGps) return;
    if (s.status != AckStatus.received && s.status != AckStatus.implicit) {
      return;
    }
    // A base logger's answer has both legs: the dot takes the weaker one
    // (test mesh requirements §6).
    var (snr, rssi) = (s.snr, s.rssi);
    if (s.twoWay) {
      final scale = _marginScale;
      final back = scale.marginDb(snr: s.snr, rssi: s.rssi);
      final out = scale.marginDb(snr: s.uplinkSnr, rssi: s.uplinkRssi);
      if (out != null && (back == null || out < back)) {
        (snr, rssi) = (s.uplinkSnr, s.uplinkRssi);
      }
    }
    if (snr == null && rssi == null) return;
    setState(() {
      _signalDots.add(_dot(s.latitude!, s.longitude!, snr, rssi, s.hops));
      if (_signalDots.length > _maxDots) _signalDots.removeAt(0);
      _pingTaps.add((LatLng(s.latitude!, s.longitude!), s));
      if (_pingTaps.length > _maxDots) _pingTaps.removeAt(0);
    });
  }

  /// This session's live ping dots, for their tap readout.
  final List<(LatLng, PingSample)> _pingTaps = [];

  /// Tap near a live ping dot: its outcome, and with a base logger both
  /// legs ("Out −3.0 dB 1 hop via Solar · Back 6.0 dB direct").
  void _showPingAt(Offset? at) {
    if (at == null || _pingTaps.isEmpty) return;
    final camera = _mapController.camera;
    PingSample? best;
    var bestD = 24.0;
    for (final (point, sample) in _pingTaps) {
      final d = (camera.latLngToScreenOffset(point) - at).distance;
      if (d < bestD) {
        bestD = d;
        best = sample;
      }
    }
    if (best == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        key: const ValueKey('ping-readout'),
        content: Text(livePingReadout(best, ref.read(meshRadioProvider))),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ));
  }

  void _addDot(ProcessedSignalEvent event) {
    if (!event.hasGps) return;
    setState(() {
      _signalDots.add(_dot(event.latitude!, event.longitude!, event.rxSnr,
          event.rxRssi, event.hopCount));
      if (_signalDots.length > _maxDots) _signalDots.removeAt(0);
    });
  }

  /// Show what the active session has already recorded (e.g. after the
  /// app was restarted mid-session).
  Future<void> _loadSessionDots(Session? session) async {
    if (session == null || session.id == _dotsSessionId) return;
    final hadDots = _dotsSessionId != null || _signalDots.isNotEmpty;
    _pingTaps.clear();
    _dotsSessionId = session.id;
    // A new session starts with a clean map: the last drive's dots live on
    // its coverage map, not here (feedback 2026-10-28).
    if (hadDots) {
      setState(() {
        _signalDots.clear();
        _hasRelayedDot = false;
      });
    }
    final events =
        await ref.read(databaseProvider).getEventsForSession(session.id);
    if (!mounted) return;
    final dots = [
      for (final e in events)
        if (e.direction != PacketDirection.tx &&
            e.rxLat != null &&
            e.rxLon != null &&
            (e.rxSnr != null || e.rxRssi != null))
          _dot(e.rxLat!, e.rxLon!, e.rxSnr, e.rxRssi, e.hopCount),
    ];
    if (dots.isEmpty) return;
    setState(() => _signalDots.insertAll(0, dots));

    if (DemoMode.enabled) {
      _centeredOnGps = true;
      _mapController.fitCamera(CameraFit.coordinates(
        coordinates: [for (final d in dots) d.point],
        // Clear of the mode line at the top and the dock at the bottom.
        padding: const EdgeInsets.fromLTRB(40, 150, 40, 240),
      ));
      if (DemoMode.screen == 'session' && !_demoPanelShown) {
        _demoPanelShown = true;
        _showSessionPanel(context);
      } else if (DemoMode.screen == 'charts' && !_demoPanelShown) {
        // The charts are a section of the details now: open at it.
        _demoPanelShown = true;
        _showDetails(context, focus: LiveDetailsFocus.signal);
      }
    }
  }

  /// Redraw [sessionId]'s dots from the database (after a trim).
  Future<void> _reloadDots(int sessionId) async {
    final session = await ref.read(databaseProvider).getSessionById(sessionId);
    if (!mounted || session == null) return;
    // Forget the session so it loads again (clearing the old dots).
    _dotsSessionId = null;
    await _loadSessionDots(session);
  }

  Future<void> _promptRangeTest(RangeTestPrompt prompt) async {
    final detector = ref.read(rangeTestDetectorProvider);
    final node = ref.read(meshRadioProvider).nodes[prompt.meshNodeId]?.longName;
    await showDialog<void>(
      context: context,
      builder: (context) => RangeTestDialog(
        prompt: RangeTestPrompt(meshNodeId: prompt.meshNodeId, nodeName: node),
        onResult: (ok) => detector.setConfirmation(prompt.meshNodeId, ok),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final linkState = ref.watch(meshLinkStateProvider).valueOrNull ??
        RadioConnectionState.disconnected;
    final linkReady = linkState == RadioConnectionState.ready;
    final onBase = baseBeaconBannerShows(
        ref.watch(radioRolesProvider), ref.watch(meshRadioProvider), linkReady);
    ref.listen(liveSignalProvider, (_, next) {
      final event = next.valueOrNull;
      if (event != null) _addDot(event);
    });
    // A ping reply is a signal sample too (base → you), and on a walk it
    // is most of them: beacons come once a minute, pings every few
    // seconds (feedback 2026-10-28: "base responding but no dots").
    ref.listen(pingSampleProvider, (_, next) {
      final s = next.valueOrNull;
      if (s != null) _addPingDot(s);
    });
    ref.listen(activeSessionProvider, (_, next) {
      _loadSessionDots(next.valueOrNull);
    });
    ref.listen(rangeTestPromptProvider, (_, next) {
      final prompt = next.valueOrNull;
      if (prompt != null) _promptRangeTest(prompt);
    });
    // The alert slot's "Stop & trim" dropped points: redraw them.
    ref.listen(liveDotsReloadProvider, (_, id) {
      if (id == null) return;
      ref.read(liveDotsReloadProvider.notifier).state = null;
      _reloadDots(id);
    });
    // The Get started card's last step: open the start form with the tab.
    ref.listen(openStartFormProvider, (_, open) {
      if (!open) return;
      ref.read(openStartFormProvider.notifier).state = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showSessionPanel(context);
      });
    });

    // A network drive (Survey): cells instead of dots. Both meshes of a
    // two-node Survey are drawn on this one map (round = Meshtastic,
    // diamond = MeshCore, by NetworkLiveLayers).
    final network = ref.watch(activeNetworkSessionProvider);
    final recording = ref.watch(activeSessionProvider).valueOrNull != null;
    final mode = ref.watch(liveModeLineProvider).mode;
    final layers = LiveLayersContext(
      mode: mode,
      networkMapId: network?.coverageMapId,
      hasRelayedDot: _hasRelayedDot,
    );
    final panel = PanelColors.of(context);
    final size = MediaQuery.sizeOf(context);
    // The element and the keys side by side where the window is wide
    // (iPad, a phone held sideways), so the map keeps its height.
    final wideDock = size.width >= 600;
    final filter = network == null
        ? null
        : ref.watch(networkFilterProvider(network.coverageMapId));
    final hasAlert = ref.watch(liveAlertProvider) != null;
    // The folded colour key: on unless turned off in Settings, and only
    // while something is drawn.
    final showKey = _legendOn && (network != null || _signalDots.isNotEmpty);

    final map = FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: const LatLng(
          AppConstants.defaultMapLat,
          AppConstants.defaultMapLon,
        ),
        initialZoom: AppConstants.defaultMapZoom,
        // Every gesture, twist included, even while heading up: a twist
        // then takes the rotation over (see _mapEvents). The gesture race
        // makes a two-finger gesture either a zoom or a twist (20° before
        // it counts), so a pinch zoom never turns the map a few degrees
        // and never counts as a twist.
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all,
          enableMultiFingerGestureRace: true,
        ),
        onTap: (tap, p) => network != null
            ? showNetworkLiveCellAt(context, ref, network.coverageMapId, p)
            : _showPingAt(tap.relative),
        // A pan or pinch by the user stops the map following them (and
        // pauses heading up) until they tap the locate button, or (while
        // recording) until they leave the map alone for a while.
        onPositionChanged: (_, hasGesture) {
          if (hasGesture) _userMovedMap();
        },
      ),
      children: [
        // Dimmed (tiles only): the dots and the blue dot stay bright.
        const BaseMapLayers(dim: true),
        if (network != null)
          NetworkLiveLayers(mapId: network.coverageMapId)
        else
          CircleLayer(circles: _signalDots),
        const RelayPinsLayer(), // test mesh relays
        CircleLayer(circles: _myLocation),
      ],
    );

    // The map keys on the right edge, bottom up: layers, compass,
    // locate, then the test mesh keys (Link test).
    final mapKeys = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Test mesh: "I'm at this relay", "Trace route now".
        const TestMeshFabs(),
        // Recentre on the phone and follow it again. Its LED is lit while
        // the map follows.
        if (_myPos != null) ...[
          LiveHardKey(
            key: const ValueKey('locate'),
            semanticLabel: _locateLabel,
            tooltip: _locateLabel,
            led: _follow,
            minSize: 56,
            onPressed: _recenter,
            child: Icon(_follow ? Icons.my_location : Icons.location_searching),
          ),
          const SizedBox(height: 10),
        ],
        // Compass: the needle points north however the map is turned.
        // Heading up lights the key; paused heading up (after a pan)
        // shows a frame and a pause badge, so the map turning again later
        // is no surprise.
        LiveHardKey(
          key: const ValueKey('compass'),
          semanticLabel: _compassTooltip,
          tooltip: _compassTooltip,
          toggled: _headingActive,
          led: _headingActive,
          selected: _headingActive,
          frame: _headingPaused ? panel.accent : null,
          minSize: 56,
          onPressed: _onCompassTap,
          child: Badge(
            key: const ValueKey('compass-paused'),
            isLabelVisible: _headingPaused,
            backgroundColor: panel.accent,
            offset: const Offset(6, -6),
            label: Icon(Icons.pause, size: 10, color: panel.onAccent),
            child: Transform.rotate(
              angle: _rotation * math.pi / 180,
              child: Icon(
                _headingActive ? Icons.navigation : Icons.navigation_outlined,
                color: _headingActive ? panel.accentInk : panel.legend,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Map style, appearance, Signal / + Density and the colour key.
        LiveLayersKey(layers: layers),
      ],
    );

    // What shows of the map between the mode line and the bottom dock:
    // the map keys and the small things that belong on the map.
    final window = LayoutBuilder(
      builder: (context, box) => Stack(
        key: const ValueKey('live-map-window'),
        children: [
          Positioned(
            left: 8,
            // Clear of the map keys (LAYERS is labelled until first used).
            right: 136,
            top: 4,
            bottom: 6,
            // A short window (a small phone at large text): the column
            // scrolls instead of running off the top.
            child: _BottomUp(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // One checklist in the app (the Coverage tab's Get
                  // started card); Live only points at its current step.
                  GetStartedPill(
                      onStartSession: () => _showSessionPanel(context)),
                  // The map is narrowed to one node (Pro filter).
                  if (filter != null) ...[
                    NetworkFilterChip(
                      label: networkNodeLabel(filter, _nodeOf(filter)),
                      onClear: () => ref
                          .read(networkFilterProvider(network!.coverageMapId)
                              .notifier)
                          .state = null,
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (showKey) ...[
                    LiveMapKeyChip(layers: layers),
                    const SizedBox(height: 4),
                  ],
                  // The OSM tile policy wants the credit visible.
                  const MapCreditChip(),
                ],
              ),
            ),
          ),
          Positioned(
              right: 12, top: 4, bottom: 10, child: _BottomUp(child: mapKeys)),
          // The one alert slot, right under the mode line. It floats over
          // the map (the map never jumps when an alert comes or goes) and
          // scrolls where the window is short.
          if (hasAlert)
            Positioned(
              top: 6,
              left: 12,
              right: 12,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                    maxHeight: (box.maxHeight - 12).clamp(0, double.infinity)),
                child: const SingleChildScrollView(child: LiveAlertSlot()),
              ),
            ),
        ],
      ),
    );

    final scaffold = Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: map),
          Column(
            children: [
              const LiveModeLine(),
              Expanded(child: window),
              SafeArea(
                top: false,
                child: LiveBottomDock(
                  mode: mode,
                  recording: recording,
                  onBase: linkReady && onBase,
                  wide: wideDock,
                  onStart: () => _showSessionPanel(context, toggle: true),
                  onDetails: () => _showDetails(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    // No app bar here, so nothing else picks the status bar icons: they
    // sit on the mode line's panel face.
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      ),
      child: _withDockedPanel(context, scaffold),
    );
  }

  String get _locateLabel => _follow
      ? 'Following you'
      : _headingWanted
          ? 'Center on me and turn with you'
          : 'Center on me';

  Node? _nodeOf(int nodeNum) {
    for (final n in ref.read(nodesProvider).valueOrNull ?? const <Node>[]) {
      if (n.nodeId == nodeNum) return n;
    }
    return null;
  }

  /// DETAILS (and a tap on the living element): the details sheet on a
  /// phone; on a wide window the panel docks beside or under the map.
  void _showDetails(BuildContext context, {LiveDetailsFocus? focus}) {
    if (WindowClass.of(context).isWide) {
      setState(() {
        _panelDocked = !_panelDocked;
        _dockFocus = focus;
      });
      return;
    }
    LiveDetailsSheet.show(context, focus: focus);
  }

  /// [map] alone (phones, and wide windows without room for a side
  /// column), or with the session panel docked to its right.
  Widget _withDockedPanel(BuildContext context, Widget map) {
    final keyed = KeyedSubtree(key: _mapKey, child: map);
    final cls = WindowClass.of(context);
    if (!_panelDocked || !cls.isWide) return keyed;
    final c = PanelColors.of(context);
    final beside = cls.hasSidePanel;

    // The map's overlays size themselves from MediaQuery (the readout is
    // at most ~half the width): give them the map's own size, and leave
    // the edge the panel covers to the panel.
    final sizedMap = LayoutBuilder(
      builder: (context, box) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          size: box.biggest,
          padding: beside
              ? MediaQuery.paddingOf(context).copyWith(right: 0)
              : MediaQuery.paddingOf(context).copyWith(bottom: 0),
          viewPadding: beside
              ? MediaQuery.viewPaddingOf(context).copyWith(right: 0)
              : MediaQuery.viewPaddingOf(context).copyWith(bottom: 0),
        ),
        child: keyed,
      ),
    );
    // Idle: the start panel; recording: the details (the same content as
    // the phone's details sheet).
    void close() => setState(() => _panelDocked = false);
    final recording = ref.watch(activeSessionProvider).valueOrNull != null;
    final panel = Material(
      type: MaterialType.transparency,
      child: recording
          ? LiveDetailsContent(onClose: close, focus: _dockFocus)
          : SessionPanel(onClose: close),
    );

    if (!beside) {
      // An iPad held upright (or the Duo unfolded upright): too narrow for
      // a column beside the map, so the panel docks under it, full width,
      // and the map keeps its controls (2026-11-10, the floating sheet on
      // Andy's iPad Pro 10.5).
      final height = (MediaQuery.sizeOf(context).height * 0.42)
          .clamp(320.0, 520.0)
          .toDouble();
      return Column(
        children: [
          Expanded(child: sizedMap),
          DecoratedBox(
            key: const ValueKey('session-panel-docked'),
            decoration: BoxDecoration(
              color: c.face,
              border: Border(top: BorderSide(color: c.edge, width: 2)),
            ),
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: SafeArea(top: false, child: panel),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: sizedMap),
        DecoratedBox(
          key: const ValueKey('session-panel-docked'),
          decoration: BoxDecoration(
            color: c.face,
            border: Border(left: BorderSide(color: c.edge, width: 2)),
          ),
          child: SizedBox(
            width: _dockedPanelWidth,
            child: Stack(
              children: [
                SafeArea(left: false, child: panel),
                // The status bar's icons are light (for the map's dark
                // fade) and run across the panel too: the same fade here
                // keeps the battery and Wi-Fi readable over a light panel.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: MediaQuery.paddingOf(context).top + 12,
                  child: const IgnorePointer(child: _StatusBarFade()),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static const _dockedPanelWidth = 380.0;

  void _showSessionPanel(BuildContext context, {bool toggle = false}) {
    // Room beside the map (iPad, Duo unfolded): dock it there instead of
    // covering the map with a sheet; the Session button toggles it.
    if (WindowClass.of(context).isWide) {
      setState(() => _panelDocked = toggle ? !_panelDocked : true);
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      // Lift the sheet above the keyboard so the session-name field stays
      // visible while typing (modal sheets ignore the keyboard inset), and
      // above the system bar at the bottom: Android's three-button bar is
      // 48 dp of opaque edge-to-edge overlay, and the Start session button
      // sat under it on the Galaxy A16 (2026-11-08).
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: math.max(
            MediaQuery.viewInsetsOf(context).bottom,
            MediaQuery.viewPaddingOf(context).bottom,
          ),
        ),
        child: const SessionPanel(),
      ),
    );
  }
}

/// [child] at the bottom of the space it is given, scrolling (from the
/// bottom) when that space is too short for it.
class _BottomUp extends StatelessWidget {
  const _BottomUp({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.bottomRight,
        child: SingleChildScrollView(reverse: true, child: child),
      );
}

/// The dark fade behind the status bar, so its light icons stay readable.
class _StatusBarFade extends StatelessWidget {
  const _StatusBarFade();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x99000000), Color(0x00000000)],
          ),
        ),
      );
}

/// A live ping dot's tap readout: the outcome, both legs when a base
/// logger answered, else the reply's SNR (base → you), and the round trip.
String livePingReadout(PingSample s, MeshRadio radio) {
  final ms = s.answeredAt.difference(s.sentAt).inMilliseconds;
  if (s.hopProbe && s.twoWay) {
    return [
      'Base replied',
      outBackText(s, radio),
      if (ms > 0) 'round trip ${(ms / 1000).toStringAsFixed(1)} s',
    ].join(' · ');
  }
  return roundTripReadout(
    status: s.status,
    downSnr: s.snr,
    downRssi: s.rssi,
    upSnr: s.uplinkSnr,
    roundTripMs: ms > 0 ? ms : null,
  );
}
