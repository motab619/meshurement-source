// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/radio/radio_types.dart';
import '../../utils/platform_text.dart';
import '../../utils/user_errors.dart';
import '../protocol_text.dart';
import '../panel/panel.dart';

/// A failed connect, in parts: what happened, why (when the error says),
/// what to try, and the raw text for a problem report. First run
/// 2026-11-07: the dialog showed one red paragraph, generic tips and
/// "FlutterBluePlusException | discoverServices | fbp-code: 6 | Device is
/// disconnected" in it, for a radio that was simply too far away
/// (−106 dBm on the scan).
class ConnectFailure {
  const ConnectFailure({
    required this.headline,
    required this.cause,
    required this.tips,
    required this.detail,
  });

  /// "Couldn't connect to MeshCore-MeshTest Base".
  final String headline;

  /// Plain words for the recognised cause; empty when nothing is known.
  final String cause;

  /// Things to try, in order; empty when the cause already says what to do.
  final List<String> tips;

  /// The raw error, for the Details expander.
  final String detail;
}

/// Below this scan RSSI (dBm) a dropped link is most likely distance.
const weakScanRssiDbm = -85;

/// Classify [error] from connecting to [device].
ConnectFailure connectFailure(Object error, RadioDescriptor device) {
  final name = device.name.isEmpty ? 'the node' : device.name;
  final headline = 'Couldn\'t connect to $name';
  final raw = error.toString();
  final detail =
      raw.replaceFirst(RegExp(r'^(Bad state|Exception|Error): '), '');
  final lower = raw.toLowerCase();
  final app = protocolLabel(device.protocol);
  final otherApp = 'Close the $app app and any other app using this node.';
  final pin = 'If ${PlatformText.isAndroid ? 'the phone' : 'iOS'} asks for '
      'a PIN, use the one on the node\'s screen (no screen: 123456).';
  final forget = 'If the node was reset or re-flashed, forget it in '
      '${PlatformText.bluetoothDevices}, then try again.';
  final rssi = device.scanRssi;
  final weak = rssi != null && rssi < weakScanRssiDbm;
  final weakNote = weak
      ? ' The signal was weak ($rssi dBm on the scan); move closer and try '
          'again.'
      : '';

  if (isLostBondError(raw) ||
      (error is PlatformException &&
          '${error.code} ${error.message ?? ''}'
              .toLowerCase()
              .contains(RegExp('permission|unauthorized|powered|adapter')))) {
    // userMessage already says what to do.
    return ConnectFailure(
        headline: headline,
        cause: userMessage(error),
        tips: const [],
        detail: detail);
  }
  if (error is TimeoutException ||
      lower.contains('timeout') ||
      lower.contains('timed out')) {
    return ConnectFailure(
      headline: headline,
      cause: 'It didn\'t answer in time.$weakNote',
      tips: [
        if (!weak) 'Make sure the node is on and nearby.',
        otherApp,
        pin,
      ],
      detail: detail,
    );
  }
  if (lower.contains('pairing') ||
      lower.contains('authentication') ||
      lower.contains('encryption')) {
    return ConnectFailure(
      headline: headline,
      cause: 'Pairing didn\'t complete.',
      tips: [pin, forget],
      detail: detail,
    );
  }
  if (lower.contains('disconnected') ||
      lower.contains('connection') ||
      lower.contains('fbp-code: 6')) {
    return ConnectFailure(
      headline: headline,
      cause: 'It dropped the connection before answering.$weakNote',
      tips: [
        if (!weak) 'Move the node closer to the phone.',
        otherApp,
        forget,
      ],
      detail: detail,
    );
  }
  // A worded refusal from the radio layer, else the three generic tips.
  final worded = userMessage(error);
  final generic = worded.startsWith('Something went wrong') ||
      worded.startsWith('Bluetooth problem');
  return ConnectFailure(
    headline: headline,
    cause: generic ? '' : worded,
    tips: [otherApp, pin, forget],
    detail: detail,
  );
}

/// The failure laid out as the manual's WARNING box: the headline, the
/// cause, numbered "things to try" and the raw error behind a DETAILS key
/// in monospace.
class ConnectFailureView extends StatefulWidget {
  const ConnectFailureView(this.failure, {super.key});
  final ConnectFailure failure;

  @override
  State<ConnectFailureView> createState() => _ConnectFailureViewState();
}

class _ConnectFailureViewState extends State<ConnectFailureView> {
  bool _details = false;

  @override
  Widget build(BuildContext context) {
    final c = PanelColors.of(context);
    final f = widget.failure;
    final body = PanelText.body(context);
    return Container(
      decoration: BoxDecoration(
        color: c.danger.withValues(alpha: 0.07),
        border: Border(
          left: BorderSide(color: c.danger, width: 3),
          top: BorderSide(color: c.danger),
          right: BorderSide(color: c.danger),
          bottom: BorderSide(color: c.danger),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(11, 8, 10, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'WARNING',
            style: PanelText.silkscreen(context, color: c.danger).copyWith(
                fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 2),
          ),
          const SizedBox(height: 3),
          Text(
            f.headline,
            key: const ValueKey('connect-failure-headline'),
            style: body.copyWith(
                color: c.legend, fontWeight: FontWeight.w700, fontSize: 14),
          ),
          if (f.cause.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(f.cause, style: body),
          ],
          if (f.tips.isNotEmpty) ...[
            const SizedBox(height: 10),
            Silkscreen('Things to try', color: c.silkscreen),
            const SizedBox(height: 6),
            for (var i = 0; i < f.tips.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 22,
                      child: Text('${i + 1}',
                          style: PanelText.legend(context,
                              size: 13, color: c.silkscreen)),
                    ),
                    Expanded(child: Text(f.tips[i], style: body)),
                  ],
                ),
              ),
          ],
          PanelButton(
            key: const ValueKey('connect-failure-details'),
            label: _details ? 'Hide details' : 'Details',
            color: c.body,
            onPressed: () => setState(() => _details = !_details),
          ),
          if (_details)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SelectableText(
                f.detail,
                style: PanelText.silkscreen(context, color: c.muted)
                    .copyWith(fontSize: 11, letterSpacing: 0.2),
              ),
            ),
        ],
      ),
    );
  }
}
