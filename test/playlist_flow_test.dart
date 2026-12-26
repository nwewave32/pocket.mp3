import 'dart:io';
import 'dart:ui' show CheckedState;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:pocket_mp3/design/design_preview.dart';
import 'package:pocket_mp3/design/widgets/player_controls.dart';
import 'package:pocket_mp3/design/widgets/track_row.dart';
import 'package:pocket_mp3/library/mp3_library.dart';

import 'fake_audio_engine.dart';
import 'test_helpers.dart';

/// F13–F15 in the app: playlists, swiping right, selecting several.
void main() {
  late Directory docs;
  late FakeAudioEngine engine;

  Future<void> launch(WidgetTester tester) async {
    engine = FakeAudioEngine();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(DesignPreviewApp(
      library: Mp3Library(directory: () async => docs, picker: () async => const []),
      engine: engine,
    ));
    await settleIo(tester);
  }

  Future<void> start(WidgetTester tester) async {
    phone(tester);
    docs = await tempRoot(tester, 'playlist_test');
    for (final n in ['A', 'B', 'C', 'D']) {
      File(p.join(docs.path, 'Song $n.mp3')).writeAsStringSync('ID3');
    }
    await launch(tester);
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder key(String label) => find.bySemanticsLabel(label);

  Future<void> swipeRight(WidgetTester tester, String title) async {
    await tester.timedDrag(find.text(title), const Offset(500, 0), const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  Future<void> name(WidgetTester tester, String name) async {
    await tester.enterText(find.byType(CupertinoTextField), name);
    await tester.pump();
    await tap(tester, find.text('Save'));
  }

  /// "Gym" with songs C, A, B in that order.
  Future<void> makeGym(WidgetTester tester) async {
    await swipeRight(tester, 'Song C');
    await tap(tester, find.text('New Playlist…'));
    await name(tester, 'Gym');
    for (final (i, t) in ['Song A', 'Song B'].indexed) {
      await swipeRight(tester, t);
      await tap(tester, find.text('Gym · ${i == 0 ? '1 song' : '2 songs'}'));
    }
  }

  Future<void> openGym(WidgetTester tester) async {
    await tap(tester, find.text('PLAYLISTS'));
    await tap(tester, find.text('Gym'));
  }

  List<String> queue() => [for (final path in engine.queue) p.basenameWithoutExtension(path)];

  testWidgets('swiping right adds to a new or existing playlist; the song stays', (tester) async {
    await start(tester);
    await swipeRight(tester, 'Song C');
    expect(find.byType(CupertinoActionSheet), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    expect(key('Add'), findsNothing, reason: 'the row closed');

    await makeGym(tester);
    expect(find.text('LIBRARY · 4'), findsOneWidget);
    expect(find.text('Added "Song B" to "Gym".'), findsOneWidget);

    await tap(tester, find.text('PLAYLISTS'));
    expect(find.text('3 songs'), findsOneWidget);
  });

  testWidgets('a playlist plays in its order while the Library still lists everything',
      (tester) async {
    await start(tester);
    await makeGym(tester);
    await openGym(tester);
    await tap(tester, find.text('Song A'));
    expect(queue(), ['Song C', 'Song A', 'Song B']);

    await tap(tester, key('Back to Playlists'));
    await tap(tester, find.text('SONGS'));
    expect(find.text('LIBRARY · 4'), findsOneWidget);
    expect(find.text('Song D'), findsOneWidget);
    expect(tester.widget<SoftMiniPlayer>(find.byType(SoftMiniPlayer)).title, 'Song A');

    await tap(tester, find.text('Song D'));
    expect(queue(), ['Song A', 'Song B', 'Song C', 'Song D']);
  });

  testWidgets('dragging a playing playlist into order keeps the song playing', (tester) async {
    await start(tester);
    await makeGym(tester);
    await openGym(tester);
    await tap(tester, find.text('Song C'));
    await tap(tester, key('Edit'));

    final handle = find.byIcon(Icons.drag_handle_rounded).first;
    await tester.timedDrag(handle, const Offset(0, 120), const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(queue(), ['Song A', 'Song B', 'Song C']);
    expect(engine.loads, 1);
    expect(engine.playing, isTrue);
    expect(p.basename(engine.currentPath!), 'Song C.mp3');
  });

  testWidgets('Edit renames, and removes songs without deleting files', (tester) async {
    await start(tester);
    await makeGym(tester);
    await openGym(tester);
    await tap(tester, key('Edit'));
    await tap(tester, key('Rename'));
    await tester.enterText(find.byType(CupertinoTextField), '   ');
    await tester.pump();
    await tap(tester, find.text('Save'));
    expect(find.byType(CupertinoAlertDialog), findsOneWidget, reason: 'blank');
    await name(tester, 'Run');

    await tap(tester, find.text('Song A'));
    await tap(tester, find.text('Song B'));
    expect(find.text('2 SELECTED'), findsOneWidget);
    await tap(tester, key('Remove'));
    expect(find.text('Song A'), findsNothing);
    expect(find.text('Song C'), findsOneWidget);
    expect(File(p.join(docs.path, 'Song A.mp3')).existsSync(), isTrue);

    await swipeAllTheWay(tester, 'Song C');
    expect(find.text('No songs yet'), findsOneWidget);

    await launch(tester);
    await tap(tester, find.text('PLAYLISTS'));
    expect(find.text('Run'), findsOneWidget);
    expect(find.text('0 songs'), findsOneWidget);
  });

  testWidgets('deleting the playing playlist asks, and the song plays on into the library',
      (tester) async {
    await start(tester);
    await makeGym(tester);
    await openGym(tester);
    await tap(tester, find.text('Song C'));
    await tap(tester, key('Back to Playlists'));

    await swipeAllTheWay(tester, 'Gym');
    await tap(tester, find.text('Cancel'));
    expect(find.text('Gym'), findsOneWidget);

    await swipeAllTheWay(tester, 'Gym');
    await tap(tester, find.text('Delete').last);
    expect(find.text('No playlists yet'), findsOneWidget);
    expect(engine.loads, 1);
    expect(engine.playing, isTrue);
    expect(p.basename(engine.currentPath!), 'Song C.mp3');
    expect(queue(), ['Song A', 'Song B', 'Song C', 'Song D']);
  });

  testWidgets('select several and delete them together, with Undo', (tester) async {
    await start(tester);
    await makeGym(tester);

    await tap(tester, key('Select'));
    await tap(tester, find.text('Song A'));
    await tap(tester, find.text('Song C'));
    expect(find.byType(SoftMiniPlayer), findsNothing, reason: 'a tap ticks, not plays');
    await tap(tester, key('Delete'));
    expect(find.text('Delete 2 songs?'), findsOneWidget);
    await tap(tester, find.text('Cancel').last);
    expect(find.text('2 SELECTED'), findsOneWidget, reason: 'still selecting');

    await tap(tester, key('Delete'));
    await tap(tester, find.text('Delete').last);
    expect(find.text('LIBRARY · 2'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(find.text('LIBRARY · 4'), findsOneWidget);

    // Undone: also still in the playlist, in place.
    await openGym(tester);
    await tap(tester, find.text('Song B'));
    expect(queue(), ['Song C', 'Song A', 'Song B']);
  });

  testWidgets('select all and add them to a playlist', (tester) async {
    await start(tester);
    await makeGym(tester);
    await tap(tester, key('Select'));
    await tap(tester, key('All'));
    await tap(tester, key('Add to playlist'));
    await tap(tester, find.text('Gym · 3 songs'));
    expect(find.text('LIBRARY · 4'), findsOneWidget, reason: 'selecting ended');
    await openGym(tester);
    expect(find.text('Song D'), findsOneWidget);
  });

  testWidgets('Edit adds songs that are not in the playlist yet', (tester) async {
    await start(tester);
    await makeGym(tester);
    await openGym(tester);
    await tap(tester, key('Edit'));
    expect(key('Add to playlist'), findsNothing);

    await tap(tester, key('Add songs'));
    expect(find.text('Song D'), findsOneWidget);
    expect(find.text('Song A'), findsNothing, reason: 'already in');
    await tap(tester, key('Cancel'));
    expect(find.text('Song D'), findsNothing);

    await tap(tester, key('Add songs'));
    await tap(tester, find.text('Song D'));
    await tap(tester, key('Add 1 song'));
    expect(find.text('Added "Song D" to "Gym".'), findsOneWidget);
    expect(find.text('Song D'), findsOneWidget);
    expect(key('Done'), findsOneWidget, reason: 'still editing');

    await tap(tester, key('Add songs'));
    expect(find.text('Nothing to add'), findsOneWidget);
    await tap(tester, key('Cancel'));
    await tap(tester, key('Done'));
    await tap(tester, find.text('Song C'));
    expect(queue(), ['Song C', 'Song A', 'Song B', 'Song D']);
  });

  testWidgets('a message is a little wider than the list and clear of the bar', (tester) async {
    await start(tester);
    await tap(tester, find.text('Song A'));
    await swipeAllTheWay(tester, 'Song D');
    final message = tester.getRect(
        find.descendant(of: find.byType(SnackBar), matching: find.byType(Material)).first);
    final panel = tester.getRect(find.byType(TrackListPanel));
    expect((message.left, message.right), (panel.left - 6, panel.right + 6));
    expect(message.bottom, panel.bottom + 6);
    expect(message.bottom, lessThan(tester.getRect(find.byType(SoftMiniPlayer)).top));
  });

  testWidgets('adding a song leaves Undo of a delete in place', (tester) async {
    await start(tester);
    await swipeAllTheWay(tester, 'Song D');
    await swipeRight(tester, 'Song A');
    await tap(tester, find.text('New Playlist…'));
    await name(tester, 'Gym');
    await tap(tester, find.text('Undo'));
    expect(find.text('Song D'), findsOneWidget);
    expect(find.text('Added "Song A" to "Gym".'), findsOneWidget);
  });

  testWidgets('VoiceOver can add through the row\'s actions and tick rows', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester);
    var row = tester.getSemantics(find.bySemanticsLabel(RegExp('^Song A')));
    final id =
        CustomSemanticsAction.getIdentifier(const CustomSemanticsAction(label: 'Add to Playlist'));
    row.owner!.performAction(row.id, SemanticsAction.customAction, id);
    await tester.pumpAndSettle();
    expect(find.text('New Playlist…'), findsOneWidget);
    await tap(tester, find.text('Cancel'));

    await tap(tester, key('Select'));
    row = tester.getSemantics(find.bySemanticsLabel(RegExp('^Song A')));
    row.owner!.performAction(row.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    row = tester.getSemantics(find.bySemanticsLabel(RegExp('^Song A')));
    expect(row.getSemanticsData().flagsCollection.isChecked, CheckedState.isTrue);
    semantics.dispose();
  });
}
