// Meshurement - maps LoRa mesh radio coverage.
// Copyright (C) 2026 Andy Brunker (Plateau Nerd)
// SPDX-License-Identifier: GPL-3.0-or-later
// Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.

// The written summary's wording (live view 1.1, package E), table-driven:
// every scenario's headline and paragraph word for word, plus the rules
// every story keeps (the one node count, at most 3 sentences before the
// next step, no bare zero,
// singular and plural, a next step when nothing came directly).

import 'package:flutter_test/flutter_test.dart';
import 'package:mesh_analyzer/services/network/network_story.dart';

import 'story_scenarios.dart';

typedef _Expected = ({String headline, String paragraph, String? next});

// The paragraph is at most 3 sentences (how many and how, then the one
// most telling finding); the next step is the card's NEXT box, the rest
// its ALSO lines (owner, 2026-11-27).
const _expected = <String, _Expected>{
  'field drive': (
    headline: 'You heard 17 nodes in 19.9 miles and 43 minutes.',
    paragraph:
        '5 Meshtastic nodes reached you directly, the strongest Meshtastic 7e78, and 4 more came through other nodes. All 8 MeshCore nodes came through other nodes, and one more node passed packets on without ever sending its own name: you were inside that mesh\'s reach but out of direct range of any of its nodes. The first 10 minutes were silent.',
    next: 'For MeshCore, a direct signal would start on higher ground or nearer one of the nodes that passed its packets on.',
  ),
  'owner example (100 heard)': (
    headline: 'You heard 88 nodes in 31.0 miles and 1 hour 12 minutes.',
    paragraph:
        '8 reached you directly with full details, 80 came from farther away, passed on by other nodes, and 12 more nodes passed packets on without ever sending their own name. The strongest, Ridge-Rptr, was also the farthest: 9.7 miles away by the position it reports.',
    next: 'Hilltop passed on 27 nodes you never heard directly: it is your best link into the rest of the mesh here.',
  ),
  'one node, direct': (
    headline: 'You heard 1 node in 2.4 miles and 9 minutes.',
    paragraph:
        'Hilltop reached you directly with full details and a good signal, 1.8 miles away by the position it reports. Something reached you directly on 41 % of the route.',
    next: null,
  ),
  'nothing heard': (
    headline: 'Nothing was heard on this drive.',
    paragraph:
        'You covered 4.2 miles in 12 minutes and your node listened the whole time. That is a finding too: no node of this mesh was in reach of this route at the time.',
    next: 'Another pass at a different time, or a stop on higher ground, would show whether the mesh reaches here at all.',
  ),
  'nothing heard, link down, km': (
    headline: 'Nothing was heard on this drive.',
    paragraph:
        'You covered 6.8 km in 15 minutes and your node listened for all but 3 minutes of it. That is a finding too: no node of this mesh was in reach of this route at the time.',
    next: 'Another pass at a different time, or a stop on higher ground, would show whether the mesh reaches here at all.',
  ),
  'MeshCore only, all through repeaters': (
    headline: 'You heard 3 nodes in 19.9 miles and 43 minutes.',
    paragraph:
        'None reached you directly: all 3 were passed on by other nodes, and one more node passed packets on without ever sending its own name. You were inside the mesh\'s reach but out of direct range of any node. Nothing reached you directly anywhere on the route, but packets passed on by other nodes reached you on 12 % of it.',
    next: 'A direct signal would start on higher ground or nearer one of the nodes that passed these on.',
  ),
  'kilometres, several drives': (
    headline: 'You heard 4 nodes on 3 drives, 48.2 km in all.',
    paragraph:
        '2 reached you directly with full details, and 2 came from farther away, passed on by other nodes. The strongest, Berg, was also the farthest: 7.4 km away by the position it reports.',
    next: 'Berg passed on 2 nodes you never heard directly: it is your best link into the rest of the mesh here.',
  ),
  'one node, only through a relay': (
    headline: 'You heard 1 node in 3.1 miles and 11 minutes.',
    paragraph:
        'Far Peak did not reach you directly: it was passed on by another node, and one more node passed packets on without ever sending its own name. You were inside the mesh\'s reach but out of direct range of any node. Nothing reached you directly anywhere on the route, but packets passed on by other nodes reached you on 6 % of it.',
    next: 'A direct signal would start on higher ground or nearer one of the nodes that passed these on.',
  ),
  'all direct, weather and battery': (
    headline: 'You heard 3 nodes in 5.5 miles and 22 minutes.',
    paragraph:
        'All 3 reached you directly, with full details. The strongest was Ridge, with a strong signal; the farthest that reached you directly was Valley, 6.3 miles away by the position it reports.',
    next: null,
  ),
  'busy channel, quiet middle, traces answered': (
    headline: 'You heard 3 nodes in 12.0 miles and 50 minutes.',
    paragraph:
        '2 reached you directly with full details, and one came from farther away, passed on by another node. The strongest was Town Hall, with a good signal.',
    next: 'Town Hall passed on one node you never heard directly: it is your best link into the rest of the mesh here.',
  ),
  'two meshes, one silent': (
    headline: 'You heard 2 nodes in 8.0 miles and 30 minutes.',
    paragraph:
        'Both Meshtastic nodes reached you directly, the strongest Hilltop. Nothing was heard on MeshCore along the same route. Something reached you directly on 35 % of the route.',
    next: null,
  ),
  'standing still, one mesh': (
    headline: 'You heard 2 nodes in 20 minutes.',
    paragraph:
        'One reached you directly with full details, one came from farther away, passed on by another node, and 2 more nodes passed packets on without ever sending their own name. Hilltop came in with a strong signal.',
    next: 'Hilltop passed on one node you never heard directly: it is your best link into the rest of the mesh here.',
  ),
  'two meshes, both direct, no route': (
    headline: 'You heard 2 nodes.',
    paragraph:
        'One Meshtastic node reached you directly, Hilltop. One MeshCore node reached you directly, Repeater 1. Both packets came straight to you.',
    next: null,
  ),
};

int _sentences(String p) => RegExp(r'[.!?](\s|$)').allMatches(p).length;

void main() {
  test('every scenario has its wording', () {
    expect(_expected.keys.toSet(), storyScenarios.keys.toSet());
    expect(storyScenarios.length, greaterThanOrEqualTo(12));
  });

  for (final e in storyScenarios.entries) {
    group(e.key, () {
      final story = NetworkStory.of(e.value);
      test('wording', () {
        expect(story.headline, _expected[e.key]!.headline);
        expect(story.findings.join(' '), _expected[e.key]!.paragraph);
        expect(story.nextStep, _expected[e.key]!.next);
        expect(
            story.paragraphText,
            [_expected[e.key]!.paragraph, _expected[e.key]!.next]
                .whereType<String>()
                .join(' '));
      });
      test('rules', () {
        final all = [story.headline, ...story.paragraph, ...story.more];
        final text = all.join(' ');
        // At most 3 sentences before the next step; nothing is dropped
        // (what didn't fit is in the ALSO lines).
        expect(_sentences(story.findings.join(' ')),
            lessThanOrEqualTo(NetworkStory.maxFindingSentences));
        expect(_sentences(story.findings.join(' ')), greaterThanOrEqualTo(1));
        expect(_sentences(story.paragraphText),
            greaterThanOrEqualTo(story.paragraph.length));
        // Never a bare zero, never "1 nodes" or "All 2".
        expect(text, isNot(matches(RegExp(r'(^|[^.\d])0 (nodes?|direct|%)'))));
        expect(text,
            isNot(matches(RegExp(r'\b1 (nodes|minutes|packets|hours)\b'))));
        expect(text, isNot(contains('All 2 ')));
        expect(text, isNot(contains('All 1 ')));
        expect(text, isNot(contains('one more nodes')));
        // The headline's count is the one count.
        final heard = e.value.heard;
        if (heard.total > 0) {
          expect(story.headline, contains('${heard.total} node'));
        } else {
          expect(story.headline, startsWith('Nothing was heard'));
          expect(story.nextStep, isNotNull, reason: 'a next step');
        }
        // Nothing came directly: says so in words and gives a next step.
        if (heard.total > 0 && heard.direct == 0) {
          expect(
              story.paragraphText,
              anyOf(
                  contains('reached you directly'),
                  contains('reach you directly'),
                  contains('out of direct range')));
          expect(story.nextStep, isNotNull);
        }
        // Units: never miles in a km scenario.
        if (!e.value.miles) expect(text, isNot(contains('mile')));
      });
    });
  }

  test('relays seen only by a byte are not in the count', () {
    final h = ownerExample.heard;
    expect(h.total, 88);
    expect(h.direct, 8);
    expect(h.viaRelay, 80);
    expect(h.relayOnly, 12);
    expect(h.label, '88 nodes (8 direct)');
  });

  test('field drive: two meshes counted apart and added up', () {
    final h = fieldDrive.heard;
    expect(h.label, '17 nodes (5 direct)');
    expect(h.byMesh['meshtastic']!.total, 9);
    expect(h.byMesh['meshtastic']!.direct, 5);
    expect(h.byMesh['meshcore']!.total, 8);
    expect(h.byMesh['meshcore']!.direct, 0);
    expect(h.relayOnly, 1);
    final s = NetworkStory.of(fieldDrive);
    // The silent start is the most telling finding of this drive.
    expect(s.findings.last, 'The first 10 minutes were silent.');
    expect(s.more.first, contains('none answered'));
    expect(s.more.join(' '), contains('dropped once, for 45 seconds'));
  });

  group('ranking: a silent start and unanswered traces beat coverage and '
      'weather', () {
    const thin = NetworkStoryFacts(
      routeM: 5000,
      duration: Duration(minutes: 20),
      nodes: [
        StoryNode(
            nodeNum: 0x11110029,
            name: 'Hilltop',
            direct: true,
            bestMarginDb: 14),
      ],
      directCoveredPercent: 30,
      heardCoveredPercent: 30,
      temperatures: [StoryReading('Hilltop', 21)],
      directPackets: 4,
    );

    test('a silent start reaches the paragraph', () {
      final s = NetworkStory.of(const NetworkStoryFacts(
        routeM: 5000,
        duration: Duration(minutes: 20),
        nodes: [
          StoryNode(
              nodeNum: 0x11110029,
              name: 'Hilltop',
              direct: true,
              bestMarginDb: 14),
        ],
        directCoveredPercent: 30,
        heardCoveredPercent: 30,
        temperatures: [StoryReading('Hilltop', 21)],
        directPackets: 4,
        quietAtStart: Duration(minutes: 7),
      ));
      expect(s.findings.last, 'The first 7 minutes were silent.');
      expect(s.more.first, startsWith('Something reached you directly'));
      expect(s.more.join(' '), contains('sent its weather'));
    });

    test('unanswered traces reach the paragraph', () {
      final s = NetworkStory.of(const NetworkStoryFacts(
        routeM: 5000,
        duration: Duration(minutes: 20),
        nodes: [
          StoryNode(
              nodeNum: 0x11110029,
              name: 'Hilltop',
              direct: true,
              bestMarginDb: 14),
        ],
        directCoveredPercent: 30,
        heardCoveredPercent: 30,
        tracesSent: 2,
        tracesAnswered: 0,
      ));
      expect(s.findings.last, contains('none answered'));
      expect(s.nextStep, contains('trace route from a stop near Hilltop'));
      expect(s.more.first, startsWith('Something reached you directly'));
    });

    test('without them, coverage comes first', () {
      final s = NetworkStory.of(thin);
      expect(s.findings.last, startsWith('Something reached you directly'));
      expect(s.more.first, contains('sent its weather'));
    });
  });

  test('units', () {
    expect(storyDistance(19.9 * 1609.344, miles: true), '19.9 miles');
    expect(storyDistance(1609.344, miles: true), '1.0 mile');
    expect(storyDistance(100, miles: true), '330 feet');
    expect(storyDistance(48200, miles: false), '48.2 km');
    expect(storyDistance(650, miles: false), '650 m');
    expect(storyDuration(const Duration(seconds: 45)), '45 seconds');
    expect(storyDuration(const Duration(minutes: 1)), '1 minute');
    expect(storyDuration(const Duration(minutes: 72)), '1 hour 12 minutes');
    expect(storyTemperature(35.4, miles: false), '35.4\u00a0°C');
    expect(storyTemperature(35.4, miles: true), '35.4\u00a0°C (95.7\u00a0°F)');
  });
}
