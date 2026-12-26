import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../../library/playlist_store.dart';
import '../widgets/library_controls.dart';
import '../widgets/player_controls.dart';
import '../widgets/soft_header.dart';
import '../widgets/soft_key.dart';
import '../widgets/soft_segments.dart';
import '../widgets/track_list.dart';
import 'list_frame.dart';
import 'playlists_view.dart';

/// Minimal track model for the design layer.
@immutable
class SoftTrack {
  const SoftTrack({required this.id, required this.title, this.duration});

  final String id;

  /// File name without ".mp3" (PRD decision: file names, in Files app order).
  final String title;

  /// Null until the file has been read (shown as "--:--").
  final Duration? duration;
}

/// 03S · Library. Quiet flat list above the mini player, with the playlists
/// (F13) behind the switch under the header.
/// Reserve [bottomInset] for the v2 ad banner (50pt) above the mini player.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.tracks,
    required this.now,
    required this.onTrackTap,
    required this.onDelete,
    required this.onDeleteSelected,
    required this.onAdd,
    required this.onImport,
    required this.onAbout,
    this.playlists = const [],
    this.playlistCount = _noTracks,
    this.playingPlaylistId,
    required this.onNewPlaylist,
    required this.onOpenPlaylist,
    required this.onDeletePlaylist,
  });

  final List<SoftTrack> tracks;

  /// The mini player; null while nothing is loaded.
  final NowBar? now;
  final ValueChanged<int> onTrackTap;

  /// Takes the track off the list at once.
  final ValueChanged<SoftTrack> onDelete;

  /// Asks, then deletes. False if the user cancels.
  final Future<bool> Function(List<SoftTrack> tracks) onDeleteSelected;

  /// Asks for a playlist and adds to it. False if the user cancels.
  final Future<bool> Function(List<SoftTrack> tracks) onAdd;
  final VoidCallback onImport;
  final VoidCallback onAbout;

  final List<Playlist> playlists;

  /// How many of a playlist's tracks are in the library now.
  final int Function(Playlist playlist) playlistCount;
  final String? playingPlaylistId;
  final VoidCallback onNewPlaylist;
  final ValueChanged<Playlist> onOpenPlaylist;

  /// Asks, then deletes.
  final Future<void> Function(Playlist playlist) onDeletePlaylist;

  static int _noTracks(Playlist _) => 0;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> with TrackSelection<LibraryScreen> {
  bool _onPlaylists = false;

  @override
  List<SoftTrack> get selectable => widget.tracks;

  @override
  Widget build(BuildContext context) {
    return ListFrame(
      header: selecting ? selectionHeader('Cancel') : _header(),
      controls: selecting ? null : _controls(),
      now: widget.now,
      bar: selecting
          ? SelectionBar(
              removeLabel: 'Delete',
              removeIcon: CupertinoIcons.trash,
              onRemove: onSelected(widget.onDeleteSelected),
              addLabel: 'Add to playlist',
              addIcon: Icons.playlist_add_rounded,
              onAdd: onSelected(widget.onAdd),
            )
          : null,
      list: _onPlaylists
          ? PlaylistsView(
              playlists: widget.playlists,
              count: widget.playlistCount,
              playingId: widget.playingPlaylistId,
              onOpen: widget.onOpenPlaylist,
              onDelete: widget.onDeletePlaylist,
            )
          : TrackList(
              tracks: widget.tracks,
              now: widget.now,
              removeLabel: 'Delete',
              onTap: widget.onTrackTap,
              onRemove: widget.onDelete,
              onAdd: (t) => widget.onAdd([t]),
              selected: selected,
              onToggle: toggle,
              onToggleAll: toggleAll,
            ),
    );
  }

  Widget _controls() => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SoftSegments(
                segments: const [
                  SoftSegment(false, 'SONGS', semanticLabel: 'Songs'),
                  SoftSegment(true, 'PLAYLISTS', semanticLabel: 'Playlists'),
                ],
                value: _onPlaylists,
                onChanged: (v) => setState(() => _onPlaylists = v),
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (!_onPlaylists) SoftTextKey(label: 'Select', onPressed: startSelecting),
        ],
      );

  Widget _header() => SoftHeader(
        title: _onPlaylists
            ? 'PLAYLISTS · ${widget.playlists.length}'
            : 'LIBRARY · ${widget.tracks.length}',
        // About on the left, like Back and Close on the other
        // screens, so the centered title has room for the count.
        leading: SoftSocketKey(
          socketSize: 38,
          keySize: 28,
          semanticLabel: 'About',
          onPressed: widget.onAbout,
          child: const SoftInfoGlyph(),
        ),
        trailing: SoftSocketKey(
          socketSize: 60,
          keySize: 46,
          tone: SoftKeyTone.accent,
          semanticLabel: _onPlaylists ? 'New Playlist' : 'Import MP3s',
          onPressed: _onPlaylists ? widget.onNewPlaylist : widget.onImport,
          child: const Icon(Icons.add_rounded, size: 24),
        ),
      );
}

/// Ticking several tracks to act on together (F15).
mixin TrackSelection<T extends StatefulWidget> on State<T> {
  /// Null when not selecting.
  Set<String>? _selected;

  /// The tracks on screen.
  List<SoftTrack> get selectable;

  bool get selecting => _selected != null;
  Set<String>? get selected => _selected;

  /// Only tracks still on screen: one may have gone away in the Files app.
  List<SoftTrack> get selectedTracks => [
        for (final t in selectable)
          if (_selected?.contains(t.id) ?? false) t,
      ];

  void startSelecting() => setState(() => _selected = {});
  void stopSelecting() => setState(() => _selected = null);

  void toggle(SoftTrack t) => setState(() {
        final s = _selected!;
        if (!s.remove(t.id)) s.add(t.id);
      });

  void toggleAll() => setState(() {
        final all = selectedTracks.length == selectable.length;
        _selected = all ? {} : {for (final t in selectable) t.id};
      });

  Widget selectionHeader(String closeLabel, {VoidCallback? onClose}) => SoftHeader(
        title: '${selectedTracks.length} SELECTED',
        titleInset: SoftTextKey.defaultWidth + 8,
        leading: SoftTextKey(label: closeLabel, onPressed: onClose ?? stopSelecting),
      );

  /// Runs [action] on the ticked tracks; selecting ends once it went through.
  /// Null while nothing is ticked.
  VoidCallback? onSelected(Future<bool> Function(List<SoftTrack>) action) {
    final tracks = selectedTracks;
    if (tracks.isEmpty) return null;
    return () async {
      if (await action(tracks) && mounted) stopSelecting();
    };
  }
}
