// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mesh_analyzer/data/radio/mesh_radio.dart';
import 'package:mesh_analyzer/services/live/live_alert.dart';
import 'package:mesh_analyzer/services/live/live_reading.dart';
import 'package:mesh_analyzer/services/live/nodes_heard.dart';
import 'package:mesh_analyzer/ui/live/elements/link_meter_view.dart';
import 'package:mesh_analyzer/ui/live/elements/live_words.dart';
import 'package:mesh_analyzer/ui/live/elements/logbook_rows.dart';
import 'package:mesh_analyzer/ui/live/elements/meter_logic.dart';
import 'package:mesh_analyzer/ui/live/elements/survey_view.dart';
import 'package:mesh_analyzer/utils/constants.dart';

void main() {
  final now = DateTime(2026, 11, 27, 15, 42, 30);
  LiveReading reading({
    Duration age = const Duration(seconds: 8),
    double? margin = 14.2,
    double? up,
    int? hops = 0,
    String? relay,
    bool fromBase = true,
    LiveReadingKind kind = LiveReadingKind.pingReply,
    bool? first,
    LiveTelemetry? telemetry,
    RadioProtocol protocol = RadioProtocol.meshtastic,
    double? lat,
    double? lon,
  }) =>
      LiveReading(
        time: now.subtract(age),
        protocol: protocol,
        nodeNum: 0xa385,
        nodeLabel: 'Cedar Roof Node',
        fromBase: fromBase,
        hops: hops,
        relayLabel: relay,
        marginDb: margin,
        uplinkMarginDb: up,
        kind: kind,
        firstThisSession: first,
        telemetry: telemetry,
        latitude: lat,
        longitude: lon,
      );

  group('words', () {
    test('times and margins', () {
      expect(clockText(const Duration(minutes: 10, seconds: 4)), '10:04');
      expect(clockText(const Duration(hours: 1, minutes: 2, seconds: 3)),
          '1:02:03');
      expect(agoText(const Duration(seconds: 8)), '8 s');
      expect(agoText(const Duration(minutes: 6, seconds: 12)), '6:12');
      expect(spokenDuration(const Duration(seconds: 8)), '8 seconds');
      expect(spokenDuration(const Duration(minutes: 1)), '1 minute');
      expect(marginDbText(14.4), '+14 dB');
      expect(marginDbText(-3.2), '-3 dB');
      expect(spokenMargin(14.4), 'good, plus 14 decibels');
      expect(spokenMargin(-3.2), 'below limit, minus 3 decibels');
    });

    test('path in words, relays only by name when known', () {
      expect(pathText(reading()), 'direct');
      expect(pathText(reading(hops: 2)), 'via relay');
      expect(pathText(reading(hops: 1, relay: 'Solar')), 'via Solar');
      expect(pathText(reading(hops: null)), '');
    });
  });

  group('decay', () {
    test('fresh within one interval, aging to three, then old', () {
      expect(meterFreshness(const Duration(seconds: 8), intervalSec: 60),
          MeterFreshness.fresh);
      expect(meterFreshness(const Duration(seconds: 70), intervalSec: 60),
          MeterFreshness.fresh);
      expect(meterFreshness(const Duration(seconds: 71), intervalSec: 60),
          MeterFreshness.aging);
      expect(meterFreshness(const Duration(seconds: 190), intervalSec: 60),
          MeterFreshness.aging);
      expect(meterFreshness(const Duration(seconds: 191), intervalSec: 60),
          MeterFreshness.old);
      // A shorter interval ages faster; unknown = 60 s.
      expect(meterFreshness(const Duration(seconds: 40), intervalSec: 20),
          MeterFreshness.aging);
      expect(meterFreshness(const Duration(seconds: 40)), MeterFreshness.fresh);
    });

    test('dimming only, strictly less with age', () {
      expect(meterOpacity(MeterFreshness.fresh), 1);
      expect(meterOpacity(MeterFreshness.aging),
          lessThan(meterOpacity(MeterFreshness.fresh)));
      expect(meterOpacity(MeterFreshness.old),
          lessThan(meterOpacity(MeterFreshness.aging)));
    });
  });

  group('schedule', () {
    test('a countdown only when the probe says when', () {
      const every = PingSchedule(intervalSec: 60);
      expect(every.countdown(now), isNull);
      expect(every.text(now), 'every 60 s');
      expect(const PingSchedule(intervalSec: 300).text(now), 'every 5 min');
      expect(every.spoken(now), 'a ping every 1 minute');
      final next = PingSchedule(
          intervalSec: 60, nextAt: now.add(const Duration(seconds: 13)));
      expect(next.text(now), 'next 0:13');
      expect(next.spoken(now, noun: 'link check'),
          'next link check in 13 seconds');
      expect(
          next.countdown(now.add(const Duration(minutes: 1))), Duration.zero);
    });
  });

  group('ping strip', () {
    test('outcomes: answered, missed, not on air', () {
      expect(pingAnswered(AckStatus.received), isTrue);
      expect(pingAnswered(AckStatus.timeout), isFalse);
      expect(pingAnswered(AckStatus.implicit), isFalse);
      expect(pingAnswered('error:MAX_RETRANSMIT'), isFalse);
      expect(pingAnswered('error:PKI_UNKNOWN_PUBKEY'), isNull);
      expect(pingAnswered(AckStatus.throttled), isNull);
    });

    test('keeps the last ten in time order; MISS follows the latest', () {
      var marks = <PingMark>[];
      for (var i = 0; i < 12; i++) {
        marks = addPingMark(marks,
            PingMark(sentAt: now.add(Duration(minutes: i)), answered: i != 11));
      }
      expect(marks, hasLength(pingStripLength));
      expect(marks.first.sentAt, now.add(const Duration(minutes: 2)));
      expect(missLampOn(marks), isTrue);
      marks = addPingMark(
          marks,
          PingMark(
              sentAt: now.add(const Duration(minutes: 12)), answered: true));
      expect(missLampOn(marks), isFalse);
      expect(missLampOn(const []), isFalse);
    });
  });

  group('highlight', () {
    test('three seconds on the element, five in the logbook', () {
      expect(
          isHighlighted(reading(age: const Duration(seconds: 2)), now), isTrue);
      expect(isHighlighted(reading(age: const Duration(seconds: 3)), now),
          isFalse);
      expect(
          isHighlighted(reading(age: const Duration(seconds: 4)), now,
              window: logbookHighlightFor),
          isTrue);
      expect(isHighlighted(null, now), isFalse);
    });
  });

  group('Link test meter', () {
    const schedule = PingSchedule(intervalSec: 60);
    test('ready and idle', () {
      final ready = LinkMeterView.of(reading: null, recording: false, now: now);
      expect(ready.state, LinkMeterState.ready);
      expect(ready.headline, 'READY · START A LINK TEST');
      final idle =
          LinkMeterView.of(reading: reading(), recording: false, now: now);
      expect(idle.state, LinkMeterState.idleReading);
      expect(idle.marginDb, 14.2);
      expect(idle.status, 'heard 8 s ago');
      expect(idle.statusRight, 'not recording');
    });

    test('fresh reading: snaps, says its age and the schedule', () {
      final v = LinkMeterView.of(
          reading: reading(),
          recording: true,
          now: now,
          schedule: schedule,
          marks: [PingMark(sentAt: now, answered: true)]);
      expect(v.state, LinkMeterState.reading);
      expect(v.freshness, MeterFreshness.fresh);
      expect(v.marginDb, 14.2, reason: 'the measured value, never moved');
      expect(v.status, 'heard 8 s ago');
      expect(v.statusRight, 'every 60 s');
      expect(v.miss, isFalse);
      expect(
          v.semantics,
          startsWith(
              'Link margin good, plus 14 decibels, heard 8 seconds ago'));
    });

    test('an old reading stays at its value, dimmed', () {
      final v = LinkMeterView.of(
          reading: reading(age: const Duration(minutes: 5)),
          recording: true,
          now: now,
          schedule: schedule);
      expect(v.freshness, MeterFreshness.old);
      expect(v.marginDb, 14.2);
      expect(v.status, 'heard 5:00 ago');
    });

    test('a missed ping lights MISS', () {
      final v = LinkMeterView.of(
          reading: reading(age: const Duration(seconds: 70)),
          recording: true,
          now: now,
          schedule: schedule,
          marks: [
            PingMark(
                sentAt: now.subtract(const Duration(minutes: 1)),
                answered: true),
            PingMark(sentAt: now, answered: false),
          ]);
      expect(v.miss, isTrue);
      expect(v.semantics, contains('Last ping got no reply'));
    });

    test('base not heard: calm words, the last value as a ghost', () {
      final v = LinkMeterView.of(
          reading: reading(age: const Duration(minutes: 2, seconds: 41)),
          recording: true,
          now: now,
          baseNotHeard: true,
          notHeardSince: now.subtract(const Duration(minutes: 2, seconds: 10)),
          schedule: schedule);
      expect(v.state, LinkMeterState.baseNotHeard);
      expect(v.headline, 'BASE NOT HEARD');
      expect(v.headlineValue, '2:10');
      expect(v.freshness, MeterFreshness.old);
      expect(v.marginDb, 14.2);
      expect(v.status, 'last +14 dB · 2:41 ago');
    });

    test('waiting, and two-way legs', () {
      final w = LinkMeterView.of(
          reading: null, recording: true, now: now, schedule: schedule);
      expect(w.state, LinkMeterState.waiting);
      expect(w.status, 'no reply yet');
      final two = LinkMeterView.of(
          reading: reading(up: 6.5), recording: true, now: now);
      expect(two.legs.map((l) => l.label), ['Out', 'Back']);
      expect(two.legs.first.marginDb, 6.5);
      expect(two.semantics, startsWith('Out weak, plus 7 decibels; back good'));
    });

    test('only the base or a reply moves the meter', () {
      final stranger = reading(
          fromBase: false, kind: LiveReadingKind.packetHeard, margin: 30);
      final base = reading(age: const Duration(seconds: 20));
      expect(linkReadingOf([stranger, base]), same(base));
      expect(linkReadingOf([stranger]), isNull);
    });
  });

  group('Survey element', () {
    test('quiet before the first packet reads as data', () {
      final v = SurveyView.of(
        reading: null,
        recording: true,
        now: now,
        quiet: QuietSpell(
            since: now.subtract(const Duration(minutes: 10, seconds: 4)),
            distanceM: 3380),
      );
      expect(v.state, SurveyState.listening);
      expect(v.title, 'NOTHING YET');
      expect(v.detail, 'listening 10:04 · 2.1 mi');
    });

    test('a new node is highlighted and says NEW, then settles', () {
      final r = reading(
          age: const Duration(seconds: 1),
          fromBase: false,
          kind: LiveReadingKind.packetHeard,
          first: true,
          hops: 1,
          relay: 'Solar');
      const nodes = NodesHeard(total: 17, direct: 5);
      final v =
          SurveyView.of(reading: r, recording: true, now: now, nodes: nodes);
      expect(v.highlight, isTrue);
      expect(v.isNew, isTrue);
      expect(v.title, 'Cedar Roof Node');
      expect(v.detail, 'GOOD +14 dB · via Solar');
      expect(v.count, '17 nodes (5 direct)');
      expect(v.semantics, startsWith('New node: Cedar Roof Node, via Solar'));
      final later = SurveyView.of(
          reading: r,
          recording: true,
          now: now.add(const Duration(seconds: 5)),
          nodes: nodes);
      expect(later.highlight, isFalse);
      expect(later.isNew, isFalse);
      expect(later.titleRight, '6 s ago');
    });

    test('a repeat node highlights without NEW', () {
      final v = SurveyView.of(
          reading: reading(
              age: const Duration(seconds: 1),
              first: false,
              kind: LiveReadingKind.packetHeard),
          recording: true,
          now: now);
      expect(v.highlight, isTrue);
      expect(v.isNew, isFalse);
    });

    test('mesh tag with two nodes; telemetry snippet', () {
      final v = SurveyView.of(
        reading: reading(
            protocol: RadioProtocol.meshcore,
            kind: LiveReadingKind.packetHeard,
            telemetry: const LiveTelemetry(
                temperatureC: 35, humidityPct: 20, batteryPct: 80)),
        recording: true,
        now: now,
        twoNodes: true,
      );
      expect(v.detail, 'GOOD +14 dB · direct · MC');
      expect(v.telemetry, '35 °C · 20 % RH');
    });

    test('a quiet spell: last heard and distance since', () {
      final v = SurveyView.of(
        reading: reading(
            age: const Duration(minutes: 6, seconds: 12),
            kind: LiveReadingKind.packetHeard),
        recording: true,
        now: now,
        quiet: QuietSpell(
            since: now.subtract(const Duration(minutes: 6, seconds: 12)),
            distanceM: 2900),
        miles: true,
      );
      expect(v.state, SurveyState.quiet);
      expect(v.title, 'LAST HEARD 6:12 AGO');
      expect(v.titleRight, '1.8 mi since');
      expect(v.dimDetail, isTrue);
      final km = SurveyView.of(
          reading: reading(
              age: const Duration(minutes: 6),
              kind: LiveReadingKind.packetHeard),
          recording: true,
          now: now,
          quiet: QuietSpell(since: now, distanceM: 2900),
          miles: false);
      expect(km.titleRight, '2.9 km since');
    });

    test('idle', () {
      expect(SurveyView.of(reading: null, recording: false, now: now).state,
          SurveyState.ready);
      final idle = SurveyView.of(
          reading: reading(kind: LiveReadingKind.packetHeard),
          recording: false,
          now: now);
      expect(idle.state, SurveyState.idleReading);
      expect(idle.count, 'not recording');
    });
  });

  group('logbook rows', () {
    test('1st / again / reply, distance when the node is placed', () {
      final r = reading(
          kind: LiveReadingKind.packetHeard,
          first: true,
          hops: 1,
          relay: 'Solar',
          lat: 33.68,
          lon: -116.24,
          telemetry: const LiveTelemetry(temperatureC: 35, humidityPct: 20));
      final d = distanceToNode(r, const LatLng(33.70, -116.20));
      final row = logbookRowOf(r, distanceM: d, miles: true);
      expect(row.time, '15:42');
      expect(row.seen, '1st');
      expect(row.mesh, 'MT');
      expect(row.path, 'via Solar');
      expect(row.margin, 'GOOD +14 dB');
      expect(row.distance, '2.7 mi');
      expect(row.telemetry, '35 °C · 20 % RH');
      expect(
          row.spoken,
          '15:42, Cedar Roof Node, first time this recording, via Solar, '
          'Meshtastic, link margin good, plus 14 decibels, 2.7 mi away, '
          '35 °C · 20 % RH.');
      expect(
          logbookRowOf(reading(kind: LiveReadingKind.packetHeard, first: false))
              .seen,
          'again');
      expect(logbookRowOf(reading()).seen, 'reply');
      expect(distanceToNode(reading(), const LatLng(1, 1)), isNull,
          reason: 'no phone position on the reading');
      expect(logbookRowOf(reading(margin: null)).margin, '');
    });

    test('relay-only sentence', () {
      expect(relayOnlyExplainer(1), contains("isn't counted"));
      expect(relayOnlyExplainer(3), contains("aren't counted"));
    });
  });
}
