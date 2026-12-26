import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:pocket_mp3/design/design_preview.dart';
import 'package:pocket_mp3/design/screens/about_screen.dart';
import 'package:pocket_mp3/design/screens/library_screen.dart';
import 'package:pocket_mp3/design/screens/now_playing_screen.dart';
import 'package:pocket_mp3/design/screens/playlist_screen.dart';
import 'package:pocket_mp3/design/theme.dart';
import 'package:pocket_mp3/design/typography.dart';
import 'package:pocket_mp3/design/widgets/library_controls.dart';
import 'package:pocket_mp3/design/widgets/player_controls.dart';
import 'package:pocket_mp3/design/widgets/soft_key.dart';
import 'package:pocket_mp3/design/widgets/soft_segments.dart';
import 'package:pocket_mp3/design/widgets/soft_surface.dart';
import 'package:pocket_mp3/design/widgets/track_row.dart';
import 'package:pocket_mp3/library/mp3_library.dart';
import 'package:pocket_mp3/library/playlist_store.dart';

import 'fake_audio_engine.dart';
import 'test_helpers.dart';

Widget _wrap(Brightness b, Widget child) => MaterialApp(
      theme: buildSoftTheme(b),
      home: child,
    );

void main() {
  testWidgets('first run → import → library', (tester) async {
    phone(tester);
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('preview_test')))!;
    addTearDown(() => root.deleteSync(recursive: true));
    final picks = [
      for (final name in ['b song.mp3', 'A song.mp3'])
        (File(p.join(root.path, name))..writeAsStringSync('ID3')).path,
    ];
    final library = Mp3Library(
      directory: () async => Directory(p.join(root.path, 'Documents')),
      picker: () async => picks,
    );

    await withRealIo(tester, () => tester.pumpWidget(DesignPreviewApp(library: library, engine: FakeAudioEngine())));
    expect(find.text('POCKET.MP3'), findsOneWidget);

    await withRealIo(tester, () => tester.tap(find.text('Import MP3s')));

    expect(find.text('LIBRARY · 2'), findsOneWidget);
    // F4: A→Z, ".mp3" hidden; files with no audio frame have no length.
    final a = tester.getTopLeft(find.text('A song')).dy;
    final b = tester.getTopLeft(find.text('b song')).dy;
    expect(a, lessThan(b));
    expect(find.text('--:--'), findsNWidgets(2));
  });

  testWidgets('F5: a deleted track stays gone after the next import', (tester) async {
    phone(tester);
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('delete_test')))!;
    addTearDown(() => root.deleteSync(recursive: true));
    final docs = Directory(p.join(root.path, 'Documents'))..createSync();
    for (final name in ['Old A.mp3', 'Old B.mp3']) {
      File(p.join(docs.path, name)).writeAsStringSync('ID3');
    }
    final newFile = File(p.join(root.path, 'New.mp3'))..writeAsStringSync('ID3');
    final library = Mp3Library(directory: () async => docs, picker: () async => [newFile.path]);

    await withRealIo(tester, () => tester.pumpWidget(DesignPreviewApp(library: library, engine: FakeAudioEngine())));
    expect(find.text('LIBRARY · 2'), findsOneWidget);

    await swipeAllTheWay(tester, 'Old A');
    expect(find.text('LIBRARY · 1'), findsOneWidget);
    await undoTimeOver(tester);

    expect(find.text('LIBRARY · 1'), findsOneWidget);
    expect(File(p.join(docs.path, 'Old A.mp3')).existsSync(), isFalse);

    await withRealIo(tester, () => tester.tap(find.bySemanticsLabel('Import MP3s')));

    expect(find.text('LIBRARY · 2'), findsOneWidget);
    expect(find.text('Old A'), findsNothing);
    expect(find.text('Old B'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
  });

  group('F5: swiping a row', () {
    late Directory docs;

    Future<void> start(WidgetTester tester) async {
      phone(tester);
      final root = await tempRoot(tester, 'swipe_test');
      docs = Directory(p.join(root.path, 'Documents'))..createSync();
      for (final name in ['Old A.mp3', 'Old B.mp3']) {
        File(p.join(docs.path, name)).writeAsStringSync('ID3');
      }
      final library = Mp3Library(directory: () async => docs, picker: () async => const []);
      await tester.pumpWidget(DesignPreviewApp(library: library, engine: FakeAudioEngine()));
      await settleIo(tester);
    }

    Finder sheet() => find.byType(CupertinoActionSheet);
    bool exists(String name) => File(p.join(docs.path, name)).existsSync();

    testWidgets('a short swipe reveals Delete and stays open; tapping it deletes', (tester) async {
      await start(tester);

      await tester.drag(find.text('Old A'), const Offset(-80, 0));
      await tester.pumpAndSettle();
      expect(sheet(), findsNothing);
      expect(find.bySemanticsLabel('Delete'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Delete'));
      await tester.pumpAndSettle();
      expect(sheet(), findsNothing);
      expect(find.text('Old A'), findsNothing);
      expect(find.text('Deleted "Old A".'), findsOneWidget);
    });

    for (final scale in [1.0, 1.5]) {
      testWidgets('the open Delete label stays on one line on a small phone (text ×$scale)',
          (tester) async {
        await start(tester);
        tester.view.physicalSize = const Size(750, 1334); // iPhone SE, 375×667 pt
        tester.view.devicePixelRatio = 2.0;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();

        await tester.drag(find.text('Old A'), const Offset(-80, 0));
        await tester.pumpAndSettle();

        final pane = tester.getRect(find.widgetWithText(SwipeActionBackground, 'Delete'));
        final label = tester.getRect(find.text('Delete'));
        expect(label.height, lessThan(15 * scale * 1.5), reason: 'wrapped onto two lines');
        expect(pane.contains(label.topLeft) && pane.contains(label.bottomRight - const Offset(1, 1)),
            isTrue, reason: 'label spills out of the pane');
      });
    }

    testWidgets('a full swipe deletes at once; Undo brings the track back', (tester) async {
      await start(tester);

      await swipeAllTheWay(tester, 'Old A');
      expect(sheet(), findsNothing);
      expect(find.text('LIBRARY · 1'), findsOneWidget);
      expect(exists('Old A.mp3'), isTrue, reason: 'still undoable');

      await tester.tap(find.text('Undo'));
      await undoTimeOver(tester);
      expect(find.text('Old A'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Old A')).dx, tester.getTopLeft(find.text('Old B')).dx);
      expect(exists('Old A.mp3'), isTrue);
    });

    testWidgets('the file goes once Undo is over', (tester) async {
      await start(tester);
      await swipeAllTheWay(tester, 'Old A');
      await undoTimeOver(tester);

      expect(find.text('Undo'), findsNothing);
      expect(exists('Old A.mp3'), isFalse);
      expect(exists('Old B.mp3'), isTrue);
    });

    testWidgets('leaving the app ends Undo and removes the file', (tester) async {
      await start(tester);
      await swipeAllTheWay(tester, 'Old A');
      leaveAndReturn(tester);
      await settleIo(tester);
      await tester.pumpAndSettle();

      expect(exists('Old A.mp3'), isFalse);
      expect(find.text('Undo'), findsNothing);
      expect(find.text('LIBRARY · 1'), findsOneWidget);
    });

    testWidgets('a second delete commits the first; Undo is for the second only', (tester) async {
      await start(tester);
      await swipeAllTheWay(tester, 'Old A');
      await swipeAllTheWay(tester, 'Old B');
      await settleIo(tester);
      await tester.pumpAndSettle();
      expect(exists('Old A.mp3'), isFalse);
      expect(exists('Old B.mp3'), isTrue);

      await tester.tap(find.text('Undo'));
      await undoTimeOver(tester);
      expect(find.text('Old A'), findsNothing);
      expect(find.text('Old B'), findsOneWidget);
      expect(exists('Old B.mp3'), isTrue);
    });

    testWidgets('Undo does not cover the mini player', (tester) async {
      await start(tester);
      await tester.tap(find.text('Old B'));
      await tester.pumpAndSettle();
      await swipeAllTheWay(tester, 'Old A');

      final undo = tester.getRect(find.text('Undo'));
      expect(undo.bottom, lessThan(tester.getRect(find.byType(SoftMiniPlayer)).top));
    });

    testWidgets('tapping an open row closes it instead of playing', (tester) async {
      await start(tester);
      await tester.drag(find.text('Old A'), const Offset(-80, 0));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Old A'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Delete'), findsNothing);
      expect(find.byType(SoftMiniPlayer), findsNothing);
    });

    testWidgets('VoiceOver can tap rows, keys, the mini player and the open Delete button',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await start(tester);

      Future<void> voiceOverTap(Pattern label) async {
        final node = tester.getSemantics(find.bySemanticsLabel(label));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue, reason: '$label');
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await tester.pumpAndSettle();
      }

      await voiceOverTap(RegExp('^Old A'));
      expect(find.byType(SoftMiniPlayer), findsOneWidget);

      await voiceOverTap('Open Now Playing: Old A');
      expect(find.text('NOW PLAYING'), findsOneWidget);
      await voiceOverTap('Repeat one');
      expect(find.text('RPT ONE'), findsOneWidget);
      await voiceOverTap('Pause');
      expect(find.text('‖ PAUSE'), findsOneWidget);
      await voiceOverTap('Close');

      await tester.drag(find.text('Old B'), const Offset(-80, 0));
      await tester.pumpAndSettle();
      await voiceOverTap('Delete');
      expect(find.text('Deleted "Old B".'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets("VoiceOver can delete through the row's actions", (tester) async {
      final semantics = tester.ensureSemantics();
      await start(tester);

      final row = tester.getSemantics(find.bySemanticsLabel(RegExp('^Old A')));
      final id = CustomSemanticsAction.getIdentifier(const CustomSemanticsAction(label: 'Delete'));
      expect(row.getSemanticsData().customSemanticsActionIds, contains(id));

      row.owner!.performAction(row.id, SemanticsAction.customAction, id);
      await tester.pumpAndSettle();
      expect(find.text('Deleted "Old A".'), findsOneWidget);
      semantics.dispose();
    });
  });

  Widget nowPlaying({VoidCallback? onClose, SoftRepeat repeat = SoftRepeat.all, ValueChanged<SoftRepeat>? onRepeat}) =>
      _wrap(
        Brightness.light,
        NowPlayingScreen(
          title: 'Lecture 01',
          trackNumber: 1,
          trackCount: 2,
          playing: true,
          position: Duration.zero,
          duration: const Duration(minutes: 3),
          shuffle: false,
          repeat: repeat,
          onClose: onClose ?? () {},
          onPlayPause: () {},
          onPrevious: () {},
          onNext: () {},
          onSeek: (_) {},
          onShuffleChanged: (_) {},
          onRepeatChanged: onRepeat ?? (_) {},
        ),
      );

  testWidgets('Now Playing closes on a slow pull past the threshold, not on a short one',
      (tester) async {
    phone(tester);
    var closed = 0;
    await tester.pumpWidget(nowPlaying(onClose: () => closed++));

    // Slow and short: springs back.
    await tester.timedDrag(find.text('NOW PLAYING'), const Offset(0, 80), const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(closed, 0);

    // Slow but long, starting on the grabber area: closes.
    await tester.timedDrag(find.text('NOW PLAYING'), const Offset(0, 200), const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(closed, 1);
  });

  testWidgets('F11: tapping the repeat switch steps off → all → one → off; labels pick directly',
      (tester) async {
    phone(tester);
    var repeat = SoftRepeat.off;
    await tester.pumpWidget(StatefulBuilder(
      builder: (context, setState) => nowPlaying(
        repeat: repeat,
        onRepeat: (r) => setState(() => repeat = r),
      ),
    ));
    final knobWell = find.byType(SoftRepeatSelector);

    final seen = <SoftRepeat>[];
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(tester.getTopLeft(knobWell) + const Offset(87, 22));
      await tester.pump();
      seen.add(repeat);
    }
    expect(seen, [SoftRepeat.all, SoftRepeat.one, SoftRepeat.off]);

    await tester.tap(find.bySemanticsLabel('Repeat one'));
    await tester.pump();
    expect(repeat, SoftRepeat.one);
  });

  LibraryScreen libraryScreen({
    Key? key,
    List<SoftTrack> tracks = const [SoftTrack(id: 'a', title: 'Old A')],
    List<Playlist> playlists = const [],
    NowBar? now,
    Future<void> Function(Playlist)? onDeletePlaylist,
  }) =>
      LibraryScreen(
        key: key,
        tracks: tracks,
        now: now,
        onTrackTap: (_) {},
        onDelete: (_) {},
        onDeleteSelected: (_) async => false,
        onAdd: (_) async => false,
        onImport: () {},
        onAbout: () {},
        playlists: playlists,
        onNewPlaylist: () {},
        onOpenPlaylist: (_) {},
        onDeletePlaylist: onDeletePlaylist ?? (_) async {},
      );

  void smallPhone(WidgetTester tester, {double textScale = 1}) {
    tester.view.physicalSize = const Size(750, 1334); // iPhone SE, 375×667 pt
    tester.view.devicePixelRatio = 2.0;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  testWidgets('the Library title and its count clear the header keys on a small phone',
      (tester) async {
    smallPhone(tester);
    await tester.pumpWidget(_wrap(
      Brightness.light,
      libraryScreen(
          tracks: [for (var i = 0; i < 1000; i++) SoftTrack(id: '$i', title: 'Track $i')]),
    ));

    final title = tester.getRect(find.text('LIBRARY · 1000'));
    for (final key in ['About', 'Import MP3s']) {
      final rect = tester.getRect(find.bySemanticsLabel(key));
      expect(title.overlaps(rect), isFalse, reason: '$key overlaps the title');
    }
    // Not cut off either.
    final text = tester.renderObject<RenderParagraph>(find.text('LIBRARY · 1000'));
    expect(text.didExceedMaxLines, isFalse);
  });

  testWidgets('counts in the header are never cut off, even with the largest text', (tester) async {
    smallPhone(tester, textScale: 3.12);
    await tester.pumpWidget(_wrap(
      Brightness.light,
      libraryScreen(
          tracks: [for (var i = 0; i < 1000; i++) SoftTrack(id: '$i', title: 'Track $i')]),
    ));

    void fits(String title, List<String> keys) {
      expect(tester.renderObject<RenderParagraph>(find.text(title)).didExceedMaxLines, isFalse,
          reason: title);
      for (final key in keys) {
        expect(
            tester.getRect(find.text(title)).overlaps(tester.getRect(find.bySemanticsLabel(key))),
            isFalse,
            reason: '$key overlaps $title');
      }
    }

    fits('LIBRARY · 1000', ['About', 'Import MP3s']);
    await tester.tap(find.text('PLAYLISTS'));
    await tester.pumpAndSettle();
    fits('PLAYLISTS · 0', ['About', 'New Playlist']);
    await tester.tap(find.text('SONGS'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Select'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('All'));
    await tester.pumpAndSettle();
    fits('1000 SELECTED', ['Cancel', 'All']);
  });

  testWidgets('the list fills the space above the bar, however few tracks there are', (tester) async {
    for (final small in [true, false]) {
      small ? smallPhone(tester) : phone(tester);
      for (final count in [1, 50]) {
        final list = [for (var i = 0; i < count; i++) SoftTrack(id: '$i', title: 'Track $i')];
        final playing = NowBar(
          trackId: '0',
          title: 'Track 0',
          duration: null,
          progress: 0,
          playing: true,
          onOpen: () {},
          onPlayPause: () {},
        );
        await tester.pumpWidget(_wrap(
          Brightness.light,
          libraryScreen(key: UniqueKey(), tracks: list, now: playing),
        ));
        final screen = tester.getSize(find.byType(LibraryScreen));
        final panel = tester.getRect(find.byType(TrackListPanel));
        final player = tester.getRect(find.byType(SoftMiniPlayer));
        expect(panel.bottom, player.top - 12);
        expect((panel.left, panel.right), (16, screen.width - 16));
        expect((player.left, player.right), (panel.left, panel.right));
        expect(player.bottom, screen.height - 12);

        // Selecting swaps the bar without moving the panel's end.
        await tester.tap(find.bySemanticsLabel('Select'));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(SelectionBar)), player);
        expect(tester.getRect(find.byType(TrackListPanel)).bottom, panel.bottom);
      }
    }
  });

  testWidgets('while selecting: Cancel on the left, All in the panel, Delete left of Add', (tester) async {
    smallPhone(tester);
    await tester.pumpWidget(_wrap(Brightness.light, libraryScreen()));
    await tester.tap(find.bySemanticsLabel('Select'));
    await tester.pumpAndSettle();
    double x(String key) => tester.getCenter(find.bySemanticsLabel(key)).dx;
    SoftTextKey button(String label) => tester.widget(find.widgetWithText(SoftTextKey, label));

    expect(x('Cancel'), lessThan(100));
    expect(find.descendant(of: find.byType(TrackListPanel), matching: find.text('ALL')),
        findsOneWidget);
    expect(x('Delete'), lessThan(x('Add to playlist')));
    expect(button('Delete').onPressed, isNull);
    expect(button('Add to playlist').onPressed, isNull);
    expect(find.byIcon(Icons.check_rounded), findsNothing);

    // The only track, so All is ticked with it.
    await tester.tap(find.text('Old A'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    expect(button('Delete').onPressed, isNotNull);
    expect(button('Add to playlist').onPressed, isNotNull);
  });

  testWidgets('All ticks and unticks every track, and follows single ones', (tester) async {
    phone(tester);
    await tester.pumpWidget(_wrap(
      Brightness.light,
      libraryScreen(tracks: const [SoftTrack(id: 'a', title: 'A'), SoftTrack(id: 'b', title: 'B')]),
    ));
    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    bool all() => tester.widget<SelectAllRow>(find.byType(SelectAllRow)).checked;
    await tap(find.bySemanticsLabel('Select'));
    expect(all(), isFalse);
    await tap(find.text('ALL'));
    expect((find.text('2 SELECTED').evaluate().length, all()), (1, true));
    await tap(find.text('B'));
    expect((find.text('1 SELECTED').evaluate().length, all()), (1, false));
    await tap(find.text('ALL'));
    await tap(find.text('ALL'));
    expect((find.text('0 SELECTED').evaluate().length, all()), (1, false));
  });

  testWidgets('the first and last rows reach the panel edges, with no gap', (tester) async {
    smallPhone(tester);
    // A bottom safe area must not turn into padding under the last row.
    tester.view.padding = const FakeViewPadding(bottom: 68);
    tester.view.viewPadding = const FakeViewPadding(bottom: 68);
    final many = [for (var i = 0; i < 30; i++) SoftTrack(id: '$i', title: 'Track $i')];
    Rect row(String title) => tester.getRect(find.widgetWithText(TrackRow, title));
    Rect panel() => tester.getRect(find.byType(TrackListPanel));
    Future<void> toEnd() async {
      await tester.fling(find.byType(TrackListPanel), const Offset(0, -3000), 5000);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(_wrap(Brightness.light, libraryScreen(tracks: many)));
    expect(row('Track 0').top, panel().top);
    await toEnd();
    expect(row('Track 29').bottom, panel().bottom);

    for (final playlist in [false, true]) {
      await tester.pumpWidget(_wrap(
        Brightness.light,
        playlist
            ? PlaylistScreen(
                name: 'Gym',
                tracks: many,
                now: null,
                onBack: () {},
                onTrackTap: (_) {},
                onRemove: (_) {},
                onAdd: (_) async {},
                onAddSongs: () {},
                onReorder: (_, _) {},
                onRename: () {},
              )
            : libraryScreen(key: UniqueKey(), tracks: many),
      ));
      await tester.tap(find.bySemanticsLabel(playlist ? 'Edit' : 'Select'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ALL'));
      await tester.pumpAndSettle();
      final all = tester.getRect(find.byType(SelectAllRow));
      expect(all.top, panel().top);
      expect(row('Track 0').top, all.bottom);
      expect((row('Track 0').left, row('Track 0').right), (panel().left, panel().right));
      await toEnd();
      expect(row('Track 29').bottom, panel().bottom);
      expect(tester.widget<TrackRow>(find.widgetWithText(TrackRow, 'Track 29')).showDivider, isFalse);
      expect(tester.getRect(find.byType(SelectAllRow)), all, reason: 'All stays in view');
    }
  });

  testWidgets('SONGS and PLAYLISTS sit in the middle of a knob that fits them', (tester) async {
    for (final scale in [1.0, 3.12]) {
      smallPhone(tester, textScale: scale);
      await tester.pumpWidget(_wrap(Brightness.light, libraryScreen(key: UniqueKey())));
      for (final label in ['SONGS', 'PLAYLISTS']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        final knob = tester.getRect(find.descendant(
            of: find.byType(SoftSegments<bool>), matching: find.byType(SoftKnob)));
        final text = tester.getRect(find.text(label));
        // The last letter's spacing is part of the text.
        expect(text.center.dx - SoftText.microLabelSpacing / 2, closeTo(knob.center.dx, 0.6),
            reason: '$label at $scale');
        expect(text.left - knob.left, greaterThan(8));
        expect(knob.right - text.right, greaterThan(8));
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('song titles are not cut off at the bottom at any text size', (tester) async {
    for (final scale in [1.0, 1.35, 1.94, 2.35, 3.12]) {
      smallPhone(tester, textScale: scale);
      await tester.pumpWidget(_wrap(Brightness.light, libraryScreen(key: UniqueKey())));
      await tester.tap(find.bySemanticsLabel('Select'));
      await tester.pumpAndSettle();
      final title = tester.renderObject<RenderParagraph>(find.text('Old A'));
      final row = tester.getSize(find.byType(TrackRow)).height;
      expect(title.size.height, greaterThanOrEqualTo(22 * scale - 0.5), reason: '×$scale');
      expect(row, greaterThanOrEqualTo(title.size.height));
      expect(tester.getSize(find.byType(SelectAllRow)).height, row);
      if (scale <= 1.35) expect(row, 52);
    }
  });

  testWidgets('word keys are set like SONGS; Edit and Rename are icons', (tester) async {
    phone(tester);
    String? font(String text) => tester.widget<Text>(find.text(text)).style!.fontFamily;
    await tester.pumpWidget(_wrap(Brightness.light, libraryScreen()));
    expect(font('SELECT'), font('SONGS'));
    await tester.tap(find.bySemanticsLabel('Select'));
    await tester.pumpAndSettle();
    expect((font('ALL'), font('CANCEL')), ('JetBrainsMono', 'JetBrainsMono'));

    await tester.pumpWidget(_wrap(
      Brightness.light,
      PlaylistScreen(
        name: 'Gym',
        tracks: const [SoftTrack(id: 'a', title: 'A')],
        now: null,
        onBack: () {},
        onTrackTap: (_) {},
        onRemove: (_) {},
        onAdd: (_) async {},
        onAddSongs: () {},
        onReorder: (_, _) {},
        onRename: () {},
      ),
    ));
    expect(find.text('EDIT'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('RENAME'), findsNothing);
    expect(find.bySemanticsLabel('Rename'), findsOneWidget);
  });

  testWidgets('an unexpected error while asking is logged and the row closes', (tester) async {
    phone(tester);
    await tester.pumpWidget(_wrap(
      Brightness.light,
      libraryScreen(
        playlists: const [Playlist(id: '1', name: 'Gym')],
        onDeletePlaylist: (_) async => throw StateError('no such playlist'),
      ),
    ));
    await tester.tap(find.text('PLAYLISTS'));
    await tester.pumpAndSettle();
    await tester.drag(find.text('Gym'), const Offset(-80, 0));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Delete'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isStateError);
    expect(find.bySemanticsLabel('Delete'), findsNothing);
  });

  for (final scale in [1.0, 1.5, 3.12]) {
    testWidgets('About fits a small phone or scrolls to its end (text ×$scale)', (tester) async {
      smallPhone(tester, textScale: scale);
      await tester.pumpWidget(_wrap(
        Brightness.light,
        AboutScreen(
          version: '1.0.0 (1)',
          themeMode: ThemeMode.dark,
          onThemeMode: (_) {},
          onBack: () {},
          onPrivacyPolicy: () {},
          onLicenses: () {},
        ),
      ));
      // Set like the title, with the light in the middle of its first line.
      final promise = find.text('YOUR FILES STAY ON THIS PHONE');
      final style = tester.widget<Text>(promise).style!;
      final title = tester.widget<Text>(find.text('ABOUT')).style!;
      expect((style.fontFamily, style.fontSize, style.fontWeight, style.letterSpacing),
          (title.fontFamily, title.fontSize, title.fontWeight, title.letterSpacing));
      final led = tester.getRect(find.byType(SoftLed));
      expect(led.center.dy - tester.getRect(promise).top, closeTo(13 * 1.4 * scale / 2, 0.6));
      if (scale == 1) {
        final card = tester.getRect(find.byType(SoftSegments<ThemeMode>));
        expect(card.right, 375 - 16 - 12, reason: 'in line with the keys below');
        expect(tester.getRect(find.text('1.0.0 (1)')).right, 375 - 16 - 18);
      }
      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -9000));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.textContaining('© 2026')).bottom, lessThanOrEqualTo(667));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('VoiceOver can open the About links', (tester) async {
    final semantics = tester.ensureSemantics();
    phone(tester);
    final opened = <String>[];
    await tester.pumpWidget(_wrap(
      Brightness.light,
      AboutScreen(
        themeMode: ThemeMode.system,
        onThemeMode: (_) {},
        version: '1.0.0 (1)',
        onBack: () => opened.add('back'),
        onPrivacyPolicy: () => opened.add('privacy'),
        onLicenses: () => opened.add('licenses'),
      ),
    ));
    for (final label in ['Privacy Policy, Opens in browser', 'Open Source Licenses', 'Back to Library']) {
      final node = tester.getSemantics(find.bySemanticsLabel(label));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue, reason: label);
      node.owner!.performAction(node.id, SemanticsAction.tap);
    }
    expect(opened, ['privacy', 'licenses', 'back']);
    semantics.dispose();
  });

  const long = 'A very long name that does not fit on one line of a small phone';
  final now = NowBar(
    trackId: 'a',
    title: long,
    duration: const Duration(hours: 1, minutes: 2),
    progress: 0.4,
    playing: true,
    onOpen: () {},
    onPlayPause: () {},
  );
  const tracks = [SoftTrack(id: 'a', title: long), SoftTrack(id: 'b', title: '강의 2')];

  for (final b in Brightness.values) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('Library, selecting and playlists fit a small phone ($b, text ×$scale)',
          (tester) async {
        smallPhone(tester, textScale: scale);
        await tester.pumpWidget(_wrap(
          b,
          libraryScreen(
              tracks: tracks, now: now, playlists: const [Playlist(id: '1', name: long)]),
        ));
        await tester.tap(find.bySemanticsLabel('Select'));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('All'));
        await tester.pumpAndSettle();
        expect(find.text('2 SELECTED'), findsOneWidget);
        await tester.tap(find.bySemanticsLabel('Cancel'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('PLAYLISTS'));
        await tester.pumpAndSettle();
        expect(find.text('PLAYLISTS · 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('A playlist and its Edit mode fit a small phone ($b, text ×$scale)',
          (tester) async {
        smallPhone(tester, textScale: scale);
        for (final list in [tracks, const <SoftTrack>[]]) {
          await tester.pumpWidget(_wrap(
            b,
            PlaylistScreen(
              key: ValueKey(list.length),
              name: long,
              tracks: list,
              now: now,
              onBack: () {},
              onTrackTap: (_) {},
              onRemove: (_) {},
              onAdd: (_) async {},
              onAddSongs: () {},
              onReorder: (_, _) {},
              onRename: () {},
            ),
          ));
          await tester.tap(find.bySemanticsLabel('Edit'));
          await tester.pumpAndSettle();
          expect(find.bySemanticsLabel('Rename'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('Now Playing renders without overflow ($b)', (tester) async {
      phone(tester);
      await tester.pumpWidget(_wrap(
        b,
        NowPlayingScreen(
          title: 'Econ 101 - Lecture 03',
          trackNumber: 6,
          trackCount: 12,
          playing: true,
          position: const Duration(minutes: 12, seconds: 4),
          duration: const Duration(minutes: 48, seconds: 10),
          shuffle: false,
          repeat: SoftRepeat.all,
          onClose: () {},
          onPlayPause: () {},
          onPrevious: () {},
          onNext: () {},
          onSeek: (_) {},
          onShuffleChanged: (_) {},
          onRepeatChanged: (_) {},
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.text('NOW PLAYING'), findsOneWidget);
    });

    testWidgets('About renders without overflow ($b)', (tester) async {
      phone(tester);
      await tester.pumpWidget(_wrap(
        b,
        AboutScreen(
          themeMode: ThemeMode.system,
          onThemeMode: (_) {},
          version: '1.0.0 (1)',
          onBack: () {},
          onPrivacyPolicy: () {},
          onLicenses: () {},
        ),
      ));
      expect(tester.takeException(), isNull);
      expect(find.text('Open Source Licenses'), findsOneWidget);
    });
  }
}
