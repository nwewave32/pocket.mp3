import 'package:flutter/material.dart';

import '../tokens.dart';
import '../typography.dart';
import '../widgets/library_controls.dart';
import '../widgets/player_controls.dart';
import '../widgets/soft_header.dart';
import '../widgets/soft_key.dart';
import '../widgets/track_list.dart';
import 'library_screen.dart';
import 'list_frame.dart';
import 'playlists_view.dart';

/// One playlist (F13): plays in its own order. Edit ticks tracks, drags them
/// into order and renames the playlist.
class PlaylistScreen extends StatefulWidget {
  const PlaylistScreen({
    super.key,
    required this.name,
    required this.tracks,
    required this.now,
    required this.onBack,
    required this.onTrackTap,
    required this.onRemove,
    required this.onAdd,
    required this.onAddSongs,
    required this.onReorder,
    required this.onRename,
  });

  final String name;
  final List<SoftTrack> tracks;
  final NowBar? now;
  final VoidCallback onBack;
  final ValueChanged<int> onTrackTap;

  /// Takes tracks out of the playlist; their files stay.
  final ValueChanged<List<SoftTrack>> onRemove;

  /// Asks for another playlist and adds a track to it.
  final Future<void> Function(SoftTrack track) onAdd;

  /// Picks songs from the library for this playlist.
  final VoidCallback onAddSongs;
  final void Function(int from, int to) onReorder;
  final VoidCallback onRename;

  @override
  State<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends State<PlaylistScreen> with TrackSelection<PlaylistScreen> {
  @override
  List<SoftTrack> get selectable => widget.tracks;

  @override
  Widget build(BuildContext context) {
    return ListFrame(
      header: selecting ? selectionHeader('Done') : _header(),
      controls: selecting ? _nameRow(SoftColors.of(context)) : null,
      now: widget.now,
      bar: selecting
          ? SelectionBar(
              removeLabel: 'Remove',
              removeIcon: Icons.playlist_remove_rounded, // Not a bin: the files stay.
              onRemove: onSelected((tracks) async {
                widget.onRemove(tracks);
                return true;
              }),
              addLabel: 'Add songs',
              addIcon: Icons.add_rounded,
              onAdd: widget.onAddSongs,
            )
          : null,
      list: widget.tracks.isEmpty
          ? const EmptyListPanel(
              title: 'No songs yet',
              message: 'Tap the pencil, then Add songs.',
            )
          : TrackList(
              tracks: widget.tracks,
              now: widget.now,
              removeLabel: 'Remove',
              onTap: widget.onTrackTap,
              onRemove: (t) => widget.onRemove([t]),
              onAdd: widget.onAdd,
              selected: selected,
              onToggle: toggle,
              onToggleAll: toggleAll,
              onReorder: widget.onReorder,
            ),
    );
  }

  Widget _header() => SoftHeader(
        title: widget.name,
        cutLongTitle: true,
        leading: SoftSocketKey(
          socketSize: 52,
          keySize: 40,
          semanticLabel: 'Back to Playlists',
          onPressed: widget.onBack,
          child: const Icon(Icons.chevron_left_rounded),
        ),
        trailing: SoftSocketKey(
          socketSize: 52,
          keySize: 40,
          semanticLabel: 'Edit',
          onPressed: startSelecting,
          child: const Icon(Icons.edit_rounded),
        ),
      );

  Widget _nameRow(SoftColors c) => Row(
        children: [
          const SizedBox(width: 14), // In line with the ticks in the panel.
          Expanded(
            child: Text(
              widget.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SoftText.trackTitleStrong(c),
            ),
          ),
          const SizedBox(width: 12),
          SoftSocketKey(
            socketSize: 48,
            keySize: 36,
            semanticLabel: 'Rename',
            onPressed: widget.onRename,
            child: const Icon(Icons.drive_file_rename_outline_rounded),
          ),
        ],
      );
}
