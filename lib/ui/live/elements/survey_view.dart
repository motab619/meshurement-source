// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// What the Survey element says, from the live values (pure Dart).

import '../../../services/live/live_alert.dart' show QuietSpell;
import '../../../services/live/live_reading.dart';
import '../../../services/live/nodes_heard.dart';
import '../../../services/units.dart';
import 'live_words.dart';
import 'meter_logic.dart';

enum SurveyState {
  /// Not recording, nothing heard.
  ready,

  /// Not recording, the last packet the main node heard.
  idleReading,

  /// Recording, nothing heard yet: "Nothing yet · listening 10:04".
  listening,

  /// Recording, the last node heard.
  heard,

  /// Recording, nothing for [surveyQuietAfter]: "Last heard 6:12 ago".
  quiet,
}

/// The reading's telemetry, at most two values ("35 °C · 20 % RH"): the
/// element is one line; the logbook shows all of it.
String shortTelemetry(LiveTelemetry? t) {
  if (t == null || t.isEmpty) return '';
  return t.snippet.split(' · ').take(2).join(' · ');
}

/// "GOOD +14 dB · via Solar · MT": band, path and (with two nodes) mesh.
String readingDetail(LiveReading r, {required bool meshTag}) => [
      if (r.marginDb != null)
        '${bandWord(r.band!)} ${marginDbText(r.marginDb!)}',
      if (pathText(r).isNotEmpty) pathText(r),
      if (meshTag) meshShortTag(r.protocol),
    ].join(' · ');

class SurveyView {
  final SurveyState state;
  final String title;
  final String titleRight;
  final String detail;
  final String telemetry;

  /// The margin for the colour swatch beside [detail].
  final double? marginDb;

  /// [detail] is about an older reading (quiet): drawn dimmed.
  final bool dimDetail;
  final String count;
  final bool highlight;

  /// A first-time node in its highlight moment.
  final bool isNew;
  final String semantics;

  const SurveyView({
    required this.state,
    required this.title,
    this.titleRight = '',
    this.detail = '',
    this.telemetry = '',
    this.marginDb,
    this.dimDetail = false,
    this.count = '',
    this.highlight = false,
    this.isNew = false,
    required this.semantics,
  });

  factory SurveyView.of({
    required LiveReading? reading,
    required bool recording,
    required DateTime now,
    QuietSpell? quiet,
    DateTime? startedAt,
    NodesHeard? nodes,
    bool twoNodes = false,
    bool miles = true,
  }) {
    final r = reading;
    final count = !recording
        ? 'not recording'
        : (nodes == null || nodes.isEmpty ? '' : nodes.label);
    final spokenCount = count.isEmpty || !recording ? '' : ' $count.';
    if (r == null) {
      if (!recording) {
        return const SurveyView(
          state: SurveyState.ready,
          title: 'READY · START A SURVEY',
          detail: 'nothing heard yet',
          count: 'not recording',
          semantics: 'Ready. Nothing heard yet. Not recording.',
        );
      }
      final listening = quiet?.at(now) ??
          (startedAt == null ? Duration.zero : now.difference(startedAt));
      final moved = quiet == null
          ? ''
          : ' · ${formatDistance(quiet.distanceM, miles: miles)}';
      return SurveyView(
        state: SurveyState.listening,
        title: 'NOTHING YET',
        detail: 'listening ${clockText(listening)}$moved',
        count: count,
        semantics: 'Nothing heard yet. Listening for '
            '${spokenDuration(listening)}'
            '${quiet == null ? '' : ', ${formatDistance(quiet.distanceM, miles: miles)} travelled'}.',
      );
    }
    final age = r.age(now);
    final detail = readingDetail(r, meshTag: twoNodes);
    final spokenPath = pathText(r).isEmpty ? '' : ', ${pathText(r)}';
    final spokenMesh = twoNodes
        ? ', ${meshShortTag(r.protocol) == 'MC' ? 'MeshCore' : 'Meshtastic'}'
        : '';
    final spokenMarginText =
        r.marginDb == null ? '' : ', link margin ${spokenMargin(r.marginDb!)}';
    if (recording && age >= surveyQuietAfter) {
      final since = quiet == null
          ? ''
          : '${formatDistance(quiet.distanceM, miles: miles)} since';
      return SurveyView(
        state: SurveyState.quiet,
        title: 'LAST HEARD ${agoText(age)} AGO',
        titleRight: since,
        detail: '${r.nodeLabel} · $detail',
        marginDb: r.marginDb,
        dimDetail: true,
        count: count,
        semantics: 'Last heard ${spokenDuration(age)} ago'
            '${quiet == null ? '' : ', ${formatDistance(quiet.distanceM, miles: miles)} travelled since'}: '
            '${r.nodeLabel}$spokenPath$spokenMarginText.$spokenCount',
      );
    }
    final highlight = isHighlighted(r, now);
    final isNew = highlight && r.firstThisSession == true;
    final tele = shortTelemetry(r.telemetry);
    return SurveyView(
      state: recording ? SurveyState.heard : SurveyState.idleReading,
      title: r.nodeLabel,
      titleRight: '${agoText(age)} ago',
      detail: detail,
      telemetry: tele,
      marginDb: r.marginDb,
      count: count,
      highlight: highlight,
      isNew: isNew,
      semantics: '${isNew ? 'New node: ' : 'Last heard '}${r.nodeLabel}'
          '$spokenPath$spokenMesh$spokenMarginText, '
          '${spokenDuration(age)} ago'
          '${tele.isEmpty ? '' : ', $tele'}.'
          '${recording ? spokenCount : ' Not recording.'}',
    );
  }
}
