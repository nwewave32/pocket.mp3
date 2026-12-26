import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pocket_mp3/design/theme.dart';
import 'package:pocket_mp3/design/widgets/player_controls.dart';
import 'package:pocket_mp3/design/widgets/soft_segments.dart';
import 'package:pocket_mp3/design/widgets/track_row.dart';

/// What iOS needs to read a control's state aloud. It calls a ticked row or a
/// switch "dimmed" unless it's marked enabled, and it names the current choice
/// of a group only when that one is marked selected.
void main() {
  Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
        MaterialApp(theme: buildSoftTheme(Brightness.light), home: Scaffold(body: Center(child: child))),
      );

  SemanticsFlags flags(WidgetTester tester, Pattern label) =>
      tester.getSemantics(find.bySemanticsLabel(label)).getSemanticsData().flagsCollection;

  /// Only [on] of [labels] may be read as the current choice.
  void expectChoice(WidgetTester tester, List<String> labels, String on) {
    for (final label in labels) {
      expect(flags(tester, label).isSelected, label == on ? Tristate.isTrue : Tristate.isFalse,
          reason: label);
    }
  }

  testWidgets('a row to tick isn\'t dimmed, ticked or not', (tester) async {
    final handle = tester.ensureSemantics();
    for (final checked in [false, true]) {
      await show(tester,
          TrackRow(title: 'Song A', duration: '1:59', checked: checked, onTap: () {}));
      final row = flags(tester, RegExp('^Song A'));
      expect(row.isEnabled, Tristate.isTrue);
      expect(row.isChecked, checked ? CheckedState.isTrue : CheckedState.isFalse);
    }
    handle.dispose();
  });

  testWidgets('the playing row is only "selected" when there\'s nothing to tick', (tester) async {
    final handle = tester.ensureSemantics();
    for (final checked in [null, false, true]) {
      await show(
        tester,
        TrackRow(title: 'Song A', duration: '1:59', playing: true, checked: checked, onTap: () {}),
      );
      final row = flags(tester, 'Song A, 1:59, now playing');
      expect(row.isSelected == Tristate.isTrue, checked == null, reason: 'checked: $checked');
    }
    handle.dispose();
  });

  testWidgets('Shuffle isn\'t dimmed, on or off', (tester) async {
    final handle = tester.ensureSemantics();
    for (final on in [false, true]) {
      await show(tester, SoftShuffleSwitch(value: on, onChanged: (_) {}));
      final shuffle = flags(tester, 'Shuffle');
      expect(shuffle.isEnabled, Tristate.isTrue);
      expect(shuffle.isToggled, on ? Tristate.isTrue : Tristate.isFalse);
    }
    handle.dispose();
  });

  testWidgets('Repeat tells which mode is on', (tester) async {
    final handle = tester.ensureSemantics();
    for (final mode in SoftRepeat.values) {
      await show(tester, SoftRepeatSelector(value: mode, onChanged: (_) {}));
      expectChoice(tester, [for (final r in SoftRepeat.values) 'Repeat ${r.name}'],
          'Repeat ${mode.name}');
    }
    handle.dispose();
  });

  // SONGS / PLAYLISTS and Theme are both this switch.
  testWidgets('a word or icon switch tells which side is on', (tester) async {
    final handle = tester.ensureSemantics();
    for (final (value, on) in [(0, 'Songs'), (1, 'Dark')]) {
      await show(
        tester,
        SoftSegments<int>(
          value: value,
          onChanged: (_) {},
          segments: const [
            SoftSegment(0, 'SONGS', semanticLabel: 'Songs'),
            SoftSegment.icon(1, Icons.dark_mode, semanticLabel: 'Dark'),
          ],
        ),
      );
      expectChoice(tester, ['Songs', 'Dark'], on);
    }
    handle.dispose();
  });
}
