import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A named, ordered list of library files (F13).
@immutable
class Playlist {
  const Playlist({required this.id, required this.name, this.files = const []});

  final String id;
  final String name;

  /// File names with ".mp3", not paths: iOS may move the app's folder on an
  /// update, which changes every path in it.
  final List<String> files;

  Playlist copyWith({String? name, List<String>? files}) =>
      Playlist(id: id, name: name ?? this.name, files: files ?? this.files);
}

/// Playlists, kept across launches in the app's preferences.
class PlaylistStore {
  PlaylistStore([SharedPreferencesAsync? prefs]) : _prefs = prefs ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _prefs;

  static const _key = 'playlists';

  /// Where a value that can't be read is set aside, so the next save doesn't
  /// destroy it.
  static const _unreadableKey = 'playlists.unreadable';

  Future<List<Playlist>> load() async {
    final saved = await _prefs.getString(_key);
    if (saved == null) return const [];
    try {
      return [
        for (final p in jsonDecode(saved) as List)
          Playlist(
            id: (p as Map)['id'] as String,
            name: p['name'] as String,
            files: [for (final f in p['files'] as List) f as String],
          ),
      ];
    } catch (e) {
      // Not JSON, or not in the shape above.
      if (e is! FormatException && e is! TypeError) rethrow;
      await _prefs.setString(_unreadableKey, saved);
      return const [];
    }
  }

  Future<void> save(List<Playlist> playlists) => _prefs.setString(
        _key,
        jsonEncode([
          for (final p in playlists) {'id': p.id, 'name': p.name, 'files': p.files},
        ]),
      );
}
