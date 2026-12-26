import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pocket_mp3/app/playlist_controller.dart';
import 'package:pocket_mp3/design/screens/library_screen.dart';
import 'package:pocket_mp3/library/playlist_store.dart';

List<SoftTrack> _library(List<String> titles, {String folder = '/docs'}) =>
    [for (final t in titles) SoftTrack(id: '$folder/$t.mp3', title: t)];

/// F13: playlists.
void main() {
  final abc = _library(['A', 'B', 'C']);
  late PlaylistController c;

  /// A controller as after a launch.
  Future<PlaylistController> launch() async {
    await pumpEventQueue(); // Saves under way.
    final c = PlaylistController(PlaylistStore());
    addTearDown(c.dispose);
    await c.ready;
    return c;
  }

  setUp(() async => c = await launch());

  List<String> titles(PlaylistController c, String id, [List<SoftTrack>? library]) =>
      [for (final t in c.tracksOf(id, library ?? abc)) t.title];

  test('create, rename, add, remove and delete are kept across launches', () async {
    final gym = c.create('  Gym ');
    final study = c.create('Study');
    expect(gym, isNot(study));
    c.addTracks(gym, [abc[2], abc[0], abc[1]]);
    c.removeTracks(gym, [abc[0]]);
    c.rename(study, 'Lectures');

    var again = await launch();
    expect([for (final p in again.playlists) p.name], ['Gym', 'Lectures']);
    expect(titles(again, gym), ['C', 'B']);

    again.delete(gym);
    again = await launch();
    expect([for (final p in again.playlists) p.name], ['Lectures']);
    expect(again.tracksOf(gym, abc), isEmpty);
  });

  test('a blank name is refused', () {
    expect(() => c.create('  '), throwsArgumentError);
    final id = c.create('Gym');
    expect(() => c.rename(id, ''), throwsArgumentError);
    expect(c.byId(id)!.name, 'Gym');
  });

  test('a track already in is skipped, and can be in several playlists', () {
    final gym = c.create('Gym');
    final run = c.create('Run');
    expect(c.addTracks(gym, [abc[1]]), 1);
    expect(c.addTracks(gym, abc), 2);
    expect(c.addTracks(gym, abc), 0);
    expect(c.addTracks(run, abc), 3);
    expect(titles(c, gym), ['B', 'A', 'C']);
  });

  test("tracks are still there when iOS moves the app's folder", () async {
    final id = c.create('Gym');
    c.addTracks(id, abc);
    final again = await launch();
    expect(titles(again, id, _library(['A', 'B', 'C'], folder: '/new/container')), ['A', 'B', 'C']);
  });

  test('a file missing from the folder is left out until it is back, in its place', () {
    final id = c.create('Gym');
    c.addTracks(id, abc);
    final withoutB = _library(['A', 'C']);
    expect(titles(c, id, withoutB), ['A', 'C']);
    c.reorder(id, withoutB, 0, 1);
    expect(titles(c, id), ['C', 'B', 'A']);
  });

  test('reorder moves a track either way', () {
    final id = c.create('Gym');
    c.addTracks(id, abc);
    c.reorder(id, abc, 0, 2);
    expect(titles(c, id), ['B', 'C', 'A']);
    c.reorder(id, abc, 2, 0);
    expect(titles(c, id), ['A', 'B', 'C']);
  });

  test('a file deleted in the app leaves every playlist', () async {
    final gym = c.create('Gym');
    final run = c.create('Run');
    c.addTracks(gym, abc);
    c.addTracks(run, [abc[1]]);
    await c.forget(['/docs/B.mp3']);
    expect(titles(c, gym), ['A', 'C']);
    expect(titles(c, run), isEmpty);
  });

  for (final bad in ['not json', '{"a":1}', '[{"id":1}]', '["x"]']) {
    test('unreadable playlists are set aside: $bad', () async {
      final prefs = SharedPreferencesAsync();
      await prefs.setString('playlists', bad);
      final again = await launch();
      expect(again.playlists, isEmpty);
      again.create('Gym');
      await pumpEventQueue();
      expect(await prefs.getString('playlists.unreadable'), bad);
      expect((await launch()).playlists.single.name, 'Gym');
    });
  }

  group('storage errors', () {
    late List<Object> reported;
    setUp(() {
      reported = [];
      final previous = FlutterError.onError;
      FlutterError.onError = (d) => reported.add(d.exception);
      addTearDown(() => FlutterError.onError = previous);
    });

    test('a read that fails once is tried again', () async {
      await PlaylistStore().save(const [Playlist(id: '1', name: 'Gym')]);
      var failed = 0;
      final playlists = PlaylistController(_FlakyStore(failures: 1), onLoadFailed: () => failed++);
      await playlists.ready;
      expect(playlists.playlists.single.name, 'Gym');
      expect(failed, 0);
      expect(reported, isEmpty);
    });

    test('unreadable playlists are reported, kept, and so is a change that is not saved', () async {
      await PlaylistStore().save(const [Playlist(id: '1', name: 'Gym')]);
      final events = <String>[];
      final playlists = PlaylistController(
        _FlakyStore(failures: 99),
        onLoadFailed: () => events.add('load'),
        onSaveFailed: () => events.add('save'),
      );
      await playlists.ready;
      expect(events, ['load']);
      playlists.create('Run');
      await pumpEventQueue();
      expect(events, ['load', 'save']);
      expect((await PlaylistStore().load()).single.name, 'Gym');
    });

    test('a failed save is reported', () async {
      var failed = 0;
      final playlists =
          PlaylistController(_FlakyStore(failures: 0, saves: false), onSaveFailed: () => failed++);
      await playlists.ready;
      playlists.create('Run');
      await pumpEventQueue();
      expect((failed, reported.length), (1, 1));
    });
  });
}

/// Storage whose first [failures] reads fail, and every save unless [saves].
class _FlakyStore extends PlaylistStore {
  _FlakyStore({required this.failures, this.saves = true});

  int failures;
  final bool saves;

  @override
  Future<List<Playlist>> load() =>
      failures-- > 0 ? Future.error(StateError('storage')) : super.load();

  @override
  Future<void> save(List<Playlist> playlists) =>
      saves ? super.save(playlists) : Future.error(StateError('storage'));
}
