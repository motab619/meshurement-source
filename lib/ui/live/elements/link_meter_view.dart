// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// What the Link test meter shows, from the live values (pure Dart, so
// every state is unit-tested).

import '../../../data/radio/mesh_radio.dart';
import '../../../services/live/live_reading.dart';
import 'live_words.dart';
import 'margin_meter.dart' show MeterLeg;
import 'meter_logic.dart';

/// Which state the Link test meter is in.
enum LinkMeterState {
  /// Not recording, nothing heard from the base yet.
  ready,

  /// Not recording, the last reading from the base (idle stream).
  idleReading,

  /// Recording, no reply yet.
  waiting,

  /// Recording, the newest reply or base packet.
  reading,

  /// Recording, the out-of-range rule says the base isn't heard.
  baseNotHeard,
}

/// The newest reading the Link test meter follows: a reply to our probe or
/// a packet from the base, never a stranger's.
LiveReading? linkReadingOf(List<LiveReading> recent) =>
    recent.where((r) => r.fromBase || r.isReply).firstOrNull;

class LinkMeterView {
  final LinkMeterState state;
  final double? marginDb;
  final List<MeterLeg> legs;
  final String? headline, headlineValue;
  final MeterFreshness freshness;
  final String status;
  final String? statusRight;
  final bool miss;
  final String semantics;

  const LinkMeterView({
    required this.state,
    this.marginDb,
    this.legs = const [],
    this.headline,
    this.headlineValue,
    this.freshness = MeterFreshness.fresh,
    this.status = '',
    this.statusRight,
    this.miss = false,
    required this.semantics,
  });

  /// [reading]: [linkReadingOf] the recent readings. [baseNotHeard]: the
  /// base-not-heard alert is up; [notHeardSince] its `since` (last heard,
  /// else the recording's start). [schedule]: the probe's, null while none
  /// runs. [marks]: the last pings, oldest first.
  factory LinkMeterView.of({
    required LiveReading? reading,
    required bool recording,
    required DateTime now,
    bool baseNotHeard = false,
    DateTime? notHeardSince,
    PingSchedule? schedule,
    List<PingMark> marks = const [],
    RadioProtocol protocol = RadioProtocol.meshtastic,
  }) {
    final noun = protocol == RadioProtocol.meshcore ? 'link check' : 'ping';
    final r = reading;
    final age = r?.age(now);
    final heard = age == null ? null : 'heard ${agoText(age)} ago';
    final spokenHeard = age == null ? '' : ', heard ${spokenDuration(age)} ago';
    final right = schedule?.text(now);
    final spokenSchedule =
        schedule == null ? '' : '. ${_cap(schedule.spoken(now, noun: noun))}';
    final miss = recording && missLampOn(marks);
    final spokenMiss = miss ? '. Last $noun got no reply' : '';
    final twoWay = r?.uplinkMarginDb != null;
    final legs = twoWay
        ? [MeterLeg('Out', r!.uplinkMarginDb), MeterLeg('Back', r.marginDb)]
        : const <MeterLeg>[];
    String spokenValue() {
      if (r == null || r.marginDb == null) return 'No reading';
      if (twoWay) {
        return 'Out ${spokenMargin(r.uplinkMarginDb!)}; '
            'back ${spokenMargin(r.marginDb!)}';
      }
      return 'Link margin ${spokenMargin(r.marginDb!)}';
    }

    if (!recording) {
      if (r == null) {
        return const LinkMeterView(
          state: LinkMeterState.ready,
          headline: 'READY · START A LINK TEST',
          semantics: 'Ready. Start a link test to hear the base.',
        );
      }
      return LinkMeterView(
        state: LinkMeterState.idleReading,
        marginDb: r.marginDb,
        legs: legs,
        freshness: meterFreshness(age!),
        status: heard!,
        statusRight: 'not recording',
        semantics: '${spokenValue()}$spokenHeard. Not recording.',
      );
    }
    if (baseNotHeard) {
      final since = notHeardSince;
      final quiet = since == null ? null : now.difference(since);
      final last = r?.marginDb == null
          ? 'not heard yet'
          : 'last ${marginDbText(r!.marginDb!)} · ${agoText(age!)} ago';
      return LinkMeterView(
        state: LinkMeterState.baseNotHeard,
        marginDb: r?.marginDb,
        headline: 'BASE NOT HEARD',
        headlineValue: quiet == null ? null : clockText(quiet),
        freshness: MeterFreshness.old,
        status: last,
        statusRight: right,
        miss: miss,
        semantics: [
              'Base not heard'
                  '${quiet == null ? '' : ' for ${spokenDuration(quiet)}'}',
              if (r?.marginDb != null)
                'Last link margin ${spokenMargin(r!.marginDb!)}'
                    '$spokenHeard',
            ].join('. ') +
            spokenSchedule +
            spokenMiss,
      );
    }
    if (r == null) {
      return LinkMeterView(
        state: LinkMeterState.waiting,
        headline: 'WAITING FOR THE BASE',
        status: 'no reply yet',
        statusRight: right,
        miss: miss,
        semantics: 'Waiting for the base. No reply yet'
            '$spokenSchedule$spokenMiss',
      );
    }
    return LinkMeterView(
      state: LinkMeterState.reading,
      marginDb: r.marginDb,
      legs: legs,
      freshness: meterFreshness(age!, intervalSec: schedule?.intervalSec),
      status: heard!,
      statusRight: right,
      miss: miss,
      semantics: '${spokenValue()}$spokenHeard$spokenSchedule$spokenMiss',
    );
  }
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
