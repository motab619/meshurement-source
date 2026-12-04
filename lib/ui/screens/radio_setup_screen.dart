// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../data/radio/ble/radio_scanner.dart';
import '../../data/radio/ble/radio_services.dart';
import '../../data/radio/mesh_radio.dart';
import '../../data/radio/meshcore/meshcore_presets.dart';
import '../../data/radio/meshcore/meshcore_radio.dart';
import '../../data/radio/meshtastic/meshtastic_presets.dart';
import '../../data/radio/meshtastic/meshtastic_radio.dart';
import '../../data/radio/switchable_radio.dart';
import '../../data/radio/meshtastic/meshtastic_regions.dart';
import '../../providers.dart';
import '../../services/airtime_model.dart';
import '../../services/pro_entitlement.dart';
import '../../services/diag_log.dart';
import '../../services/radio_profile_service.dart';
import '../../services/gps_service.dart';
import '../../services/radio_roles.dart';
import '../../services/test_mesh_put_back.dart';
import '../../utils/constants.dart';
import '../../utils/platform_text.dart';
import '../../utils/user_errors.dart';
import '../protocol_text.dart';
import '../theme/app_theme.dart';
import '../widgets/connection_banner.dart';
import '../widgets/airtime_explainer.dart';
import '../widgets/info_button.dart';
import '../widgets/radio_backups_section.dart';
import '../widgets/protocol_tag.dart';
import '../widgets/radio_firmware_line.dart';
import '../widgets/meshcore_region_dialog.dart';
import '../widgets/region_dialog.dart';
import '../widgets/role_chip.dart';
import '../widgets/setup_mismatch_banner.dart';
import 'radio_backups_screen.dart';
import 'pro_paywall_screen.dart' show showProPaywall;
import 'test_mesh_put_back_screen.dart';
import '../widgets/pro_tag.dart';
import 'remote_base_change_screen.dart';
import '../layout/window_class.dart';
import '../panel/panel.dart';
import '../panel_screens/settings/panel_rows.dart';

/// Puts the mobile and base radios on the private test channel with a
/// chosen modem preset (Meshtastic), or on a private test frequency with a
/// chosen modulation and power (MeshCore).
/// Title and subtitle of the remote-changes switch, the same in both
/// flows: it says plainly what the grant gives away.
const remoteAdminSwitchTitle =
    'Let the mobile node change this base from a distance';
const remoteAdminSwitchSubtitle = 'This gives the mobile node admin access '
    'to the base (settings and channel keys) until you restore the base. '
    'Needed for guided tests that change range settings.';

class RadioSetupScreen extends ConsumerStatefulWidget {
  /// How long after an apply the page waits for the radio to come back
  /// before offering to connect one by hand.
  static const settleFor = Duration(seconds: 60);

  /// Under a failure of the base flow's step 2 (the phone switching to
  /// the mobile).
  static const mobileNotSetUpNote = 'The base node is set up, but the '
      'mobile node is NOT set up yet. Try again, or connect to the '
      'mobile node yourself and apply the settings to it.';

  /// Preselect what the connected radio is (e.g. from "Change role").
  final RadioRole? initialRole;

  /// Scroll down to the relay card once the page is up (demo screenshots).
  final bool showRelays;

  const RadioSetupScreen(
      {super.key, this.initialRole, this.showRelays = false});

  @override
  ConsumerState<RadioSetupScreen> createState() => _RadioSetupScreenState();
}

class _RadioSetupScreenState extends ConsumerState<RadioSetupScreen> {
  /// Base beacon choices (0 = off). The default is the first at or above
  /// the 2 % recommendation (`AirtimeModel.recommendedBeaconSecFor`); the
  /// user may pick faster ones down to 15 s, never below the airtime
  /// budget floor ([_beaconAllowed]; Meshtastic LLC, 2026-11-25).
  static const _intervals = [0, 15, 30, 60, 120, 180, 300, 600];

  RadioPreset? _preset;
  int _beaconSecs = 30;

  /// The user chose a beacon interval; until then it follows the preset's
  /// recommendation.
  bool _beaconPicked = false;

  RadioProtocol get _beaconProtocol =>
      _meshCore ? RadioProtocol.meshcore : RadioProtocol.meshtastic;

  /// The first choice at or above the recommendation for [p].
  int _recommendedBeaconChoice(RadioPreset p) {
    final rec =
        AirtimeModel.recommendedBeaconSecFor(p, protocol: _beaconProtocol);
    return _intervals.firstWhere((s) => s >= rec,
        orElse: () => _intervals.last);
  }

  /// Follows the preset's recommendation until the user picks; a picked
  /// interval the new preset doesn't allow is raised to the shortest one
  /// it does.
  void _fitBeacon() {
    final p = _preset;
    if (p == null) return;
    if (!_beaconPicked) {
      _beaconSecs = _recommendedBeaconChoice(p);
    } else if (!_beaconAllowed(_beaconSecs, p)) {
      _beaconSecs = _intervals.firstWhere(
        (s) => s != 0 && _beaconAllowed(s, p),
        orElse: () => _intervals.last,
      );
    }
  }

  /// The protocol [_preset] was picked for; a radio of the other protocol
  /// picks again.
  RadioProtocol? _presetProtocol;

  // ─── MeshCore: range setting (modulation), test frequency and power ───
  MeshCoreModulation? _mcMod;
  final _freqController = TextEditingController();
  final _powerController = TextEditingController();

  /// The test frequency field is open (the band's relay frequency is the
  /// one right answer; this is for experiments off it).
  bool _freqOther = false;

  /// What the user says the connected radio is; null follows the stored
  /// role (mobile if unknown).
  RadioRole? _roleChoice;

  /// The Bluetooth id of the node [_roleChoice] was made for. Another
  /// node connected (the second node after a failed step 2) drops the
  /// choice, so it never carries the first node's role over.
  String? _roleChoiceFor;
  bool _rename = true;

  /// Both flows (Meshtastic): put the mobile radio's key in the base's
  /// admin list, so guided tests can change the base from a distance.
  /// On by default only with Pro (Andy 2026-11-20): nothing else uses the
  /// grant, so a free user's base isn't given an admin key it never needs.
  /// It can be turned on here, or later with "Allow it now" at the base.
  bool _allowRemote = false;

  final _scroll = ScrollController();

  /// Open the radio backups (their own screen since the new-user
  /// walkthrough of 2026-11-08; also Settings → Radios → Radio backups).
  Future<void> _showBackups() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const RadioBackupsScreen()));
    _putBackKey.currentState?.reload(); // a backup may have been restored
  }

  /// Read once: `ref` can't be used in [dispose].
  late final RadioScanner _scanner;

  @override
  void initState() {
    super.initState();
    _roleChoice = widget.initialRole;
    _roleChoiceFor = ref.read(meshRadioProvider).descriptor?.id;
    _scanner = ref.read(radioScannerProvider);
    if (widget.showRelays) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 600));
        // The list builds lazily: step down until the card is built.
        for (var i = 0; i < 20 && mounted; i++) {
          final ctx = _relayCardKey.currentContext;
          if (ctx != null && ctx.mounted) {
            await Scrollable.ensureVisible(ctx,
                alignment: 0.05, duration: const Duration(milliseconds: 300));
            return;
          }
          if (!_scroll.hasClients) return;
          final p = _scroll.position;
          if (p.pixels >= p.maxScrollExtent) return;
          _scroll.jumpTo((p.pixels + p.viewportDimension * 0.8)
              .clamp(0.0, p.maxScrollExtent));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
    }
    _allowRemote =
        ref.read(proEntitlementProvider).canCreate(ProFeature.remoteBaseChange);
  }

  /// The relay card, for [RadioSetupScreen.showRelays].
  final _relayCardKey = GlobalKey(debugLabel: 'relay-card');

  /// The connected radio was already set up in [role] (on our channel).
  bool _alreadySetUp(MeshRadio radio, RadioRole role) =>
      radio.isReady &&
      _service.isOnTestChannel(radio) &&
      ref.read(radioRolesProvider).roleOf(radio) == role;

  RadioRole _connectedRole(MeshRadio radio) {
    final roles = ref.read(radioRolesProvider);
    return _roleChoice ?? roles.roleOf(radio) ?? _missingRole(roles, radio);
  }

  /// For a node that holds no role: the role still missing (a mobile is
  /// recorded and no base: base; otherwise mobile), never the one another
  /// node already has.
  static RadioRole _missingRole(RadioRoles roles, MeshRadio radio) {
    final mobile = roles.nodeOf(RadioRole.mobile);
    final base = roles.nodeOf(RadioRole.base);
    if (base == null && mobile != null && mobile != radio.myNodeId) {
      return RadioRole.base;
    }
    return RadioRole.mobile;
  }

  /// Both roles are recorded, on two different nodes.
  static bool _bothSetUp(RadioRoles roles) {
    final base = roles.nodeOf(RadioRole.base);
    final mobile = roles.nodeOf(RadioRole.mobile);
    return base != null && mobile != null && base != mobile;
  }

  /// Set what the connected node is, for this node only.
  void _chooseRole(RadioRole? role) {
    _roleChoice = role;
    _roleChoiceFor = ref.read(meshRadioProvider).descriptor?.id;
  }

  List<RadioDescriptor> _results = [];
  StreamSubscription<List<RadioDescriptor>>? _scanSub;
  bool _scanning = false;

  /// The running or last scan is for "Add a relay": its results are listed
  /// in the relay card, not under the base/mobile steps.
  bool _relayScan = false;

  /// A scan has finished since the role was last picked (an empty one
  /// then says so).
  bool _scanned = false;
  bool _working = false;
  final List<String> _log = [];

  /// The setup has got past connecting: settings may have been written.
  /// Before that a failure changed nothing.
  bool _wroteSomething = false;

  /// The node the running or last setup was for ("the base node",
  /// "MeshTest Mobile"), named in a failure.
  String _target = 'the node';

  /// Runs the last setup again (offered when it failed before writing).
  VoidCallback? _retry;
  final _putBackKey = GlobalKey<RestoreOriginalButtonState>();
  String? _error;

  /// The raw error behind [_error] (type, message, the step it failed in,
  /// the top of the stack), behind a Details toggle and in the diag log.
  String? _errorDetail;
  bool _showErrorDetail = false;

  /// The apply failed after it had started changing settings.
  bool _failedMidway = false;

  /// The first status line of a running setup, shown from the tap until
  /// the job reports a step of its own.
  String? _starting;

  /// Said under a failure of the last setup (base flow step 2: the mobile
  /// is not set up yet).
  String? _failureNote;
  String? _success;

  /// When settings were last written to the radio. A Meshtastic radio
  /// reboots after the commit and the link goes disconnected →
  /// reconnecting → configuring → ready; for [RadioSetupScreen.settleFor] after an apply
  /// the page holds one calm "restarting" line instead of swapping between
  /// the connect branch (with its Connect button) and the form with each
  /// state (first run 2026-11-07: "the screen flickers"). The base flow
  /// already keeps its form up through the reboot (`baseStep2`).
  DateTime? _appliedAt;
  Timer? _settleTimer;

  /// The link has been down since the apply (the hold ends when it is
  /// back, not on the rebuild right after the apply, when it is still up).
  bool _linkDropped = false;

  void _markApplied() {
    _appliedAt = DateTime.now();
    _linkDropped = false;
    _settleTimer?.cancel();
    // Rebuild once the window closes so the connect branch comes back.
    _settleTimer = Timer(RadioSetupScreen.settleFor, () {
      if (mounted) setState(() => _appliedAt = null);
    });
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    _scroll.dispose();
    _freqController.dispose();
    _powerController.dispose();
    _scanSub?.cancel();
    _scanner.stopScan();
    super.dispose();
  }

  /// One line on what the base beacon will be, from the base's firmware
  /// when the connected radio is the base, else what it was last set to.
  String _beaconSummary(RadioRoles roles, MeshRadio radio, RadioRole role) {
    if (_beaconSecs == 0) {
      return radio.protocol == RadioProtocol.meshcore
          ? 'Link check: off'
          : 'Base beacon: off';
    }
    if (radio.protocol == RadioProtocol.meshcore) {
      return RadioProfileService.beaconSummary(BeaconConfig(
              intervalSec: _beaconSecs,
              kind: selectBeaconKind(radio.capabilities,
                  protocol: RadioProtocol.meshcore))
          .normalized());
    }
    BeaconKind? kind;
    if (role == RadioRole.base && radio.isReady) {
      kind = selectBeaconKind(radio.capabilities);
    } else if (roles.baseBeacon case final saved?
        when saved.kind != BeaconKind.none) {
      kind = saved.kind;
    }
    if (kind == null) {
      return 'Beacon type: picked from the base\'s firmware when you apply.';
    }
    return RadioProfileService.beaconSummary(
        BeaconConfig(intervalSec: _beaconSecs, kind: kind).normalized());
  }

  /// Off, or at least the shortest beacon the preset allows (15 s, or the
  /// recommendation when shorter, never under the budget floor).
  bool _beaconAllowed(int secs, RadioPreset? p) =>
      secs == 0 ||
      p == null ||
      secs >= AirtimeModel.lowestBeaconSecFor(p, protocol: _beaconProtocol);

  /// Keeps the beacon choice if still valid, else bumps it to the smallest
  /// valid option.
  void _onPresetChanged(RadioPreset? v) {
    setState(() {
      _preset = v;
      _fitBeacon();
    });
  }

  // ─── MeshCore ────────────────────────────────────────

  bool get _meshCore =>
      ref.read(meshRadioProvider).protocol == RadioProtocol.meshcore;

  /// The radio's own frequency, MHz (0 when unknown).
  static double _radioMHz(MeshRadio radio) =>
      radio.radioSettings?.frequencyMHz ?? radio.regionFrequencyMHz;

  /// A MeshCore node still on the firmware's own 869.618 MHz (new or
  /// factory reset): no region chosen yet.
  /// Read from the neutral settings, like [MeshCoreRadio.onFactoryRadioDefault].
  static bool _mcFactory(MeshRadio radio) {
    if (radio.protocol != RadioProtocol.meshcore) return false;
    final p = radio.currentPreset;
    final mhz = _radioMHz(radio);
    if (p == null || mhz <= 0) return false;
    return MeshCorePresets.isFirmwareDefault(
        frequencyKHz: (mhz * 1000).round(),
        bandwidthHz: (p.bwKHz * 1000).round(),
        spreadingFactor: p.sf,
        codingRate: p.cr);
  }

  /// The band the radio is built for (915 until known). A node on the
  /// factory setting says nothing about where it is used: the phone's
  /// country decides (a US node must never be offered 869.495).
  static MeshCoreBand _band(MeshRadio radio) {
    if (_mcFactory(radio)) {
      return MeshCoreBand.of(MeshCorePresets.guessFor(
              WidgetsBinding.instance.platformDispatcher.locale.countryCode)
          .frequencyMHz);
    }
    final mhz = _radioMHz(radio);
    return MeshCoreBand.of(mhz > 0 ? mhz : 915);
  }

  /// The usual community modulation of each band, when the radio's own
  /// settings say nothing better.
  static MeshCoreModulation _bandDefault(MeshCoreBand band) =>
      MeshCoreModulations.ofPreset(switch (band) {
        MeshCoreBand.mhz433 => MeshCorePresets.eu433Narrow,
        MeshCoreBand.mhz868 => MeshCorePresets.euUkNarrow,
        MeshCoreBand.mhz915 => MeshCorePresets.usa,
      }) ??
      MeshCoreModulations.fast;

  /// The ladder entry the radio is on now, when it is one.
  static MeshCoreModulation? _radioMod(MeshRadio radio) {
    final current = radio.currentPreset;
    if (current == null) return null;
    return MeshCoreModulations.byId(current.id) ??
        MeshCoreModulations.of(
            bandwidthHz: (current.bwKHz * 1000).round(),
            spreadingFactor: current.sf,
            codingRate: current.cr);
  }

  /// First pick for a MeshCore radio: the modulation it is on (its
  /// community mesh's, or the one it was set up with), else the band's
  /// usual one.
  static MeshCoreModulation _defaultMcMod(MeshRadio radio) =>
      (_mcFactory(radio) ? null : _radioMod(radio)) ??
      _bandDefault(_band(radio));

  /// Prefill the MeshCore controls from the connected radio.
  void _initMeshCore(MeshRadio radio) {
    _mcMod = _defaultMcMod(radio);
    _freqOther = false;
    _freqController.text = formatFrequencyMHz(_band(radio).clientRepeatMHz);
    _powerController.text = radio.radioSettings?.txPowerDbm?.toString() ?? '';
    _preset = _mcMod!.radioPreset;
    _fitBeacon();
  }

  void _onMcModChanged(MeshCoreModulation? m) {
    if (m == null) return;
    _mcMod = m;
    _onPresetChanged(m.radioPreset);
  }

  /// Nudge the TX power field by [delta] dBm (an empty field, which keeps
  /// the radio's own, starts from that or 22).
  void _nudgePower(MeshRadio radio, int delta) {
    final current = int.tryParse(_powerController.text.trim()) ??
        radio.radioSettings?.txPowerDbm ??
        22;
    setState(() {
      _powerController.text = (current + delta).clamp(0, 22).toString();
    });
  }

  /// Test frequency to write (MeshCore only; null on Meshtastic, where the
  /// region and preset decide).
  double? get _mcFrequency =>
      _meshCore ? double.tryParse(_freqController.text.trim()) : null;

  /// TX power to write (MeshCore only); null keeps the radio's own.
  int? get _mcTxPower {
    if (!_meshCore) return null;
    return int.tryParse(_powerController.text.trim())?.clamp(0, 22);
  }

  String? get _freqError {
    final f = double.tryParse(_freqController.text.trim());
    if (f == null || f < 150 || f > 960) {
      return 'Enter a frequency in MHz, e.g. 918.000';
    }
    return null;
  }

  String? get _powerError {
    final text = _powerController.text.trim();
    if (text.isEmpty) return null;
    final v = int.tryParse(text);
    if (v == null || v < 0 || v > 22) return '0 to 22 dBm';
    return null;
  }

  /// A MeshCore field holds something that can't be applied.
  bool get _mcInvalid =>
      _meshCore && (_freqError != null || _powerError != null);

  RadioProfileService get _service => RadioProfileService(
        ref.read(meshRadioProvider),
        ref.read(sharedPreferencesProvider),
        null,
        ref.read(radioFactoryProvider),
        ref.read(radioRolesProvider),
        () {
          // The phone is beside the base while setting it up.
          final p = ref.read(gpsServiceProvider).lastPosition;
          return p == null
              ? null
              : (LatLng(p.latitude, p.longitude), p.accuracy);
        },
        ref.read(testChannelKeyProvider),
      );

  Future<void> _scan() async {
    final connectedId = ref.read(meshRadioProvider).descriptor?.id;
    setState(() {
      _results = [];
      _scanning = true;
      _scanned = false;
      _error = null;
    });
    _scanSub?.cancel();
    final done = Completer<void>();
    _scanSub = ref
        .read(radioScannerProvider)
        .scan(
          serviceUuids: RadioServices.all,
          timeout: const Duration(seconds: 10),
        )
        .listen(
      (found) {
        if (!mounted) return;
        setState(() {
          _results = [
            for (final r in found)
              if (r.id != connectedId) r,
          ];
        });
      },
      onError: (Object e) {
        if (mounted) {
          setState(() => _error = userMessage(e, doing: 'looking for nodes'));
        }
      },
      onDone: () => done.complete(),
    );
    await done.future;
    if (mounted) {
      setState(() {
        _scanning = false;
        _scanned = true;
      });
    }
  }

  /// [change]: the radio is already set up in this role, so this only
  /// updates its settings (no channel replacement, no new backup).
  /// A line for the confirm when the radio about to become [role] is the
  /// one recorded as the other role (first run 2026-11-06: the mobile was
  /// made the base and the real base silently lost its role): the swap is
  /// allowed, but named. Also named: another node holds [role] already and
  /// this one would replace it. Null when nothing changes hands.
  String? _swapWarning(RadioRole role, {int? nodeNum, String? deviceId}) {
    final roles = ref.read(radioRolesProvider);
    final other = role.other;
    final holds = roles.roleOfNode(nodeNum) ?? roles.roleOfDevice(deviceId);
    final relay = roles.relayOfNode(nodeNum) ?? roles.relayOfDevice(deviceId);
    if (holds == null && relay != null) {
      return 'This node is your ${relay.label}. Setting it up as the '
          '${role.label.toLowerCase()} takes it out of the relays.';
    }
    if (holds == null) {
      final current = roles.nodeOf(role);
      if (current == null) return null;
      final currentDevice = roles.deviceOf(role);
      final same = nodeNum != null
          ? current == nodeNum
          : currentDevice == null || currentDevice == deviceId;
      if (same) return null;
      final label = role.label.toLowerCase();
      return 'Your $label node is ${_nodeLabel(current)}. Setting up this '
          'node as the $label replaces it.';
    }
    if (holds != other) return null;
    final current = roles.nodeOf(role);
    final loses = current == null || current == nodeNum
        ? ''
        : ' ${_nodeLabel(current)} stops being the ${role.label.toLowerCase()}.';
    return 'This node is your ${other.label.toLowerCase()}. Making it the '
        '${role.label.toLowerCase()} leaves you with no '
        '${other.label.toLowerCase()} until you set up another node as '
        'one.$loses';
  }

  String _nodeLabel(int nodeNum) {
    final name = ref.read(meshRadioProvider).nodes[nodeNum]?.longName ?? '';
    return name.isEmpty ? shortNodeId(nodeNum) : name;
  }

  Future<bool> _confirm(String title,
      {RadioRole? role,
      bool change = false,
      String? swap,
      bool grantKnown = true}) async {
    final meshCore = _meshCore;
    final name = role == null || !_rename
        ? ''
        : meshCore
            ? ' It is renamed "${RadioProfileService.radioNames[role]!.$1}".'
            : ' It is renamed "${RadioProfileService.radioNames[role]!.$1}" '
                '(${RadioProfileService.radioNames[role]!.$2} on its screen).';
    // Base first: the mobile's key isn't known yet, so nothing is granted
    // now (the greyed "Change the base from here" row offers it later).
    final grant = !meshCore && role == RadioRole.base && _allowRemote
        ? grantKnown
            ? ' The mobile node\'s key goes into the base\'s admin list, which '
                'gives the mobile node admin access to the base until you '
                'restore the base.'
            : ' Remote changes can\'t be allowed yet: the mobile node isn\'t '
                'set up. You can allow them from this screen afterwards.'
        : '';
    // docs/design/ipad step 5: the mobile's GPS can stand in for a device
    // without one (a Wi-Fi iPad).
    final gps = role == RadioRole.mobile
        ? ' If the node has GPS, it is switched on so its position can stand '
            'in when this device has no GPS of its own.'
        : '';
    // The connected node's region; a second node set up from here is put
    // on the same one.
    final ham = !meshCore &&
        MeshtasticPresets.isHamRegion(ref.read(meshRadioProvider).regionName);
    if (ham) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const ValueKey('setup-ham-refusal'),
          title: const Text('Not on an amateur band'),
          content: const Text(RadioProfileService.hamRegionRefusal),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return false;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (swap != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  swap,
                  key: const ValueKey('setup-swap-warning'),
                  style: TextStyle(
                      color: Theme.of(ctx).status.warning,
                      fontWeight: FontWeight.w600),
                ),
              ),
            Text(
              meshCore
                  ? _meshCoreConfirmText(role, change: change) + name + gps
                  : change
                      ? 'This writes the chosen range preset'
                          '${role == RadioRole.base ? ' and beacon interval' : ''} '
                          'to the node, keeps the private '
                          '"${RadioProfileService.channelName}" channel, then '
                          'restarts it.$name$gps$grant'
                      : 'This replaces ALL channels on the node with the private '
                          '"${RadioProfileService.channelName}" channel (the public '
                          'channel and any others are removed), sets the range '
                          'preset, then restarts it.$name Its current settings, '
                          'including its name, are backed up first so you can put '
                          'them back later.$gps$grant',
            ),
          ],
        ),
        actions: [
          // Optional: look at or make backups before applying.
          TextButton(
            onPressed: () {
              Navigator.pop(ctx, false);
              _showBackups();
            },
            child: const Text('View backups'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(change ? 'Change settings' : 'Apply'),
          ),
        ],
      ),
    );
    return ok == true && mounted;
  }

  /// What applying writes to a MeshCore radio. No restart: the radio
  /// takes new radio settings at once.
  String _meshCoreConfirmText(RadioRole? role, {required bool change}) {
    final f = _mcFrequency;
    final power = _mcTxPower;
    final settings = [
      if (_mcMod case final m?)
        '${m.name} (${modulationLabel(m.spreadingFactor, m.bandwidthKHz, m.codingRate)})',
      if (f != null) '${formatFrequencyMHz(f)} MHz',
      if (power != null) '$power dBm',
    ].map(keepTogether).join('\u00A0· ');
    final relay = role == RadioRole.base
        ? ' Relaying (client repeat) is turned on, so the base answers the '
            'mobile\'s link checks.'
        : '';
    return change
        ? 'This writes the chosen radio settings ($settings) to the node '
            'and keeps the private "${RadioProfileService.channelName}" '
            'channel.$relay'
        : 'This moves the node off the public mesh to the private test '
            'settings ($settings) and adds the private '
            '"${RadioProfileService.channelName}" channel. It stays off the '
            'public mesh until you change its settings back.$relay Its '
            'current settings, including its name, are backed up first so '
            'you can put them back later.';
  }

  /// [target] names the node in a failure ("the base node", its name).
  ///
  /// [starting] is shown at once, until the job reports its first step
  /// (field test 2026-11-24: 3 to 4 s of nothing after "Change settings"
  /// looked frozen). [onFailure] is said under a failure.
  Future<void> _run(Future<void> Function() job, String successText,
      {required String target,
      String starting = 'Starting…',
      String? onFailure}) async {
    setState(() {
      _working = true;
      _starting = starting;
      _failureNote = null;
      _wroteSomething = false;
      _target = target;
      _retry = null;
      _error = null;
      _errorDetail = null;
      _showErrorDetail = false;
      _failedMidway = false;
      _success = null;
      _log.clear();
    });
    _showProgress();
    try {
      await job();
      // Follow the stored roles from here (the connected radio may have
      // changed, or just been given its role).
      if (mounted) {
        setState(() {
          _success = successText;
          _chooseRole(null);
          _markApplied();
        });
      }
    } catch (e, stack) {
      // Written down before anything else: a generic "Something went
      // wrong" on screen is useless without it (2026-11-08, a Wio Tracker
      // base setup failed with no trace anywhere).
      final detail = setupErrorDetail(e, stack, lastStep: _log.lastOrNull);
      DiagLog.instance.log('setup', detail.replaceAll('\n', ' | '));
      if (mounted) {
        setState(() {
          // A failed connect is named as one (a StateError is one of the
          // service's own sentences, such as "This is not the base node").
          _error = !_wroteSomething && _connectingNow && e is! StateError
              ? 'Couldn\'t connect to $target. '
                  '${userMessage(e, doing: 'connecting')}'
              : userMessage(e, doing: 'setting up the node');
          _errorDetail = detail;
          // Only once settings may have been written: a failed connect
          // (wrong PIN, node off) changed nothing.
          _failedMidway = _wroteSomething;
          _failureNote = onFailure;
          _retry = _wroteSomething
              ? null
              : () => _run(job, successText,
                  target: target, starting: starting, onFailure: onFailure);
        });
      }
    } finally {
      if (mounted) setState(() => _working = false);
      _showProgress();
      _putBackKey.currentState?.reload();
    }
  }

  /// Steps after which nothing has been written yet. Kept to the
  /// connect itself: from the backup on, a failure may come from inside
  /// a write that logged no step of its own, so it counts as written.
  static const _beforeWriting = [
    'Connecting to',
    'This node can\'t be changed from a distance',
  ];

  void _onStep(String step) {
    if (!_beforeWriting.any(step.startsWith)) _wroteSomething = true;
    if (mounted) setState(() => _log.add(step));
    _showProgress();
  }

  /// Bring the progress lines (the end of the list) into view (field test
  /// 2026-11-25: adding a relay, the status had to be scrolled to).
  void _showProgress() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  /// The setup is connecting to a node over Bluetooth, where iOS may ask
  /// for its PIN.
  bool get _connectingNow =>
      _log.isNotEmpty && _log.last.startsWith('Connecting to');

  /// The pairing PIN hint, the same wherever a node is connected.
  static String get pinHint =>
      'If ${PlatformText.isAndroid ? 'the phone' : 'iOS'} asks for a PIN: '
      'a node with a screen shows it there. A node without a screen, like '
      'a T1000-E, uses 123456.';

  static String _capitalized(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  String _deviceName(RadioDescriptor d) =>
      d.name.isNotEmpty ? d.name : 'this node';

  /// [d] named in a failure: its name, else "the base node".
  static String _targetName(RadioDescriptor d, RadioRole role) =>
      d.name.isNotEmpty ? d.name : 'the ${role.label.toLowerCase()} node';

  /// Mobile flow, step 1: set up another radio as the base over a second
  /// connection.
  /// Before a base apply: ask for Location if it was never asked, so the
  /// phone's position gets saved as the base location (first run
  /// 2026-11-06: nothing had asked yet, and the first map had no
  /// location to offer). The prompt is iOS's; declining is fine.
  Future<void> _askLocationForBase() async {
    final gps = ref.read(gpsServiceProvider);
    final status = gps.state.status;
    if (status != GpsStatus.notAsked && status != GpsStatus.unknown) return;
    await gps.ensureStarted(request: true);
  }

  Future<void> _applyToBase(RadioDescriptor device) async {
    if (!await _ensureRegion(
        again: 'find the base node again and tap it in the list')) {
      return;
    }
    await _askLocationForBase();
    if (!mounted) return;
    final known =
        ref.read(radioRolesProvider).roleOfDevice(device.id) == RadioRole.base;
    if (!await _confirm(
        known
            ? 'Change ${_deviceName(device)}\'s settings (base)?'
            : 'Set up ${_deviceName(device)} as base?',
        role: RadioRole.base,
        change: known,
        swap: _swapWarning(RadioRole.base, deviceId: device.id),
        grantKnown: _service.mobileKeyKnown(secondLink: true))) {
      return;
    }
    await ref.read(radioScannerProvider).stopScan();
    await _run(
      // frequencyMHz / txPowerDbm: merged with meshcore/mc-services.
      () => _service.applyToBase(
        device,
        preset: _preset!,
        beaconSecs: _beaconSecs,
        rename: _rename,
        onStep: _onStep,
        frequencyMHz: _mcFrequency,
        txPowerDbm: _mcTxPower,
        allowRemoteChanges: _allowRemote,
        confirmReplaceAdminKey: _confirmReplaceAdminKey,
      ),
      _meshCore
          ? (known
              ? 'Base settings changed. Now apply the same settings to this '
                  'node (step 2).'
              : 'Base node set up. Now apply the same settings to this '
                  'node (step 2).')
          : known
              ? 'Base settings changed; it is restarting. Now apply the same '
                  'preset to this node (step 2).'
              : 'Base node set up and restarting. Now apply the same preset '
                  'to this node (step 2).',
      target: _targetName(device, RadioRole.base),
    );
  }

  /// Set up the connected radio as [role].
  Future<void> _applyToConnected(RadioRole role) async {
    if (!await _ensureRegion(
        again: 'tap "${_applyLabel(ref.read(meshRadioProvider), role)}" '
            'again')) {
      return;
    }
    if (role == RadioRole.base) {
      await _askLocationForBase();
      if (!mounted) return;
    }
    final radio = ref.read(meshRadioProvider);
    final change = _alreadySetUp(radio, role);
    if (!await _confirm(
        change
            ? 'Change ${radio.displayName}\'s settings '
                '(${role.label.toLowerCase()})?'
            : 'Set up ${radio.displayName} as ${role.label.toLowerCase()}?',
        role: role,
        change: change,
        swap: _swapWarning(role,
            nodeNum: radio.myNodeId, deviceId: radio.descriptor?.id),
        grantKnown: _service.mobileKeyKnown(secondLink: false))) {
      return;
    }
    final meshCore = _meshCore;
    await _run(
      // frequencyMHz / txPowerDbm: merged with meshcore/mc-services.
      () => _service.applyToConnected(
        role,
        preset: _preset!,
        beaconSecs: _beaconSecs,
        rename: _rename,
        onStep: _onStep,
        frequencyMHz: _mcFrequency,
        txPowerDbm: _mcTxPower,
        allowRemoteChanges: _allowRemote,
        confirmReplaceAdminKey: _confirmReplaceAdminKey,
      ),
      meshCore
          ? switch ((role, change)) {
              (RadioRole.base, true) => 'Base settings changed. If the '
                  'mobile uses different settings, apply the same ones to it '
                  '(step 2).',
              (RadioRole.base, false) => 'Base set up. Now find the node '
                  'you\'ll carry (step 2); the phone switches to it.',
              (RadioRole.mobile, true) => 'Settings changed.',
              (RadioRole.mobile, false) => 'Applied to this node.',
            }
          : switch ((role, change)) {
              (RadioRole.base, true) =>
                'Base settings changed; it is restarting. If the mobile uses a '
                    'different preset, apply the same one to it (step 2).',
              (RadioRole.base, false) =>
                'Base set up and restarting. Now find the node you\'ll carry '
                    '(step 2); the phone switches to it.',
              (RadioRole.mobile, true) =>
                'Settings changed. Your node is restarting; the app connects to '
                    'it again on its own.',
              (RadioRole.mobile, false) =>
                'Applied. Your node is restarting; the app connects to it again '
                    'on its own (the status pill at the top of the Live tab shows '
                    'when).',
            },
      target: radio.displayName,
    );
    // Base flow: keep showing step 2 while the base reboots.
    if (role == RadioRole.base && mounted) {
      setState(() => _chooseRole(RadioRole.base));
    }
  }

  /// Base flow, step 2: connect the phone to the mobile and set it up.
  Future<void> _switchToMobile(RadioDescriptor device) async {
    final known = ref.read(radioRolesProvider).roleOfDevice(device.id) ==
        RadioRole.mobile;
    if (!await _confirm(
        known
            ? 'Change ${_deviceName(device)}\'s settings (mobile)?'
            : 'Set up ${_deviceName(device)} as mobile?',
        role: RadioRole.mobile,
        change: known,
        swap: _swapWarning(RadioRole.mobile, deviceId: device.id))) {
      return;
    }
    await ref.read(radioScannerProvider).stopScan();
    final meshCore = _meshCore;
    await _run(
      // frequencyMHz / txPowerDbm: merged with meshcore/mc-services.
      () => _service.switchToAndApplyMobile(
        device,
        preset: _preset!,
        rename: _rename,
        allowRemoteChanges: _allowRemote,
        confirmReplaceAdminKey: _confirmReplaceAdminKey,
        onStep: _onStep,
        frequencyMHz: _mcFrequency,
        txPowerDbm: _mcTxPower,
      ),
      meshCore
          ? 'Both nodes are set up. Your phone is connected to the mobile '
              'node.'
          : 'Both nodes are set up. Your phone is paired with the mobile '
              'node and connects to it once it has restarted.',
      target: _targetName(device, RadioRole.mobile),
      starting: 'Switching the phone to the mobile node…',
      onFailure: RadioSetupScreen.mobileNotSetUpNote,
    );
    // The mobile's own key turned out newer than the one the base was
    // just given: not "both set up" (the banner says what to do).
    if (mounted &&
        _success != null &&
        ref.read(staleNodeKeyProvider)?.holderRole == RadioRole.base) {
      setState(() => _success = 'The mobile node is set up. The base node '
          'still has its old key: see the warning at the top.');
    }
  }

  /// Scan results, tagged with their protocol and any role they already
  /// have. A radio speaking another protocol than the connected one is
  /// listed but can't be picked: the two radios could never hear each
  /// other.
  List<Widget> _scanResults(RadioRoles roles, RadioProtocol connected,
      void Function(RadioDescriptor) onTap) {
    if (_scanned && !_scanning && _results.isEmpty && _error == null) {
      // Nothing found: say so, and what usually fixes it (first-run
      // assessment 2026-11-15: the button simply came back).
      final theme = Theme.of(context);
      return [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'No other node found. Check that your second node is switched '
            'on, next to the phone, and not connected to another phone or '
            'app (close the Meshtastic or MeshCore app). Then scan again.',
            key: const ValueKey('setup-scan-empty'),
            style: TextStyle(color: theme.status.warning),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('setup-scan-again'),
            onPressed: (_working || _mcInvalid) ? null : _scan,
            icon: const Icon(Icons.refresh),
            label: const Text('Scan again'),
          ),
        ),
      ];
    }
    return [
      for (final r in _results)
        ListTile(
          key: ValueKey('setup-result-${r.id}'),
          leading: const Icon(Icons.router),
          title: Text(r.name.isNotEmpty ? r.name : 'Unnamed node'),
          subtitle: Text(r.protocol == connected
              ? 'Tap to set up this node'
              : 'Speaks ${protocolLabel(r.protocol)}: the base and mobile '
                  'must match'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ProtocolTag(r.protocol),
              if (roles.roleOfDevice(r.id) case final role?) ...[
                const SizedBox(width: 4),
                RoleChip(role),
              ] else if (roles.relayOfDevice(r.id) case final relay?) ...[
                const SizedBox(width: 4),
                RelayChip(relay),
              ],
            ],
          ),
          enabled: !_working && r.protocol == connected,
          onTap: () => onTap(r),
        ),
    ];
  }

  /// The connected radio's region, with a button to set or change it. A
  /// new radio has none, and setup would otherwise fall back to US.
  Widget _regionRow(MeshRadio radio, bool linkReady) {
    final meshtastic = radioAs<MeshtasticRadio>(radio);
    final unset = meshtastic != null && meshtastic.regionUnset;
    final region = MeshtasticRegions.byCode(radio.regionName);
    return Row(
      children: [
        Expanded(
          child: Text(
            unset
                ? 'Region: not set — pick one before setting up'
                : 'Region: ${region?.code ?? (radio.regionName.isEmpty ? 'not set' : radio.regionName)}',
            style: TextStyle(color: unset ? context.status.warning : null),
          ),
        ),
        if (meshtastic != null)
          TextButton(
            // Rarely needed once set: keep it quiet unless it's missing.
            style: unset
                ? null
                : TextButton.styleFrom(
                    foregroundColor:
                        Theme.of(context).colorScheme.onSurfaceVariant,
                    visualDensity: VisualDensity.compact,
                    textStyle: Theme.of(context).textTheme.bodySmall,
                  ),
            onPressed: _working || !linkReady
                ? null
                : () async {
                    if (await showRegionDialog(context, meshtastic,
                            newRadio: unset) &&
                        mounted) {
                      setState(() {
                        _error = null;
                        _success = 'Region set. Your node is restarting '
                            'and the app reconnects on its own.';
                        _markApplied();
                      });
                    }
                  },
            child: Text(unset ? 'Set region' : 'change'),
          ),
      ],
    );
  }

  /// Before writing settings: a radio without a region gets one chosen
  /// now instead of silently becoming US. Setting it restarts the radio,
  /// so the setup itself waits for the user to tap again once it's back.
  /// [again]: what to tap once the node is back, named.
  Future<bool> _ensureRegion({required String again}) async {
    final live = ref.read(meshRadioProvider);
    final meshCore = radioAs<MeshCoreRadio>(live);
    if (meshCore != null) {
      if (!meshCore.onFactoryRadioDefault) return true;
      if (await showMeshCoreRegionDialog(context, meshCore, newRadio: true) &&
          mounted) {
        setState(() {
          _error = null;
          _success = 'Region set. Your node is restarting. Once it has '
              'reconnected, $again.';
          _markApplied();
        });
      }
      return false;
    }
    final radio = radioAs<MeshtasticRadio>(live);
    if (radio == null || !radio.regionUnset) return true;
    if (await showRegionDialog(context, radio, newRadio: true) && mounted) {
      setState(() {
        _error = null;
        _success = 'Region set. Your node is restarting. Once it has '
            'reconnected, $again.';
        _markApplied();
      });
    }
    return false;
  }

  /// MeshCore: what the connected radio is on now.
  List<Widget> _meshCoreState(MeshRadio radio, RadioRole role, bool linkReady) {
    final theme = Theme.of(context);
    final status = theme.status;
    final p = radio.currentPreset;
    final mhz = _radioMHz(radio);
    // Each part stays on one line; a narrow screen wraps between parts,
    // never inside "62.5 kHz" or "22 dBm" (Andy 2026-11-30).
    final settings = [
      if (p != null) modulationLabel(p.sf, p.bwKHz, p.cr),
      if (mhz > 0) '${formatFrequencyMHz(mhz)} MHz',
      if (txPowerLabel(radio.radioSettings?.txPowerDbm) case final tx?) tx,
    ].map(keepTogether).join('\u00A0· ');
    final mod = _radioMod(radio);
    final relays = radio.capabilities.canRelay;
    return [
      Text(
        settings.isEmpty ? 'Radio settings: unknown' : settings,
        key: const ValueKey('mc-settings'),
        style: theme.readout.value,
      ),
      if (mod != null && !_mcFactory(radio))
        Text('Range setting: ${mod.name}', style: theme.textTheme.bodyMedium),
      RadioFirmwareLine(radio: radio),
      if (_mcFactory(radio))
        Row(
          children: [
            Expanded(
              child: Text(
                'Region: not set (MeshCore\'s factory setting) — pick one '
                'before setting up',
                key: const ValueKey('mc-region-unset'),
                style: TextStyle(color: status.warning),
              ),
            ),
            TextButton(
              key: const ValueKey('mc-set-region'),
              onPressed: _working || !linkReady
                  ? null
                  : () async {
                      final mc = radioAs<MeshCoreRadio>(radio);
                      if (mc != null &&
                          await showMeshCoreRegionDialog(context, mc,
                              newRadio: true) &&
                          mounted) {
                        setState(() {
                          _error = null;
                          _success = 'Region set. Your node is restarting '
                              'and the app reconnects on its own.';
                          _markApplied();
                        });
                      }
                    },
              child: const Text('Set region'),
            ),
          ],
        )
      else
        Text(
          radio.onPublicChannel
              ? 'On your community mesh'
                  '${radio.regionName.isEmpty ? '' : ' (${radio.regionName})'}. '
                  'Setup moves it to the private test frequency.'
              : 'On the private test frequency.',
          key: const ValueKey('mc-public'),
          style:
              TextStyle(color: radio.onPublicChannel ? status.warning : null),
        ),
      if (role == RadioRole.base && linkReady && relays != null)
        Text(
          relays
              ? '✓ Relays, so it answers link checks'
              : 'Not relaying yet: setting it up as base turns relaying on',
          style: TextStyle(color: relays ? status.ok : status.warning),
        ),
    ];
  }

  /// MeshCore: the range setting (one of the community modulations, by
  /// airtime), the band's relay frequency and transmit power.
  List<Widget> _meshCoreControls(MeshRadio radio, TextStyle? hint) {
    final theme = Theme.of(context);
    final band = _band(radio);
    final f = double.tryParse(_freqController.text.trim());
    final meshMod = radio.onPublicChannel ? _radioMod(radio) : null;
    final mono = theme.readout.value.copyWith(fontWeight: FontWeight.w400);
    final small = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    String airtime(MeshCoreModulation m) => AirtimeExplainer.formatAirtime(
        AirtimeModel.probeAirtimeMsFor(m.radioPreset,
            protocol: RadioProtocol.meshcore));
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
              child:
                  _meshCoreModDropdown(radio, meshMod, mono, small, airtime)),
          InfoButton(
              key: const ValueKey('range-info'),
              title: 'Range setting',
              body: _rangeInfo(true)),
        ],
      ),
      const SizedBox(height: 12),
      ..._meshCoreFrequencyAndPower(radio, band, f, mono, small, theme),
    ];
  }

  Widget _meshCoreModDropdown(
      MeshRadio radio,
      MeshCoreModulation? meshMod,
      TextStyle mono,
      TextStyle? small,
      String Function(MeshCoreModulation) airtime) {
    final theme = Theme.of(context);
    return DropdownButtonFormField<MeshCoreModulation>(
      key: ValueKey('mc-mod-${_mcMod?.id}'),
      initialValue: _mcMod,
      isExpanded: true,
      itemHeight: null,
      decoration: const InputDecoration(
          labelText: 'Range setting',
          helperText: 'Longer settings reach further and allow fewer '
              'link checks per minute',
          helperMaxLines: 4),
      selectedItemBuilder: (_) => [
        for (final m in MeshCoreModulations.all)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${m.name} · '
              '${modulationLabel(m.spreadingFactor, m.bandwidthKHz, m.codingRate)}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      items: [
        for (final m in MeshCoreModulations.all)
          DropdownMenuItem(
            value: m,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          m == meshMod
                              ? '${m.name} · same as your mesh'
                              : m.name,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                      Text('≈${airtime(m)}', style: mono),
                    ],
                  ),
                  Text(
                    modulationLabel(
                        m.spreadingFactor, m.bandwidthKHz, m.codingRate),
                    style: mono.copyWith(fontSize: 12),
                  ),
                  Text(meshCoreCommunitiesLabel(m, first: radio.regionName),
                      style: small),
                ],
              ),
            ),
          ),
      ],
      onChanged: _working ? null : _onMcModChanged,
    );
  }

  List<Widget> _meshCoreFrequencyAndPower(MeshRadio radio, MeshCoreBand band,
      double? f, TextStyle mono, TextStyle? small, ThemeData theme) {
    return [
      // ─── Test frequency: one right answer per band ───
      // The frequency on its own line with Other… beside it, and what it
      // is on the line under (Andy 2026-11-30: the one-line version wrapped
      // mid-phrase on a phone).
      Text('Test frequency', style: small),
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              '${formatFrequencyMHz(band.clientRepeatMHz)} MHz',
              key: const ValueKey('mc-frequency-line'),
              style: mono,
            ),
          ),
          if (!_freqOther)
            TextButton(
              key: const ValueKey('mc-frequency-other'),
              onPressed:
                  _working ? null : () => setState(() => _freqOther = true),
              child: const Text('Other…'),
            ),
        ],
      ),
      Text(
          keepTogether('The relay frequency for ${band.label} radios.',
              wordsOnly: false),
          key: const ValueKey('mc-frequency-note'),
          style: small),
      if (_freqOther) ...[
        const SizedBox(height: 4),
        TextField(
          key: const ValueKey('mc-frequency'),
          controller: _freqController,
          enabled: !_working,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Test frequency (MHz)',
            errorText: _freqError,
            helperText: 'The base relays, and so answers link checks, only '
                'on 433.000, 869.495 or 918.000 MHz.',
            helperMaxLines: 4,
          ),
          onChanged: (_) => setState(() {}),
        ),
        if (f != null && _freqError == null && !isClientRepeatFrequency(f))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Not a relay frequency: a base on it can\'t answer link checks.',
              key: const ValueKey('mc-freq-warning'),
              style: TextStyle(color: theme.status.warning),
            ),
          ),
      ],
      const SizedBox(height: 12),
      // ─── TX power: a stepper on the field ───
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('mc-power'),
              controller: _powerController,
              enabled: !_working,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'TX power (dBm)',
                errorText: _powerError,
                helperText: 'Up to 22; the radio limits it to what it '
                    'supports. Empty keeps its own.',
                helperMaxLines: 4,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          IconButton(
            key: const ValueKey('mc-power-down'),
            tooltip: 'Lower power',
            onPressed: _working ? null : () => _nudgePower(radio, -1),
            icon: const Icon(Icons.remove),
          ),
          IconButton(
            key: const ValueKey('mc-power-up'),
            tooltip: 'Raise power',
            onPressed: _working ? null : () => _nudgePower(radio, 1),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    ];
  }

  /// The remote-changes switch (Meshtastic only), and when the base holds
  /// the mobile's key already, a row to take it back out.
  List<Widget> _remoteAdminControls(RadioRoles roles, TextStyle? hint) {
    final granted = roles.remoteAdminGrantedNode;
    return [
      SwitchListTile(
        key: const ValueKey('allow-remote'),
        contentPadding: EdgeInsets.zero,
        value: _allowRemote,
        onChanged: _working ? null : (v) => setState(() => _allowRemote = v),
        title: const Row(
          children: [
            Flexible(child: Text(remoteAdminSwitchTitle)),
            InfoButton(
              key: ValueKey('allow-remote-info'),
              title: 'Remote changes',
              body: remoteAdminSwitchSubtitle,
            ),
          ],
        ),
      ),
      if (granted != null)
        ListTile(
          key: const ValueKey('revoke-remote'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.key_off_outlined),
          title: const Text('The mobile node can change the base from a '
              'distance'),
          subtitle: Text(
              'Its key is in the base node\'s admin list. Stop '
              'allowing it to take the key back out (the phone connects to '
              'the base, which restarts).',
              style: hint),
          trailing: TextButton(
            onPressed: _working ? null : _revokeRemote,
            child: const Text('Stop allowing'),
          ),
        ),
      if (granted != null)
        ListTile(
          key: const ValueKey('open-remote-change'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.settings_remote_outlined),
          title: Row(
            children: [
              const Flexible(child: Text('Change the base from here')),
              if (!(ref.watch(isProProvider).value ?? false)) ...[
                const SizedBox(width: 6),
                const ProTag(),
              ],
            ],
          ),
          subtitle: Text(
              'Its range setting or TX power, over the mesh, without '
              'walking to it.',
              style: hint),
          trailing: const Icon(Icons.chevron_right),
          onTap: _working
              ? null
              : () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const RemoteBaseChangeScreen())),
        ),
    ];
  }

  /// Why "Change the base from here" can't be offered, once a base is
  /// recorded: MeshCore has no remote admin, and a Meshtastic base needs the
  /// mobile's key first. Null when there is no base yet or it is granted
  /// (the live row above covers that).
  String? _remoteChangeUnavailable(RadioRoles roles, bool meshCore,
      {bool canAllow = false}) {
    if (roles.nodeOf(RadioRole.base) == null) return null;
    if (meshCore) {
      return 'MeshCore nodes can\'t be changed over the mesh. Take the phone '
          'to the base node and change it here over Bluetooth.';
    }
    if (roles.remoteAdminGrantedNode != null) return null;
    if (canAllow) {
      return 'The base node doesn\'t hold the mobile node\'s key yet. Take '
          'the phone to the base node and tap Allow (the base restarts).';
    }
    return 'The base node doesn\'t hold the mobile node\'s key yet. Turn on '
        '"$remoteAdminSwitchTitle" and set up the base again (at the base, '
        'over Bluetooth).';
  }

  /// The grant can be given from here: a Meshtastic phone connected to the
  /// recorded mobile, and the base's Bluetooth id known.
  bool _canAllowRemote(
          RadioRoles roles, MeshRadio radio, bool meshCore, bool linkReady) =>
      !meshCore &&
      linkReady &&
      roles.remoteAdminGrantedNode == null &&
      roles.roleOf(radio) == RadioRole.mobile &&
      roles.deviceOf(RadioRole.base) != null;

  /// The same row as when it's granted, greyed out, with the reason; with
  /// an Allow button when the grant can be given now (a base set up first
  /// never got the mobile's key).
  Widget _remoteChangeUnavailableRow(String why, TextStyle? hint,
          {bool canAllow = false}) =>
      ListTile(
        key: const ValueKey('remote-change-unavailable'),
        contentPadding: EdgeInsets.zero,
        enabled: false,
        leading: const Icon(Icons.settings_remote_outlined),
        title: const Text('Change the base from here'),
        subtitle: Text(why, style: hint),
        trailing: canAllow
            ? TextButton(
                key: const ValueKey('allow-remote-now'),
                onPressed: _working ? null : _allowRemoteNow,
                child: const Text('Allow'),
              )
            : null,
      );

  /// Give the base the mobile's key now, over a second connection.
  Future<void> _allowRemoteNow() async {
    final id = ref.read(radioRolesProvider).deviceOf(RadioRole.base);
    if (id == null) return;
    await _run(
      () async {
        await _service.grantRemoteAdminAtBase(
          RadioDescriptor(id: id, name: 'Base node'),
          onStep: _onStep,
          confirmReplaceAdminKey: _confirmReplaceAdminKey,
        );
        // Older firmware returns without granting: not a success.
        if (ref.read(radioRolesProvider).remoteAdminGrantedNode == null) {
          throw StateError('This base node can\'t be changed from a '
              'distance (its firmware is too old)');
        }
      },
      'The mobile node can now change the base from a distance.',
      target: 'the base node',
    );
  }

  Future<void> _revokeRemote() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Stop remote changes?'),
        content: const Text('This takes the mobile node\'s key out of the '
            'base node\'s admin list, so it can no longer change the base '
            'from a distance. The base must be near the phone; it restarts. '
            'Guided tests then change the base over Bluetooth.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Stop allowing'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() => _service.revokeRemoteAdminAtBase(onStep: _onStep),
        'The mobile node can no longer change the base from a distance.',
        target: 'the base node');
  }

  /// Asked mid-setup when the base already holds the most admin keys the
  /// firmware allows. Skipping (the default) leaves its list alone.
  Future<bool> _confirmReplaceAdminKey(String oldestKey) async {
    if (!mounted) return false;
    final replace = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('The base node\'s admin list is full'),
        content: Text('It already has 3 admin keys, so the mobile node\'s '
            'key does not fit. Replacing the oldest one ($oldestKey) takes '
            'admin access away from whatever node or app holds it. Skip to '
            'leave the list as it is: guided tests then change the base over '
            'Bluetooth.'),
        actions: [
          TextButton(
            key: const ValueKey('replace-admin-key'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Replace oldest'),
          ),
          FilledButton(
            key: const ValueKey('skip-admin-key'),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Skip'),
          ),
        ],
      ),
    );
    return replace == true;
  }

  /// The primary (filled) style goes to the next step only; the other
  /// step is outlined, so the brightest control is the thing to do now.
  Widget _stepButton({
    required bool primary,
    required VoidCallback? onPressed,
    required IconData icon,
    required String label,
    Key? key,
  }) =>
      primary
          ? FilledButton.icon(
              key: key,
              onPressed: onPressed,
              icon: Icon(icon),
              label: Text(label))
          : OutlinedButton.icon(
              key: key,
              onPressed: onPressed,
              icon: Icon(icon),
              label: Text(label));

  Widget _findButton(String label, {required bool primary}) => _stepButton(
        primary: primary,
        onPressed: (_scanning || _working || _mcInvalid)
            ? null
            : () {
                _relayScan = false;
                _scan();
              },
        icon: Icons.bluetooth_searching,
        label: _scanning ? 'Scanning…' : label,
      );

  /// What the range setting is, behind its ⓘ.
  static String _rangeInfo(bool meshCore) => meshCore
      ? 'Each range setting is one of the modulations MeshCore communities '
          'use, fastest link check first. Longer settings reach further but '
          'stay on air longer, so the mobile can check the link less often. '
          'The base and the mobile must use the same one to hear each '
          'other.\n\n'
          'To test other settings: bring the base back, pick them, apply to '
          'both, then start a new session. Each session records the settings '
          'it used.'
      : 'Meshtastic calls this the modem preset. Slower presets reach '
          'further, but each packet stays on air longer, so pings and the '
          'base beacon go out less often. The base and the mobile must use '
          'the same one to hear each other; only the presets your region '
          'allows are listed.\n\n'
          'To test another range preset: bring the base back, pick the '
          'preset, apply to both, then start a new session. Each session '
          'records the preset it used.';

  /// The beacon's ⓘ: what it is, then the airtime explainer.
  Widget _beaconInfo(BuildContext context, bool meshCore) {
    final preset = _preset;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          meshCore
              ? 'While a session records, the mobile checks the link to the '
                  'base on this timer and records how well each check is '
                  'heard both ways. Nothing is written to the base.'
              : 'The base sends a small signal on this timer (device '
                  'telemetry or a numbered beacon message, picked from its '
                  'firmware when you apply; telemetry goes out at most once '
                  'a minute) and the mobile measures each one it hears. Your '
                  'pings come on top of it.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (preset != null) ...[
          const SizedBox(height: 12),
          AirtimeExplainer.forPreset(preset,
              inline: true,
              protocol:
                  meshCore ? RadioProtocol.meshcore : RadioProtocol.meshtastic),
        ],
      ],
    );
  }

  /// Helper under the beacon interval: what one beacon costs and the
  /// shortest interval offered, e.g. "≈0.2 s of air per beacon · shortest
  /// interval 5 s" ("per link check" on MeshCore, where the beacon is the
  /// mobile's trace).
  String? _airtimeLine() {
    final p = _preset;
    if (p == null) return null;
    final protocol =
        _meshCore ? RadioProtocol.meshcore : RadioProtocol.meshtastic;
    final air = AirtimeExplainer.formatAirtime(
        AirtimeModel.beaconAirtimeMsFor(p, protocol: protocol));
    final rec = _recommendedBeaconChoice(p);
    final faster = _beaconSecs > 0 && _beaconSecs < rec;
    return '≈$air of air per ${_meshCore ? 'link check' : 'beacon'} · '
        'recommended every ${AppConstants.formatSeconds(rec)}'
        '${faster ? ' · faster than recommended' : ''}';
  }

  /// Under a failure that came before anything was written: say nothing
  /// changed, why a connect usually fails, and offer to try again.
  List<Widget> _nothingChanged(TextStyle? hint) {
    if (_error == null || _retry == null) return const [];
    final connect = _connectingNow;
    return [
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          connect
              ? 'Nothing was changed on $_target. Check that it is switched '
                  'on, next to the phone, and not connected to another phone '
                  'or app.'
              : 'Nothing was changed on $_target.',
          key: const ValueKey('setup-nothing-changed'),
        ),
      ),
      if (connect)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(pinHint, style: hint),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const ValueKey('setup-try-again'),
          onPressed: _working ? null : _retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Try again'),
        ),
      ),
    ];
  }

  /// Both nodes are set up and the connected one is one of them (or is
  /// restarting): the screen's job is done.
  bool _finished(RadioRoles roles, MeshRadio radio, bool linkReady) =>
      !_working &&
      _error == null &&
      _bothSetUp(roles) &&
      ref.watch(staleNodeKeyProvider) == null &&
      (!linkReady || roles.roleOf(radio) != null);

  /// The end of Node Setup: what comes next, and a way back to it.
  Widget _doneBlock(ThemeData theme) => Padding(
        key: const ValueKey('setup-finished'),
        padding: const EdgeInsets.only(bottom: 20),
        child: PanelSurface(
          headerLeft: 'Node Setup',
          headerRight: 'Done',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: panelGutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ProcedureList(padded: false, steps: [
                  ProcedureStep(
                      number: '1',
                      label: 'Base node',
                      status: 'OK',
                      statusKind: ProcedureStatus.ok),
                  ProcedureStep(
                      number: '2',
                      label: 'Mobile node',
                      status: 'OK',
                      statusKind: ProcedureStatus.ok),
                ]),
                const SizedBox(height: 12),
                Text(
                    'Both nodes are set up. Next: make a map and start a '
                    'session.',
                    style: PanelText.body(context).copyWith(fontSize: 14)),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const ValueKey('setup-done'),
                  onPressed: () {
                    // The Coverage tab, where maps are made.
                    ref.read(mainTabProvider.notifier).state = 1;
                    Navigator.of(context).popUntil((r) => r.isFirst);
                  },
                  icon: const Icon(Icons.check),
                  label: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final linkState = ref.watch(meshLinkStateProvider).valueOrNull;
    final radio = ref.watch(meshRadioProvider);
    final meshCore = radio.protocol == RadioProtocol.meshcore;
    final roles = ref.watch(radioRolesProvider);
    // Another node connected since the role was picked (e.g. the second
    // node after a failed step 2): its role is worked out afresh.
    final connectedId = radio.descriptor?.id;
    if (connectedId != null && !_working) {
      if (_roleChoiceFor == null) {
        _roleChoiceFor = connectedId;
      } else if (_roleChoiceFor != connectedId) {
        _roleChoice = null;
        _roleChoiceFor = connectedId;
        _results = [];
        _scanned = false;
      }
    }
    final role = _connectedRole(radio);
    // Base flow step 2 doesn't need the (rebooting) base connected.
    final baseStep2 = role == RadioRole.base &&
        _roleChoice == RadioRole.base &&
        roles.roleOf(radio) == RadioRole.base;
    final ready = linkState == RadioConnectionState.ready || baseStep2;
    final service = _service;
    final linkReady = linkState == RadioConnectionState.ready;
    // Down, then back after the apply: the hold is over.
    if (!linkReady) {
      _linkDropped = true;
    } else if (_linkDropped) {
      _linkDropped = false;
      _appliedAt = null;
    }
    final settling = _appliedAt != null &&
        DateTime.now().difference(_appliedAt!) < RadioSetupScreen.settleFor;
    // Only the presets the firmware accepts in this region (EU_868: no
    // 500 kHz; EU_866: LITE_*; EU_N_868: NARROW_*).
    final offered = MeshtasticPresets.presetsForRegion(service.regionName,
        firmwareVersion: radio.capabilities.firmwareVersion);

    // A radio of the other protocol starts the choice over.
    if (ready && _presetProtocol != radio.protocol) {
      _presetProtocol = radio.protocol;
      _preset = null;
      _mcMod = null;
    }
    // MeshCore: prefill from the radio once. Meshtastic: pick (or, once
    // the region changed, re-pick) a preset the region allows, the radio's
    // own if it is one, else the region's default.
    if (meshCore) {
      if (ready && _mcMod == null) _initMeshCore(radio);
    } else if (ready &&
        (_preset == null || (linkReady && !offered.contains(_preset)))) {
      final current = radio.currentPreset;
      _preset = offered.contains(current)
          ? current
          : MeshtasticPresets.defaultForRegion(service.regionName);
      _fitBeacon();
    }
    final matches =
        linkReady && _preset != null && service.mobileMatches(_preset!);
    final theme = Theme.of(context);
    // Explanatory text under a control: body size, soft ink.
    final TextStyle hint = PanelText.body(context);

    final c = PanelColors.of(context);
    final finished = _finished(roles, radio, linkReady);
    // The progress log as numbered steps: done ones OK, the one under way
    // lit, the last one FAIL when the job failed.
    final progress = <Widget>[
      if (_working && _log.isEmpty && _starting != null)
        StepLogRow(
          number: 1,
          text: _starting!,
          state: StepLogState.current,
          textKey: const ValueKey('setup-starting'),
        ),
      for (var i = 0; i < _log.length; i++)
        StepLogRow(
          number: i + 1,
          text: _log[i],
          state: i < _log.length - 1
              ? StepLogState.done
              : _working
                  ? StepLogState.current
                  : _error != null
                      ? StepLogState.failed
                      : StepLogState.done,
        ),
      if (_working && _connectingNow)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: KeyedNote(
              textKey: const ValueKey('setup-pin-hint'),
              title: 'PIN',
              text: pinHint),
        ),
      if (_working)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: LinearProgressIndicator(),
        ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Container(
            decoration: BoxDecoration(
              color: c.danger.withValues(alpha: 0.07),
              border: Border(
                left: BorderSide(color: c.danger, width: 3),
                top: BorderSide(color: c.danger),
                right: BorderSide(color: c.danger),
                bottom: BorderSide(color: c.danger),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(11, 8, 10, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('FAILED',
                    style: PanelText.silkscreen(context, color: c.danger)
                        .copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2)),
                const SizedBox(height: 3),
                Text(_error!,
                    style: PanelText.body(context, color: c.legend)
                        .copyWith(fontWeight: FontWeight.w600)),
                if (_errorDetail != null) ...[
                  TextButton(
                    key: const ValueKey('setup-error-details'),
                    style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 40),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    onPressed: () =>
                        setState(() => _showErrorDetail = !_showErrorDetail),
                    child: Text(_showErrorDetail ? 'Hide details' : 'Details'),
                  ),
                  if (_showErrorDetail)
                    SelectableText(
                      _errorDetail!,
                      key: const ValueKey('setup-error-detail-text'),
                      style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: ReadoutStyles.monoFamily,
                          fontSize: 11,
                          color: c.body),
                    ),
                ],
                if (_failedMidway)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      meshCore
                          ? '${_capitalized(_target)} may be '
                              'half-configured. Use Backups → Restore or '
                              'run Node Setup again.'
                          : '${_capitalized(_target)} may be '
                              'half-configured. Power-cycle it, then use '
                              'Backups → Restore or run Node Setup again.',
                      key: const ValueKey('setup-half-configured'),
                      style: PanelText.body(context, color: c.fix)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  )
                else
                  ..._nothingChanged(hint),
                if (_failureNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _failureNote!,
                      key: const ValueKey('setup-failure-note'),
                      style: PanelText.body(context, color: c.fix)
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ),
        ),
      if (_success != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: KeyLed(on: true, color: c.ok),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_success!,
                    style: PanelText.body(context, color: c.ok)
                        .copyWith(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Node Setup')),
      body: PanelControlsTheme(
        child: WideColumn(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  'You need two nodes: one stays put (the base) and one you '
                  'carry (the mobile). This puts both on a private test '
                  'channel.',
                  style: PanelText.body(context).copyWith(fontSize: 14),
                ),
              ),
              // One node holds an old key for the other: pings would be
              // refused, so the setup is not done whatever the roles say.
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: StaleKeyBanner(),
              ),
              if (!ready)
                _SetupCard(
                  title: 'Connect',
                  children: [
                    if (settling) ...[
                      // One calm line through the reboot; the log and the
                      // success line (which says the app reconnects on its
                      // own) follow below. No Connect button: the radio
                      // comes back by itself, and a tap here would only get
                      // in its way.
                      Text(
                        'Restarting. Waiting for the node to come back…',
                        key: const ValueKey('setup-settling'),
                        style: hint,
                      ),
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: LinearProgressIndicator(),
                      ),
                    ] else if (linkState == RadioConnectionState.reconnecting ||
                        linkState == RadioConnectionState.configuring)
                      Text('Waiting for your node to reconnect over Bluetooth…',
                          style: PanelText.body(context, color: c.fix))
                    else ...[
                      Text(
                        'Connect to one of your nodes. You choose here whether '
                        'it is the base or the mobile.',
                        style: PanelText.body(context, color: c.fix),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        key: const ValueKey('setup-connect'),
                        onPressed: () =>
                            showConnectDialog(context, askAboutBase: false),
                        icon: const Icon(Icons.bluetooth_searching),
                        label: const Text('Connect a node'),
                      ),
                    ],
                  ],
                )
              else ...[
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: SetupMismatchBanner(),
                ),
                _whoCard(radio, roles, role, meshCore, linkReady, matches),
                _settingsCard(
                    radio, roles, role, meshCore, linkReady, offered, hint),
                _applyCard(radio, roles, role, meshCore, linkReady, baseStep2,
                    service, hint),
                if (_bothSetUp(roles))
                  KeyedSubtree(
                    key: _relayCardKey,
                    child: _relayCard(radio, roles, meshCore, linkReady, hint),
                  ),
              ],

              // ─── Progress ───
              if (progress.isNotEmpty)
                _SetupCard(
                  title: _working
                      ? 'Applying'
                      : _error != null
                          ? 'Stopped'
                          : 'Log',
                  children: progress,
                ),
              if (finished) _doneBlock(theme),
              // ─── Undo and backups (the backups have their own screen) ───
              PanelSurface(
                headerLeft: 'Undo',
                screws: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: panelGutter),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RestoreOriginalButton(
                        key: _putBackKey,
                        asLink: true,
                        onlyWhen: _service.isOnTestChannel,
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const ValueKey('setup-backups'),
                          onPressed: _showBackups,
                          icon: const Icon(Icons.save_alt),
                          label: const Text('Backups…'),
                        ),
                      ),
                      if (_hasTestMesh(roles))
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            key: const ValueKey('setup-put-back-mesh'),
                            onPressed: _working ? null : _openPutBack,
                            icon: const Icon(Icons.restore),
                            label: const Text('Put the test mesh back…'),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  /// Card 1: which radio is connected, what it is on now, and whether it
  /// is the mobile or the base.
  Widget _whoCard(MeshRadio radio, RadioRoles roles, RadioRole role,
      bool meshCore, bool linkReady, bool matches) {
    final theme = Theme.of(context);
    final status = theme.status;
    return _SetupCard(
      key: const ValueKey('setup-card-who'),
      title: 'Role',
      step: 1,
      children: [
        LcdReadout(
          big: radio.displayName,
          lamps: [
            Lamp(
                label: 'Link',
                on: linkReady,
                semanticValue: linkReady ? 'connected' : 'not connected'),
            Lamp(
                label: 'Test ch',
                on: matches,
                semanticValue: matches ? 'on the test channel' : 'not yet'),
          ],
          semanticLabel: 'Connected: ${radio.displayName}',
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text('Connected: ${radio.displayName}',
                  style: PanelText.legend(context, size: 13)
                      .copyWith(letterSpacing: 0.3)),
            ),
            if (roles.roleOf(radio) != null)
              RoleChip(roles.roleOf(radio)!)
            else if (roles.relayOf(radio) case final relay?)
              RelayChip(relay),
            // Switch to the other radio without leaving this screen.
            TextButton(
              key: const ValueKey('setup-switch-radio'),
              onPressed: () => showConnectDialog(context, askAboutBase: false),
              child: const Text('Change'),
            ),
          ],
        ),
        DefaultTextStyle.merge(
          style: PanelText.body(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (meshCore)
                ..._meshCoreState(radio, role, linkReady)
              else ...[
                Text('Range setting: '
                    '${radio.currentPreset?.displayName ?? 'unknown'}'),
                RadioFirmwareLine(radio: radio),
                Text(
                  radio.onPublicChannel
                      ? 'Channel: public — not usable for testing'
                      : 'Channel: ${radio.primaryChannelName.isEmpty ? 'unnamed' : radio.primaryChannelName} (private)',
                  style: TextStyle(
                    color: radio.onPublicChannel ? status.warning : null,
                  ),
                ),
              ],
              if (matches)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                      meshCore
                          ? '✓ On the test frequency with this range setting'
                          : '✓ On the test channel with this preset',
                      style: TextStyle(color: PanelColors.of(context).ok)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Silkscreen('The connected node is my'),
        const SizedBox(height: 10),
        HardKeyRow(keys: [
          HardKey(
            legend: 'F1',
            title: 'Mobile',
            description: 'The one you carry, with the phone.',
            selected: role == RadioRole.mobile,
            onPressed: _working
                ? null
                : () {
                    // As the segmented control did: the lit key is a no-op.
                    if (role != RadioRole.mobile) _pickRole(RadioRole.mobile);
                  },
          ),
          HardKey(
            legend: 'F2',
            title: 'Base',
            description: 'Stays in one place while you move.',
            selected: role == RadioRole.base,
            onPressed: _working
                ? null
                : () {
                    // As the segmented control did: the lit key is a no-op.
                    if (role != RadioRole.base) _pickRole(RadioRole.base);
                  },
          ),
        ]),
      ],
    );
  }

  void _pickRole(RadioRole r) => setState(() {
        _chooseRole(r);
        _results = [];
        _scanned = false;
      });

  /// Card 2: region, range setting, beacon (and on MeshCore frequency
  /// and power). One sentence under each control; the rest behind ⓘ.
  Widget _settingsCard(
      MeshRadio radio,
      RadioRoles roles,
      RadioRole role,
      bool meshCore,
      bool linkReady,
      List<RadioPreset> offered,
      TextStyle? hint) {
    return _SetupCard(
      key: const ValueKey('setup-card-settings'),
      title: 'Settings',
      step: 2,
      children: [
        if (meshCore)
          ..._meshCoreControls(radio, hint)
        else ...[
          _regionRow(radio, linkReady),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: DropdownButtonFormField<RadioPreset>(
                  initialValue: _preset,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Range setting (modem preset)',
                      helperText:
                          'Slower settings reach further; both nodes must '
                          'match.',
                      helperMaxLines: 4),
                  items: [
                    for (final p in offered)
                      DropdownMenuItem(value: p, child: Text(_presetLabel(p))),
                  ],
                  onChanged: _working ? null : _onPresetChanged,
                ),
              ),
              InfoButton(
                  key: const ValueKey('range-info'),
                  title: 'Range setting',
                  body: _rangeInfo(false)),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                // initialValue is read once; re-key so a preset-driven bump
                // shows.
                key: ValueKey('beacon-$_preset-$_beaconSecs'),
                initialValue: _beaconSecs,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText:
                      meshCore ? 'Link check interval' : 'Base beacon interval',
                  helperText: _airtimeLine(),
                  helperMaxLines: 4,
                ),
                items: [
                  for (final s in _intervals)
                    if (_beaconAllowed(s, _preset))
                      DropdownMenuItem(
                        value: s,
                        child: Text(s == 0
                            ? 'Off'
                            : 'Every ${AppConstants.formatSeconds(s)}'),
                      ),
                ],
                onChanged: _working
                    ? null
                    : (v) => setState(() {
                          _beaconSecs = v ?? 30;
                          _beaconPicked = true;
                        }),
              ),
            ),
            InfoButton(
              key: const ValueKey('beacon-info'),
              title: meshCore ? 'Link check' : 'Base beacon',
              builder: (ctx) => _beaconInfo(ctx, meshCore),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            _beaconSummary(roles, radio, role),
            key: const ValueKey('beacon-summary'),
            style: hint,
          ),
        ),
        if (meshCore)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Nothing is written to the base for it.',
              key: const ValueKey('trace-beacon-note'),
              style: hint,
            ),
          ),
      ],
    );
  }

  /// Card 3: the two steps, in the order the role needs them (mobile: the
  /// base first, then this radio; base: this radio, then switch to the
  /// mobile). Only the next step is filled.
  Widget _applyCard(
      MeshRadio radio,
      RadioRoles roles,
      RadioRole role,
      bool meshCore,
      bool linkReady,
      bool baseStep2,
      RadioProfileService service,
      TextStyle? hint) {
    final step = PanelText.legend(context,
            size: 14, color: PanelColors.of(context).accentInk)
        .copyWith(letterSpacing: 0.6);
    final applyDisabled = _working || !linkReady || _mcInvalid;
    return _SetupCard(
      key: const ValueKey('setup-card-apply'),
      title: 'Apply',
      step: 3,
      children: [
        const Silkscreen('To be written'),
        const SizedBox(height: 8),
        ReadoutTable(rows: [
          ('Channel', '${RadioProfileService.channelName} (private)'),
          if (meshCore) ...[
            if (_mcMod case final m?) ('Range', m.name),
            (
              'Frequency',
              _mcFrequency == null
                  ? '?'
                  : '${formatFrequencyMHz(_mcFrequency!)} MHz'
            ),
            if (_mcTxPower case final p?) ('TX power', '$p dBm'),
          ] else ...[
            ('Region', service.regionName),
            if (_preset case final p?) ('Range', p.displayName),
          ],
          (
            meshCore ? 'Link check' : 'Beacon',
            _beaconSecs == 0
                ? 'Off'
                : 'Every ${AppConstants.formatSeconds(_beaconSecs)}'
          ),
          ('Names', _rename ? 'Base / mobile' : 'Kept'),
        ]),
        const SizedBox(height: 12),
        Text('Put both nodes side by side while applying.', style: hint),
        const SizedBox(height: 10),
        const PanelNote(
          kind: PanelNoteKind.caution,
          text: 'Before a node\'s first setup its settings are backed '
              'up. Applying replaces its channels and radio settings, and '
              'it may restart. You confirm each node before anything is '
              'written.',
        ),
        const SizedBox(height: 4),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _rename,
          onChanged:
              _working ? null : (v) => setState(() => _rename = v ?? true),
          title: Text(meshCore
              ? 'Name the nodes '
                  '"${keepTogether(RadioProfileService.radioNames[RadioRole.base]!.$1)}" '
                  'and '
                  '"${keepTogether(RadioProfileService.radioNames[RadioRole.mobile]!.$1)}"'
              : 'Name the nodes BASE and MOBL on their screens'),
          subtitle: const Text('Their current names are saved in the backup.'),
        ),
        if (!meshCore) ..._remoteAdminControls(roles, hint),
        if (_remoteChangeUnavailable(roles, meshCore,
                canAllow: _canAllowRemote(roles, radio, meshCore, linkReady))
            case final why?)
          _remoteChangeUnavailableRow(why, hint,
              canAllow: _canAllowRemote(roles, radio, meshCore, linkReady)),
        const SizedBox(height: 8),
        if (role == RadioRole.mobile) ...[
          // ─── Mobile flow: the base first ───
          Builder(builder: (_) {
            final base = roles.nodeOf(RadioRole.base);
            final baseDone = base != null && base != radio.myNodeId;
            // Both set up: Done (below) is the filled button.
            final finished = _bothSetUp(roles);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('1. Base node', style: step),
                const SizedBox(height: 8),
                _findButton('Find base node', primary: !baseDone && !finished),
                if (!_relayScan)
                  ..._scanResults(roles, radio.protocol, _applyToBase),
                const SizedBox(height: 16),
                Text('2. This node (mobile)', style: step),
                const SizedBox(height: 8),
                _stepButton(
                  primary: baseDone && !finished,
                  onPressed: applyDisabled
                      ? null
                      : () => _applyToConnected(RadioRole.mobile),
                  icon: Icons.settings_input_antenna,
                  label: _applyLabel(radio, RadioRole.mobile),
                ),
              ],
            );
          }),
        ] else ...[
          // ─── Base flow: this radio, then switch to the mobile ───
          Builder(builder: (_) {
            final baseDone = baseStep2 || _alreadySetUp(radio, RadioRole.base);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('1. This node (base)', style: step),
                const SizedBox(height: 8),
                _stepButton(
                  primary: !baseDone && !_bothSetUp(roles),
                  onPressed: applyDisabled
                      ? null
                      : () => _applyToConnected(RadioRole.base),
                  icon: Icons.cell_tower,
                  label: _applyLabel(radio, RadioRole.base),
                ),
                const SizedBox(height: 16),
                Text('2. The node you\'ll carry (mobile)', style: step),
                const SizedBox(height: 4),
                Text(
                  'Your phone switches to it, because mapping uses the node '
                  'you carry.',
                  style: hint,
                ),
                const SizedBox(height: 8),
                _findButton('Find mobile node',
                    primary: baseDone && !_bothSetUp(roles)),
                if (!_relayScan)
                  ..._scanResults(roles, radio.protocol, _switchToMobile),
              ],
            );
          }),
        ],
        // Right under the button just pressed (the step list is further
        // down, often off screen): busy from the tap on.
        if (_working)
          Padding(
            key: const ValueKey('setup-busy'),
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(_log.lastOrNull ?? _starting ?? 'Starting…',
                      style: hint),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ─── Relays (test mesh, Meshtastic) ───────────────────────────────

  /// Any node holds a role, or a put-back is under way.
  bool _hasTestMesh(RadioRoles roles) =>
      roles.nodeOf(RadioRole.mobile) != null ||
      roles.nodeOf(RadioRole.base) != null ||
      roles.relays.isNotEmpty ||
      ref.read(sharedPreferencesProvider).containsKey(TestMeshPutBack.prefKey);

  Future<void> _openPutBack() async {
    await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const TestMeshPutBackScreen()));
    _putBackKey.currentState?.reload();
    if (mounted) setState(() {});
  }

  /// Card 4, once the mobile and the base are set up: the relay nodes.
  /// MeshCore: one sentence (repeaters are set up in the MeshCore app).
  Widget _relayCard(MeshRadio radio, RadioRoles roles, bool meshCore,
      bool linkReady, TextStyle? hint) {
    final theme = Theme.of(context);
    if (meshCore) {
      return _SetupCard(
        key: const ValueKey('setup-card-relays'),
        title: 'Relays',
        step: 4,
        children: [
          Text(RadioProfileService.relayMeshCoreMessage,
              key: const ValueKey('relay-meshcore-note'), style: hint),
        ],
      );
    }
    final relays = roles.relays;
    final onMobile = linkReady && roles.roleOf(radio) == RadioRole.mobile;
    final needsPro = roles.nextRelayNeedsPro() &&
        !ref.read(proEntitlementProvider).canCreate(ProFeature.multipleRelays);
    return _SetupCard(
      key: const ValueKey('setup-card-relays'),
      title: 'Relays (optional)',
      step: 4,
      children: [
        Text(
          'A relay is a node you place between the mobile and the base. It '
          'passes the test traffic on, so the map can show where you reach '
          'the base directly, only through a relay, or not at all. Up to '
          '${RadioRoles.maxRelays}; one is free.',
          style: hint,
        ),
        for (final r in relays)
          ListTile(
            key: ValueKey('relay-row-${r.nodeNum}'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.alt_route),
            title: Text(r.name.isEmpty ? r.label : '${r.label} · ${r.name}'),
            subtitle: Text(
              [
                shortNodeId(r.nodeNum),
                if (r.remoteAdminNode != null) 'can be changed from a distance',
                if (r.hasPosition)
                  r.positionSource == RelayPositionSource.nodeGps
                      ? 'placed by its GPS'
                      : 'placed by a pin',
              ].join(' · '),
              style: hint,
            ),
            trailing: IconButton(
              key: ValueKey('relay-remove-${r.nodeNum}'),
              tooltip: 'Remove from the test mesh',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: _working ? null : () => _removeRelay(r),
            ),
          ),
        const SizedBox(height: 8),
        if (!onMobile)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Connect to your mobile node to add a relay: the phone stays on '
              'the mobile while the relay is set up over a second Bluetooth '
              'link.',
              key: const ValueKey('relay-needs-mobile'),
              style: TextStyle(color: theme.status.warning),
            ),
          ),
        if (!roles.canAddRelay)
          Text(
            'A test mesh has at most ${RadioRoles.maxRelays} relay nodes.',
            key: const ValueKey('relay-max'),
            style: hint,
          )
        else
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const ValueKey('relay-add'),
              onPressed:
                  (_working || _scanning || !onMobile) ? null : _addRelay,
              icon: const Icon(Icons.add),
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_scanning && _relayScan ? 'Scanning…' : 'Add a relay'),
                  if (needsPro) ...[
                    const SizedBox(width: 6),
                    const ProTag(),
                  ],
                ],
              ),
            ),
          ),
        if (_relayScan) ..._scanResults(roles, radio.protocol, _applyToRelay),
      ],
    );
  }

  /// Adding the next relay is allowed: under the limit, and the first one
  /// or Pro (the paywall is offered when it isn't).
  Future<bool> _relayAllowed({bool offerPaywall = true}) async {
    final roles = ref.read(radioRolesProvider);
    if (!roles.canAddRelay) return false;
    if (!roles.nextRelayNeedsPro()) return true;
    if (ref.read(proEntitlementProvider).canCreate(ProFeature.multipleRelays)) {
      return true;
    }
    if (!offerPaywall || !mounted) return false;
    return showProPaywall(context, feature: ProFeature.multipleRelays);
  }

  Future<void> _addRelay() async {
    if (!await _relayAllowed() || !mounted) return;
    setState(() => _relayScan = true);
    await _scan();
  }

  /// Set up [device] as a relay over a second Bluetooth link; the phone
  /// stays on the mobile.
  Future<void> _applyToRelay(RadioDescriptor device) async {
    final roles = ref.read(radioRolesProvider);
    final known = roles.relayOfDevice(device.id);
    // A node set up as a relay before is never gated; a new one is checked
    // again (Pro may have lapsed since the scan started).
    if (known == null && !await _relayAllowed(offerPaywall: false)) return;
    if (!mounted) return;
    final index = known?.index ?? roles.nextRelayIndex;
    final names = RadioProfileService.relayNames(index);
    final basePreset = roles.presetOf(RadioRole.base);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(known != null
            ? 'Set up ${_deviceName(device)} again (${known.label})?'
            : 'Set up ${_deviceName(device)} as Relay $index?'),
        content: SingleChildScrollView(
          child: Text(
            '${known != null ? '' : 'Its current settings, including its '
                'name, are backed up first so you can put them back later. '}'
            'This replaces ALL channels on the node with the private '
            '"${RadioProfileService.channelName}" channel, sets the base\'s '
            'range preset${basePreset == null ? '' : ' ($basePreset)'}, and '
            'makes it a relay that passes every packet on, then restarts '
            'it.${_rename ? ' It is renamed "${names.$1}" (${names.$2} on its '
                'screen).' : ''}'
            '${_allowRemote ? ' The mobile node\'s key goes into its admin '
                'list, so it can be changed from a distance later.' : ''}'
            ' A relay stays awake: give it a power bank or mains power.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('relay-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(radioScannerProvider).stopScan();
    await _run(
      () async {
        await _service.applyToRelay(
          device,
          preset: _preset,
          rename: _rename,
          onStep: _onStep,
          allowRemoteChanges: _allowRemote,
          confirmReplaceAdminKey: _confirmReplaceAdminKey,
        );
      },
      'Relay $index set up and restarting. Place it between the mobile and '
      'the base. Your phone stayed connected to the mobile node.',
      target: _relayTarget(device),
    );
    if (mounted) {
      setState(() {
        _relayScan = false;
        _results = [];
        _scanned = false;
      });
    }
  }

  static String _relayTarget(RadioDescriptor device) =>
      device.name.isNotEmpty ? device.name : 'the relay node';

  /// Forget [relay] (its settings stay; it stays on the put-back list).
  Future<void> _removeRelay(RelayNode relay) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${relay.label} from the test mesh?'),
        content: const Text(
            'The app stops counting it as a relay. The node itself keeps the '
            'test settings until you put it back: "Put the test mesh back" '
            'still lists it.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('relay-remove-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final roles = ref.read(radioRolesProvider);
    // Keep it on the put-back checklist before its role goes.
    await TestMeshPutBack(ref.read(sharedPreferencesProvider))
        .sync(roles, nameOf: _nodeLabel);
    await roles.removeRelay(relay.nodeNum);
    if (mounted) setState(() {});
  }

  /// The label of the button that sets up the connected node as [role].
  String _applyLabel(MeshRadio radio, RadioRole role) =>
      _alreadySetUp(radio, role)
          ? 'Change this node\'s settings'
          : role == RadioRole.base
              ? 'Set up this node as base'
              : 'Apply to this node';

  static String _presetLabel(RadioPreset p) {
    const labels = {
      'LONG_SLOW': 'Long Slow (deprecated; longest range, slowest)',
      'LONG_MODERATE': 'Long Moderate',
      'LONG_FAST': 'Long Fast (default)',
      'LONG_TURBO': 'Long Turbo (500 kHz)',
      'MEDIUM_SLOW': 'Medium Slow',
      'MEDIUM_FAST': 'Medium Fast',
      'SHORT_SLOW': 'Short Slow',
      'SHORT_FAST': 'Short Fast',
      'SHORT_TURBO': 'Short Turbo (shortest range, fastest)',
      'LITE_FAST': 'Lite Fast (default)',
      'NARROW_SLOW': 'Narrow Slow (default)',
    };
    return labels[p.id] ?? p.displayName;
  }
}

/// One step of Node Setup's procedure: a panel whose header strip says
/// where in the procedure it is ("NODE SETUP · STEP 1 · ROLE").
class _SetupCard extends StatelessWidget {
  final String title;
  final int? step;
  final List<Widget> children;

  const _SetupCard(
      {super.key, required this.title, this.step, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: PanelSurface(
        headerLeft: 'Node Setup',
        headerRight: step == null ? title : 'Step $step · $title',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: panelGutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

/// What went wrong in a Radio Setup apply, for the Details toggle and the
/// diag log: the error's type and text, the step it failed in, and the top
/// of the stack (enough to find the line; the full trace is too long to
/// read off a phone).
String setupErrorDetail(Object error, StackTrace stack, {String? lastStep}) {
  final frames = stack
      .toString()
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .take(6)
      .join('\n');
  final text = '$error';
  final type = '${error.runtimeType}';
  return [
    text.startsWith(type) ? text : '$type: $text',
    if (lastStep != null) 'Last step: $lastStep',
    frames,
  ].join('\n');
}

/// [text] with its spaces made non-breaking, so a line never wraps inside
/// it ("62.5 kHz", "22 dBm"). With [wordsOnly] false only the spaces inside
/// numbers with units ("915 MHz") are kept together.
String keepTogether(String text, {bool wordsOnly = true}) => wordsOnly
    ? text.replaceAll(' ', '\u00A0')
    : text.replaceAllMapped(
        RegExp(r'(\d) (MHz|kHz|dBm|dB|s)\b'), (m) => '${m[1]}\u00A0${m[2]}');
