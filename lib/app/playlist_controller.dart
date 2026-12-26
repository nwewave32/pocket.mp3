import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../design/screens/library_screen.dart';
import '../library/playlist_store.dart';

/// F13: the user's playlists. They only refer to library files, so a track
/// can be in several and always stays in the library.
class PlaylistController extends ChangeNotifier {
  PlaylistController(this._store, {this.onLoadFailed, this.onSaveFailed}) {
    ready = _load();
  }

  final PlaylistStore _store;

  /// The saved playlists couldn't be read. They are still there, but nothing
  /// changed until the next launch is kept.
  final void Function()? onLoadFailed;

  /// The last change won't be there after a relaunch.
  final void Function()? onSaveFailed;
  List<Playlist> _playlists = const [];

  /// Done once the saved playlists are in. Wait for it before changing any.
  late final Future<void> ready;

  /// False if the saved playlists couldn't be read: saving would replace them.
  bool _canSave = false;
  Future<void> _saves = Future.value();
  bool _disposed = false;

  /// Oldest first.
  List<Playlist> get playlists => _playlists;

  Playlist? byId(String? id) => _playlists.where((p) => p.id == id).firstOrNull;

  /// How long to wait after each failed read; null after the last one.
  static const _retries = [Duration(milliseconds: 200), Duration(seconds: 1), null];

  Future<void> _load() async {
    for (final wait in _retries) {
      try {
        _playlists = await _store.load();
        _canSave = true;
        break;
      } catch (e, stack) {
        if (wait == null) {
          _log(e, stack);
        } else {
          await Future<void>.delayed(wait);
        }
      }
    }
    if (_disposed) return;
    notifyListeners();
    if (!_canSave) onLoadFailed?.call();
  }

  /// The names a playlist can have: anything but blank.
  static String? cleanName(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Returns the new playlist's id. [name] must not be blank.
  String create(String name) {
    // Never the id of a deleted playlist, which may still be playing.
    var id = DateTime.now().microsecondsSinceEpoch;
    while (byId('$id') != null) {
      id++;
    }
    _apply([..._playlists, Playlist(id: '$id', name: _requireName(name))]);
    return '$id';
  }

  void rename(String id, String name) {
    final clean = _requireName(name);
    _change(id, (p) => p.copyWith(name: clean));
  }

  static String _requireName(String name) =>
      cleanName(name) ?? (throw ArgumentError.value(name, 'name', 'is blank'));

  void delete(String id) => _apply([
        for (final p in _playlists)
          if (p.id != id) p,
      ]);

  /// Adds [tracks] at the end, skipping those already in. Returns how many
  /// were added.
  int addTracks(String id, Iterable<SoftTrack> tracks) {
    final playlist = byId(id);
    if (playlist == null) return 0;
    final files = {...playlist.files, for (final t in tracks) _fileOf(t)}.toList();
    final added = files.length - playlist.files.length;
    if (added > 0) _change(id, (p) => p.copyWith(files: files));
    return added;
  }

  /// Takes [tracks] out of the playlist; their files stay in the library.
  void removeTracks(String id, Iterable<SoftTrack> tracks) {
    final gone = {for (final t in tracks) _fileOf(t)};
    _change(id, (p) => p.copyWith(files: _without(p.files, gone)));
  }

  /// Moves the track at [from] to [to], both positions in [tracksOf].
  void reorder(String id, List<SoftTrack> libraryTracks, int from, int to) {
    final playlist = byId(id);
    if (playlist == null || from == to) return;
    final shown = [for (final t in tracksOf(id, libraryTracks)) _fileOf(t)];
    shown.insert(to, shown.removeAt(from));
    // Files that are missing right now keep their place.
    final isShown = shown.toSet();
    final next = shown.iterator;
    _change(
      id,
      (p) => p.copyWith(files: [
        for (final f in p.files) isShown.contains(f) ? (next..moveNext()).current : f,
      ]),
    );
  }

  /// Files deleted in the app leave every playlist, so a new file that gets
  /// the same name later doesn't show up in them.
  Future<void> forget(Iterable<String> paths) async {
    await ready;
    final gone = {for (final path in paths) p.basename(path)};
    if (!_playlists.any((p) => p.files.any(gone.contains))) return;
    _apply([for (final p in _playlists) p.copyWith(files: _without(p.files, gone))]);
  }

  List<SoftTrack> _indexed = const [];
  Map<String, SoftTrack> _index = const {};

  /// The playlist's tracks in its order. A file that isn't in the library now
  /// (moved away in the Files app) is left out until it's back.
  List<SoftTrack> tracksOf(String id, List<SoftTrack> libraryTracks) {
    // Screens ask on every playback tick; the library list changes rarely.
    if (!identical(libraryTracks, _indexed)) {
      _indexed = libraryTracks;
      _index = {for (final t in libraryTracks) _fileOf(t): t};
    }
    return [for (final f in byId(id)?.files ?? const <String>[]) ?_index[f]];
  }

  static String _fileOf(SoftTrack t) => p.basename(t.id);

  static List<String> _without(List<String> files, Set<String> gone) => [
        for (final f in files)
          if (!gone.contains(f)) f,
      ];

  void _change(String id, Playlist Function(Playlist) change) =>
      _apply([for (final p in _playlists) p.id == id ? change(p) : p]);

  void _apply(List<Playlist> next) {
    if (_disposed) return;
    _playlists = next;
    notifyListeners();
    if (!_canSave) {
      onSaveFailed?.call();
      return;
    }
    // One at a time, so the last change is what stays saved.
    _saves = _saves.then((_) => _store.save(next)).catchError((Object e, StackTrace stack) {
      _log(e, stack);
      if (!_disposed) onSaveFailed?.call();
    });
  }

  static void _log(Object e, StackTrace stack) => FlutterError.reportError(
      FlutterErrorDetails(exception: e, stack: stack, library: 'playlists'));

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
