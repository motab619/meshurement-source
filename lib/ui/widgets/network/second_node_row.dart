// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/radio/ble/radio_scanner.dart';
import '../../../data/radio/ble/radio_services.dart';
import '../../../data/radio/mesh_radio.dart';
import '../../../demo/demo_mode.dart';
import '../../../providers.dart';
import '../../../services/last_radio.dart';
import '../../panel/panel.dart';
import '../../panel_screens/start/start_kit.dart';
import 'network_start_form.dart' show nodePairLine;
import '../../protocol_text.dart';

/// The Survey start form's second-node lines: connect a node of the other
/// protocol so the drive records both meshes, or see and let go of the one
/// connected. Nothing is shown before the main node is connected.
class SecondNodeControl extends ConsumerWidget {
  const SecondNodeControl({super.key, this.enabled = true});

  /// Off while something else is busy.
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PanelColors.of(context);
    final node = ref.watch(secondNodeProvider);
    ref.watch(meshLinkStateProvider);
    // The demo's pretend node has no second one.
    if (DemoMode.enabled) return const SizedBox.shrink();
    final other = protocolLabel(node.wantedProtocol);
    if (!node.wanted) {
      return Column(
        key: const ValueKey('second-node-off'),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          PanelLine('Both meshes on one drive: add a $other node.',
              small: true),
          if (node.error != null) PanelLine(node.error!, color: c.fix),
          PanelButton(
            key: const ValueKey('second-node-connect'),
            label: 'Add a $other node…',
            onPressed: enabled ? () => showSecondNodePicker(context) : null,
          ),
        ],
      );
    }
    final state = switch (node.state) {
      RadioConnectionState.ready => 'ready',
      RadioConnectionState.disconnected => 'reconnecting',
      _ => 'connecting',
    };
    return Column(
      key: const ValueKey('second-node-on'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelLine(
          nodePairLine('Second', node.name, node.protocol ?? node.wantedProtocol,
              state),
          key: const ValueKey('second-node-line'),
          color: node.isReady ? null : c.fix,
        ),
        PanelLine(
            node.willTrace
                ? 'Listens, and asks nearby nodes to answer when its mesh '
                    'goes quiet (same setting and limits). Its packets go on '
                    'the same map as a second drive.'
                : node.willAskRepeaters
                    ? 'Listens, and asks nearby repeaters to answer when its '
                        'mesh goes quiet (same setting and limits). Its '
                        'packets go on the same map as a second drive.'
                    : 'Listens only. Its packets go on the same map as a '
                        'second drive.',
            key: const ValueKey('second-node-does'),
            small: true),
        PanelButton(
          key: const ValueKey('second-node-disconnect'),
          label: 'Remove second node',
          color: c.body,
          onPressed:
              enabled ? () => ref.read(secondNodeProvider).disconnect() : null,
        ),
      ],
    );
  }
}

/// Scan for nodes of the protocol the main node doesn't speak and connect
/// the one picked as the second node.
Future<void> showSecondNodePicker(BuildContext context) => showDialog<void>(
    context: context, builder: (_) => const _SecondNodePicker());

class _SecondNodePicker extends ConsumerStatefulWidget {
  const _SecondNodePicker();

  @override
  ConsumerState<_SecondNodePicker> createState() => _SecondNodePickerState();
}

class _SecondNodePickerState extends ConsumerState<_SecondNodePicker> {
  final _found = <RadioDescriptor>[];
  StreamSubscription<List<RadioDescriptor>>? _sub;
  bool _scanning = true;
  String? _connecting;
  String? _error;

  /// Read once here: [dispose] must not use `ref` (Riverpod throws "Cannot
  /// use ref after the widget was disposed", field log 2026-11-27).
  late final RadioScanner _scanner;

  @override
  void initState() {
    super.initState();
    _scanner = ref.read(radioScannerProvider);
    _scan();
  }

  @override
  void dispose() {
    _sub?.cancel();
    unawaited(_scanner.stopScan().catchError((Object e) {
      debugPrint('second node: stopScan failed: $e');
    }));
    super.dispose();
  }

  void _add(Iterable<RadioDescriptor> radios) {
    final node = ref.read(secondNodeProvider);
    for (final r in radios) {
      if (node.whyNot(r) != null) continue;
      if (_found.any((e) => e.id == r.id)) continue;
      _found.add(r);
    }
  }

  Future<void> _scan() async {
    final scanner = _scanner;
    setState(() {
      _scanning = true;
      _error = null;
      _found.clear();
    });
    await _sub?.cancel();
    _sub = scanner.scan(serviceUuids: RadioServices.all).listen(
      (results) {
        if (mounted) setState(() => _add(results));
      },
      onError: (Object e) {
        if (mounted) {
          setState(() {
            _scanning = false;
            _error = 'Bluetooth scan failed. Check that Bluetooth is on.';
          });
        }
      },
      onDone: () {
        if (mounted) setState(() => _scanning = false);
      },
    );
    try {
      final known = await scanner.systemDevices(
        RadioServices.all,
        known: LastRadio(ref.read(sharedPreferencesProvider)).knownRadios(),
      );
      if (mounted) setState(() => _add(known));
    } catch (e) {
      debugPrint('second node: systemDevices failed: $e');
    }
  }

  Future<void> _pick(RadioDescriptor d) async {
    setState(() {
      _connecting = d.id;
      _error = null;
    });
    await _sub?.cancel();
    await _scanner.stopScan();
    if (!mounted) return;
    try {
      await ref.read(secondNodeProvider).connect(d);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _connecting = null;
        _scanning = false;
        _error = e is StateError
            ? e.message
            : 'Could not connect to ${d.name}. Is it on and not connected '
                'to another app?';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final other = protocolLabel(ref.read(secondNodeProvider).wantedProtocol);
    return AlertDialog(
      key: const ValueKey('second-node-picker'),
      title: Text('Add a $other node'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Your main node stays connected. This one listens next to '
              'it, so one drive records both meshes.',
              style: PanelText.body(context, color: c.muted),
            ),
            const SizedBox(height: 12),
            if (_error != null) ...[
              Text(_error!, style: PanelText.body(context, color: c.fix)),
              const SizedBox(height: 8),
            ],
            if (_found.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _scanning
                      ? 'Looking for $other nodes…'
                      : 'No $other node found nearby.',
                  key: const ValueKey('second-node-none'),
                  style: PanelText.body(context),
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final d in _found)
                      ListTile(
                        key: ValueKey('second-node-pick-${d.id}'),
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.bluetooth),
                        title: Text(d.name.isEmpty ? 'Unnamed node' : d.name),
                        subtitle: Text(protocolLabel(d.protocol)),
                        trailing: _connecting == d.id
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : null,
                        enabled: _connecting == null,
                        onTap: () => _pick(d),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        if (!_scanning && _connecting == null)
          TextButton(
            key: const ValueKey('second-node-rescan'),
            onPressed: _scan,
            child: const Text('Rescan'),
          ),
        TextButton(
          onPressed:
              _connecting == null ? () => Navigator.of(context).pop() : null,
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
