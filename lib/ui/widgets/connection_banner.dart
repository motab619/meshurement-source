// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../data/radio/ble/radio_scanner.dart';
import '../../data/radio/ble/radio_services.dart';
import '../../data/radio/mesh_radio.dart';
import '../../data/radio/meshcore/meshcore_radio.dart';
import '../../data/radio/meshtastic/meshtastic_radio.dart';
import '../../data/radio/switchable_radio.dart';
import '../../providers.dart';
import '../../services/last_radio.dart';
import '../../services/live/live_mode.dart';
import '../../services/radio_roles.dart';
import '../live/shell/live_node_entry.dart';
import '../screens/radio_setup_screen.dart';
import '../protocol_text.dart';
import '../panel/panel.dart';
import '../panel_screens/live/live_chrome.dart';
import '../../utils/user_errors.dart';
import 'connect_failure.dart';
import 'connect_progress_view.dart';
import 'protocol_tag.dart';
import 'meshcore_region_dialog.dart';
import 'region_dialog.dart';
import 'radio_firmware_line.dart';
import 'role_chip.dart';

/// Scan for radios and connect to the chosen one. [askAboutBase]: ask
/// before connecting the phone to the base node (usually a mix-up when
/// mapping; Node Setup and the backups connect to it on purpose).
Future<void> showConnectDialog(BuildContext context,
        {bool askAboutBase = true}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _ScanDialog(askAboutBase: askAboutBase),
    );

/// The main node's entry on the Live mode line ([LiveModeLine]): its
/// mesh, the range setting it is tuned to and its name, read-only words
/// (a Survey never says "base" or "mobile"; a Link test adds the role
/// when the name doesn't already say it). Tap for the node sheet (switch
/// node, disconnect). While there is no node it is a CONNECT A NODE key
/// instead; while the app reconnects by itself it says RECONNECTING with
/// the retry countdown, never "connect".
class ConnectionBanner extends ConsumerWidget {
  const ConnectionBanner(
      {super.key, this.shortTag = false, this.chevron = true});

  /// "MT" / "MC" instead of the mesh's full name (two nodes connected).
  final bool shortTag;

  /// The "›" after the ready entry (left out when two share a line).
  final bool chevron;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adapter = ref.watch(bleAdapterStateProvider).valueOrNull;
    final linkState = ref.watch(meshLinkStateProvider).valueOrNull ??
        RadioConnectionState.disconnected;
    final c = PanelColors.of(context);

    // Disconnected with Bluetooth usable: an action, not a status, so it
    // is a key that says what a tap does (new-user walkthrough 2026-11-08:
    // "Connect radio" read as status).
    if (linkState == RadioConnectionState.disconnected &&
        adapter != RadioAdapterState.off &&
        adapter != RadioAdapterState.unauthorized) {
      return Align(
        alignment: Alignment.centerLeft,
        child: LiveHardKey(
          key: const ValueKey('connect-radio-button'),
          semanticLabel: 'Connect a node',
          onPressed: () => showConnectDialog(context),
          frame: c.accent,
          // Compact: a line in the mode strip, not a map key (Andy
          // 2026-11-30: too big, and the dark LED sat on the last letter).
          minSize: 36,
          padding: const EdgeInsets.fromLTRB(10, 2, 12, 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bluetooth, size: 15, color: c.accentInk),
              const SizedBox(width: 6),
              Flexible(
                // Beside a second node's entry there is room for one word
                // (Andy 2026-11-30: it wrapped onto two lines).
                child: Text(shortTag ? 'CONNECT' : 'CONNECT A NODE',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: PanelText.legend(context, size: 11)),
              ),
            ],
          ),
        ),
      );
    }

    void openSheet() => linkState == RadioConnectionState.disconnected
        ? showConnectDialog(context)
        : showModalBottomSheet<void>(
            context: context,
            backgroundColor: c.face,
            isScrollControlled: true,
            builder: (_) => const _RadioSheet(),
          );

    final line = ref.watch(liveModeLineProvider);
    final node = line.main;
    if (linkState == RadioConnectionState.ready && node != null) {
      final radio = ref.read(meshRadioProvider);
      final knownRole = line.mode == StartMode.linkTest
          ? ref.watch(radioRolesProvider).roleOf(radio)
          : null;
      // Skip "· Mobile" when the name already says it ("MeshTest
      // Mobile"), except for the base, which is worth flagging.
      final role = knownRole != null &&
              knownRole != RadioRole.base &&
              node.identity
                  .toLowerCase()
                  .contains(knownRole.label.toLowerCase())
          ? null
          : knownRole;
      return LiveNodeEntry(
        key: const ValueKey('node-pill'),
        node: node,
        shortTag: shortTag,
        chevron: chevron,
        suffix: role?.label,
        // The base connected to the phone is usually a mistake.
        suffixAlarm: role == RadioRole.base,
        onTap: openSheet,
        semanticHint: 'Opens the node sheet',
      );
    }

    // Connecting, reconnecting, or Bluetooth off / not allowed.
    final connecting = linkState != RadioConnectionState.disconnected;
    final spoken = connecting
        ? 'Node, connecting'
        : adapter == RadioAdapterState.off
            ? 'Bluetooth off'
            : 'Bluetooth not allowed';
    return Semantics(
      button: true,
      label: spoken,
      excludeSemantics: !connecting,
      child: GestureDetector(
        key: const ValueKey('node-pill'),
        behavior: HitTestBehavior.opaque,
        onTap: openSheet,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            children: [
              Icon(Icons.bluetooth_searching,
                  size: 18, color: connecting ? c.fix : c.silkscreen),
              const SizedBox(width: 8),
              Expanded(
                child: connecting
                    ? const _ProgressLabel()
                    : Text(
                        adapter == RadioAdapterState.off
                            ? 'BLUETOOTH OFF'
                            : 'BLUETOOTH NOT ALLOWED',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PanelText.legend(context, size: 13),
                      ),
              ),
              Icon(Icons.chevron_right, size: 18, color: c.silkscreen),
            ],
          ),
        ),
      ),
    );
  }
}

/// The strip's text while connecting: RECONNECTING with the retry
/// countdown, or the current step, node-list percentage or elapsed time.
/// Ticks once a second.
class _ProgressLabel extends ConsumerStatefulWidget {
  const _ProgressLabel();

  @override
  ConsumerState<_ProgressLabel> createState() => _ProgressLabelState();
}

class _ProgressLabelState extends ConsumerState<_ProgressLabel> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(connectProgressProvider).valueOrNull;
    final now = DateTime.now();
    final c = PanelColors.of(context);
    final String text;
    if (p?.state == RadioConnectionState.reconnecting ||
        ref.watch(meshLinkStateProvider).valueOrNull ==
            RadioConnectionState.reconnecting) {
      final wait = p?.retryAt?.difference(now).inSeconds;
      text = wait != null && wait > 0
          ? 'RECONNECTING · RETRY ${p!.attempt} IN ${wait}S'
          : 'RECONNECTING…';
    } else {
      text = connectProgressLabel(p, now).toUpperCase();
    }
    return Text(
      text,
      key: const ValueKey('node-pill-progress'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: PanelText.legend(context, size: 13, color: c.legend),
    );
  }
}

/// The node sheet on its own, for render tests.
@visibleForTesting
Widget nodeSheetForTest() => const _RadioSheet();

/// Details of the connected node, with Switch node and Disconnect keys.
class _RadioSheet extends ConsumerWidget {
  const _RadioSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final linkState = ref.watch(meshLinkStateProvider).valueOrNull;
    final radio = ref.read(meshRadioProvider);
    final channel = radio.primaryChannelName;
    final nodeNum = radio.myNodeId;
    final role = ref.watch(radioRolesProvider).roleOf(radio);
    final meshCore = radio.protocol == RadioProtocol.meshcore;
    final c = PanelColors.of(context);
    // The battery arrives with the node's periodic report: rebuild on it.
    ref.watch(radioChannelStatsProvider);
    final battery = linkState == RadioConnectionState.ready
        ? radio.lastBattery?.label
        : null;
    final preset = radio.currentPreset;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(panelGutter, 18, panelGutter, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Silkscreen('Node'),
            const SizedBox(height: 8),
            Text(radio.displayName, style: PanelText.legend(context, size: 20)),
            const SizedBox(height: 10),
            if (linkState != RadioConnectionState.ready) ...[
              const ConnectProgressView(),
              const SizedBox(height: 12),
            ],
            LiveLcd(
              shadow: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (nodeNum != null)
                    _LcdRow(
                        'Id', '!${nodeNum.toRadixString(16).padLeft(8, '0')}'),
                  if (preset case final p?)
                    if (meshCore) ...[
                      _LcdRow('Range', modulationLabel(p.sf, p.bwKHz, p.cr)),
                      _LcdRow('Freq',
                          '${formatFrequencyMHz(radio.regionFrequencyMHz)} MHz'),
                    ] else ...[
                      _LcdRow('Range', anyPresetDisplayName(p.id)),
                      _LcdRow(
                          'Region',
                          radio.regionName.isEmpty
                              ? 'not set'
                              : radio.regionName),
                    ],
                  if (battery != null)
                    _LcdRow('Battery', battery,
                        key: const ValueKey('sheet-battery')),
                  _LcdRow(
                      meshCore ? 'Settings' : 'Channel',
                      meshCore
                          ? (radio.onPublicChannel
                              ? 'Public mesh'
                                  '${radio.regionName.isEmpty ? '' : ' (${radio.regionName})'}'
                              : 'Private test')
                          : radio.onPublicChannel
                              ? 'Public'
                              : '${channel.isEmpty ? '(unnamed)' : channel} · private'),
                ],
              ),
            ),
            const SizedBox(height: 6),
            DefaultTextStyle.merge(
              style: PanelText.body(context),
              child: RadioFirmwareLine(radio: radio),
            ),
            const SizedBox(height: 14),
            const Silkscreen('Role'),
            const SizedBox(height: 6),
            Row(
              children: [
                if (role != null)
                  RoleChip(role)
                else
                  Text('NOT SET',
                      style:
                          PanelText.legend(context, size: 12, color: c.muted)),
                const SizedBox(width: 8),
                // Flexible: the label must give way on a narrow phone.
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: PanelButton(
                      onPressed: () {
                        final nav = Navigator.of(context);
                        nav.pop();
                        nav.push(MaterialPageRoute<void>(
                          builder: (_) => RadioSetupScreen(
                            initialRole: role?.other,
                          ),
                        ));
                      },
                      label: role == null
                          ? 'Set role…'
                          : 'Make this the ${role.other.label.toLowerCase()}…',
                    ),
                  ),
                ),
              ],
            ),
            if (role == RadioRole.base) ...[
              const SizedBox(height: 6),
              const PanelNote(
                kind: PanelNoteKind.caution,
                text: 'This is your base node. For mapping, connect the '
                    'phone to the node you carry.',
              ),
            ],
            const SizedBox(height: 14),
            // Switching used to mean Disconnect, then the pill again;
            // testers didn't find it (2026-11-01).
            PanelKeyRow(keys: [
              PanelKey(
                key: const ValueKey('sheet-switch-radio'),
                legend: 'F1',
                title: 'Switch node',
                description: 'Pick another node from a scan.',
                onPressed: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  showConnectDialog(nav.context);
                },
              ),
              PanelKey(
                key: const ValueKey('sheet-disconnect'),
                legend: 'F2',
                title: 'Disconnect',
                description: 'End the Bluetooth link to this node.',
                onPressed: () {
                  radio.disconnect();
                  Navigator.pop(context);
                },
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// One label/value line of the node sheet's LCD.
class _LcdRow extends StatelessWidget {
  const _LcdRow(this.label, this.value, {super.key});
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(
                text: '${label.toUpperCase()}  ',
                style: lcdLabelStyle(context, size: 12)),
            TextSpan(text: value.toUpperCase()),
          ]),
          style: PanelText.forNumber(lcdValueStyle(context, size: 13), value),
        ),
      );
}

/// Scan dialog. Scans with [RadioScanner], then hands the chosen device to
/// the radio, which switches protocol if needed, connects and downloads the
/// radio's config.
class _ScanDialog extends ConsumerStatefulWidget {
  final bool askAboutBase;

  const _ScanDialog({this.askAboutBase = true});

  @override
  ConsumerState<_ScanDialog> createState() => _ScanDialogState();
}

/// Plain-English connection failure with the usual fixes.
class _ScanDialogState extends ConsumerState<_ScanDialog> {
  final List<RadioDescriptor> _scanResults = [];

  /// Radios already connected to the phone at the system level (e.g. by
  /// another app). They stop advertising, so a scan alone won't find them.
  final List<RadioDescriptor> _systemDevices = [];
  bool _scanning = false;
  bool _connecting = false;
  String? _error;

  /// A failed connect, shown in parts (headline, cause, tips, details).
  ConnectFailure? _failure;
  bool _permDenied = false;
  StreamSubscription<List<RadioDescriptor>>? _scanSubscription;

  static const _scanTimeout = Duration(seconds: 15);

  /// Read once: `ref` can't be used in [dispose].
  late final RadioScanner _scanner;

  @override
  void initState() {
    super.initState();
    _scanner = ref.read(radioScannerProvider);
    _startScan();
  }

  @override
  void dispose() {
    _scanSubscription?.cancel();
    _scanner.stopScan();
    super.dispose();
  }

  /// The runtime permissions a scan needs: iOS has one Bluetooth
  /// permission; Android 12+ splits it into scan and connect (on Android 11
  /// and older both read as granted, and flutter_blue_plus asks for
  /// location itself when the scan starts).
  static List<Permission> get _bluetoothPermissions =>
      defaultTargetPlatform == TargetPlatform.android
          ? const [Permission.bluetoothScan, Permission.bluetoothConnect]
          : const [Permission.bluetooth];

  Future<bool> _ensureBluetoothPermission() async {
    final perms = _bluetoothPermissions;
    final statuses = <Permission, PermissionStatus>{
      for (final p in perms) p: await p.status,
    };
    debugPrint('Bluetooth permission: $statuses');

    if (statuses.values.every((s) => s.isGranted)) return true;

    if (statuses.values.any((s) => s.isPermanentlyDenied)) {
      if (mounted) {
        setState(() {
          _scanning = false;
          _permDenied = true;
          _error = defaultTargetPlatform == TargetPlatform.android
              ? 'Nearby devices permission was denied. '
                  'Tap "Open Settings" to allow it, then tap Rescan.'
              : 'Bluetooth permission was denied. '
                  'Tap "Open Settings" to enable it, then tap Rescan.';
        });
      }
      return false;
    }

    final missing = [
      for (final e in statuses.entries)
        if (!e.value.isGranted) e.key
    ];
    final results = await missing.request();
    if (results.values.every((s) => s.isGranted)) return true;

    if (mounted) {
      setState(() {
        _scanning = false;
        _permDenied = results.values.any((s) => s.isPermanentlyDenied);
        _error = defaultTargetPlatform == TargetPlatform.android
            ? 'Nearby devices permission is needed to find nodes.'
            : 'Bluetooth permission is required to scan for devices.';
      });
    }
    return false;
  }

  Future<void> _startScan() async {
    setState(() {
      _scanning = true;
      _connecting = false;
      _error = null;
      _failure = null;
      _permDenied = false;
      _scanResults.clear();
      _systemDevices.clear();
    });

    try {
      // 1. Check the Bluetooth permission (iOS) / nearby devices (Android)
      final hasPermission = await _ensureBluetoothPermission();
      if (!hasPermission || !mounted) return;

      // 2. Wait for adapter to be ready
      final currentState = _scanner.adapterStateNow;
      debugPrint('BLE adapter state: $currentState');

      if (currentState == RadioAdapterState.unknown ||
          currentState == RadioAdapterState.turningOn) {
        try {
          await _scanner.adapterState
              .firstWhere((s) =>
                  s != RadioAdapterState.unknown &&
                  s != RadioAdapterState.turningOn)
              .timeout(const Duration(seconds: 10));
        } on TimeoutException {
          debugPrint('BLE adapter did not settle, proceeding anyway');
        }
      }

      if (!mounted) return;

      if (_scanner.adapterStateNow == RadioAdapterState.off) {
        // Android can ask to switch it on (system dialog); iOS can't.
        final on = _scanner.canTurnOn && await _scanner.turnOn();
        if (!mounted) return;
        if (!on) {
          setState(() {
            _error = 'Bluetooth is off. Turn it on, then tap Rescan.';
            _scanning = false;
          });
          return;
        }
      }

      // 3. Scan for radios advertising the Meshtastic service or MeshCore's
      // (each result is tagged with its protocol)
      debugPrint('Starting BLE scan...');

      final scan = _scanner.scan(
        serviceUuids: RadioServices.all,
        timeout: _scanTimeout,
      );
      final scanDone = Completer<void>();
      _scanSubscription = scan.listen(
        (results) {
          if (!mounted) return;
          setState(() {
            for (final r in results) {
              final exists = _scanResults.any((e) => e.id == r.id) ||
                  _systemDevices.any((d) => d.id == r.id);
              if (!exists) {
                debugPrint('Found device: ${r.name} (${r.id})');
                _scanResults.add(r);
              }
            }
          });
        },
        onError: scanDone.completeError,
        onDone: scanDone.complete,
      );

      try {
        final system = await _scanner.systemDevices(
          RadioServices.all,
          known: LastRadio(ref.read(sharedPreferencesProvider)).knownRadios(),
        );
        if (mounted) setState(() => _systemDevices.addAll(system));
      } catch (e) {
        debugPrint('systemDevices failed: $e');
      }

      // The scan ends by itself after the timeout.
      await scanDone.future;

      debugPrint('Scan complete, found ${_scanResults.length} devices');
    } catch (e, stack) {
      debugPrint('BLE scan error: $e');
      debugPrint('Stack: $stack');
      if (!mounted) return;
      setState(() {
        _error = userMessage(e, doing: 'scanning for nodes');
      });
    } finally {
      _scanSubscription?.cancel();
      _scanSubscription = null;
      if (mounted) {
        setState(() => _scanning = false);
      }
    }
  }

  /// Connecting the phone to the base is usually a mix-up: ask first.
  Future<bool> _confirmBase(RadioDescriptor device) async {
    if (!widget.askAboutBase ||
        ref.read(radioRolesProvider).roleOfDevice(device.id) !=
            RadioRole.base) {
      return true;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('That\'s your base node'),
        content: const Text(
          'Mapping needs the phone connected to the node you carry (the '
          'mobile). Connect to your mobile instead?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Use it anyway'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Back to the list'),
          ),
        ],
      ),
    );
    return ok == true && mounted;
  }

  /// Switching radios while a session records: the session keeps going on
  /// the new radio, but pings stop if it is on the public channel.
  Future<bool> _confirmSwitchWhileRecording(RadioDescriptor device) async {
    if (ref.read(activeSessionProvider).valueOrNull == null) return true;
    final current = ref.read(meshRadioProvider).descriptor?.id ??
        ref.read(radioRolesProvider).deviceOf(RadioRole.mobile);
    if (current == null || current == device.id) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Switch nodes while recording?'),
        content: Text(
          'The session keeps recording with this node. '
          '${probeNoun(device.protocol, plural: true, capital: true)} stop '
          'if it is on the public channel; run Node Setup on it first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Switch'),
          ),
        ],
      ),
    );
    return ok == true && mounted;
  }

  Future<void> _connectToDevice(RadioDescriptor device) async {
    // MeshCore radios are free (Andy, 2026-11-05), like Meshtastic ones.
    // Another protocol means another radio object, which a recording
    // session on this protocol can't follow.
    final phoneRadio = ref.read(meshRadioProvider);
    final blocked = phoneRadio is SwitchableRadio
        ? phoneRadio.whyCantSwitchTo(device.protocol)
        : null;
    if (blocked != null) {
      setState(() => _error = blocked);
      return;
    }
    if (!await _confirmBase(device)) return;
    if (!await _confirmSwitchWhileRecording(device)) return;
    setState(() {
      _error = null;
      _failure = null;
      _connecting = true;
    });

    try {
      await _scanner.stopScan();
      debugPrint('Connecting to ${device.name} (${device.id})...');

      // Connect + config handshake (switching protocol first if the radio
      // speaks another one). On first connect iOS shows the Bluetooth
      // pairing prompt; enter the radio's PIN there.
      final radio = ref.read(meshRadioProvider);
      await radio.connect(device);
      debugPrint('Radio ready');

      // A base not yet known by Bluetooth id: say so after connecting.
      final roles = ref.read(radioRolesProvider);
      final knownBefore = roles.roleOfDevice(device.id) == RadioRole.base;
      if (!knownBefore &&
          roles.roleOfNode(radio.myNodeId) == RadioRole.base &&
          mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Connected to your base node. For mapping, '
              'connect to the node you carry.'),
          duration: Duration(seconds: 6),
        ));
      }

      // Out-of-the-box radio: choose its region first, as the official
      // app does.
      final meshtastic = radioAs<MeshtasticRadio>(radio);
      if (meshtastic != null && meshtastic.regionUnset && mounted) {
        await showRegionDialog(context, meshtastic, newRadio: true);
      }
      // A MeshCore node on the firmware's own 869.618 MHz (new or reset):
      // the same question, as the MeshCore app asks.
      final meshCore = radioAs<MeshCoreRadio>(radio);
      if (meshCore != null && meshCore.onFactoryRadioDefault && mounted) {
        await showMeshCoreRegionDialog(context, meshCore, newRadio: true);
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Connection error: $e');
      if (mounted) {
        setState(() {
          _connecting = false;
          _failure = connectFailure(e, device);
        });
      }
    }
  }

  /// " · !202a" for a node this phone has connected to before, unless its
  /// Bluetooth name already ends with those characters (field test
  /// 2026-11-25: "I wasn't sure what I was on"; iOS can show an old name).
  String _idSuffix(RadioDescriptor device) {
    final num = ref.watch(radioRolesProvider).nodeOfDevice(device.id);
    if (num == null) return '';
    final short = shortNodeId(num);
    if (device.name.toLowerCase().endsWith(short.substring(1))) return '';
    return ' · $short';
  }

  /// The node's protocol tag (Meshtastic or MeshCore, both named since
  /// 2026-11-30: only MeshCore was, from when it was the add-on) and its
  /// role chip.
  Widget? _trailing(RadioDescriptor device) {
    final roles = ref.watch(radioRolesProvider);
    final role = roles.roleOfDevice(device.id);
    final relay = roles.relayOfDevice(device.id);
    final Widget? chip = role != null
        ? RoleChip(role)
        : relay != null
            ? RelayChip(relay)
            : null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ProtocolTag(device.protocol),
        if (chip != null) ...[const SizedBox(width: 4), chip],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final found = _systemDevices.length + _scanResults.length;
    final (String status, ProcedureStatus kind, String subtitle) = _scanning
        ? (
            'Scanning',
            ProcedureStatus.wait,
            'Scanning for nodes…',
          )
        : found > 0
            ? ('$found found', ProcedureStatus.ok, 'Tap your node to connect.')
            : (
                'None',
                ProcedureStatus.fix,
                _error == null && _failure == null
                    ? 'No nodes found. Make sure the node is on and nearby, '
                        'then tap Rescan.'
                    : 'Nothing to connect to yet.',
              );
    // Not dismissable while connecting (a half-made connection would be
    // left behind); the height follows the content, up to most of the
    // screen.
    return PopScope(
      canPop: !_connecting,
      child: Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxWidth: 520,
              maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          child: PanelSurface(
            key: const ValueKey('connect-dialog'),
            headerLeft: 'Connect to a node',
            headerRight: 'Bluetooth',
            child: Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: panelGutter),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_connecting)
                      const ConnectProgressView()
                    else
                      ProcedureList(padded: false, steps: [
                        ProcedureStep(
                          number: '1',
                          label: 'Scan',
                          status: status,
                          statusKind: kind,
                          subtitle: subtitle,
                        ),
                      ]),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: PanelNote(
                          kind: PanelNoteKind.caution,
                          text: _error!,
                        ),
                      ),
                    if (_failure case final f?)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: ConnectFailureView(f),
                      ),
                    const SizedBox(height: 10),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: found,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          if (index < _systemDevices.length) {
                            final device = _systemDevices[index];
                            return _NodeRow(
                              name: device.name.isNotEmpty
                                  ? device.name
                                  : 'Unnamed node',
                              detail:
                                  'Paired with this phone. Tap to connect here'
                                  '${_idSuffix(device)}',
                              systemConnected: true,
                              trailing: _trailing(device),
                              onTap: _connecting
                                  ? null
                                  : () => _connectToDevice(device),
                            );
                          }
                          final device =
                              _scanResults[index - _systemDevices.length];
                          return _NodeRow(
                            name: device.name.isNotEmpty
                                ? device.name
                                : 'Unnamed node',
                            detail: 'Signal ${device.scanRssi} dBm'
                                '${_idSuffix(device)}',
                            trailing: _trailing(device),
                            onTap: _connecting
                                ? null
                                : () => _connectToDevice(device),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 10,
                      children: [
                        PanelButton(
                          label: 'Cancel',
                          color: c.body,
                          onPressed:
                              _connecting ? null : () => Navigator.pop(context),
                        ),
                        if (_permDenied)
                          PanelButton(
                            label: 'Open Settings',
                            onPressed: () => openAppSettings(),
                          ),
                        PanelButton(
                          label: 'Rescan',
                          onPressed:
                              (_scanning || _connecting) ? null : _startScan,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One node in the scan list, as a key: name, signal or "already
/// connected", role / protocol tags. Tap to connect.
class _NodeRow extends StatelessWidget {
  const _NodeRow({
    required this.name,
    required this.detail,
    required this.onTap,
    this.trailing,
    this.systemConnected = false,
  });

  final String name;
  final String detail;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool systemConnected;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: '$name. $detail',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.55 : 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
            decoration: BoxDecoration(
              color: c.keyFace,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: c.keyEdge, width: 1.5),
              boxShadow: [
                BoxShadow(color: c.keyShadow, offset: const Offset(0, 2)),
              ],
            ),
            child: Row(
              children: [
                Icon(
                    systemConnected
                        ? Icons.bluetooth_connected
                        : Icons.bluetooth,
                    size: 20,
                    color: c.display),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: PanelText.legend(context, size: 14)),
                      const SizedBox(height: 2),
                      Text(detail,
                          style: PanelText.body(context)
                              .copyWith(fontSize: 12, color: c.silkscreen)),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
