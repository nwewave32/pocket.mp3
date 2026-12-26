import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import '../../library/playlist_store.dart';
import '../tokens.dart';
import '../typography.dart';
import '../widgets/swipe_row.dart';
import '../widgets/track_row.dart';

/// "1 song", "12 songs".
String songCount(int n) => n == 1 ? '1 song' : '$n songs';

/// The PLAYLISTS side of the Library (F13).
class PlaylistsView extends StatelessWidget {
  const PlaylistsView({
    super.key,
    required this.playlists,
    required this.count,
    required this.playingId,
    required this.onOpen,
    required this.onDelete,
  });

  final List<Playlist> playlists;
  final int Function(Playlist playlist) count;
  final String? playingId;
  final ValueChanged<Playlist> onOpen;
  final Future<void> Function(Playlist playlist) onDelete;

  @override
  Widget build(BuildContext context) {
    if (playlists.isEmpty) {
      return EmptyListPanel(
        title: 'No playlists yet',
        message: 'Tap + to make one.',
      );
    }
    return TrackListPanel(
      child: SlidableAutoCloseBehavior(
        child: ListView.builder(
          padding: EdgeInsets.zero,
          itemCount: playlists.length,
          itemBuilder: (context, i) {
            final p = playlists[i];
            return SwipeRow.confirm(
              key: ValueKey(p.id),
              removeLabel: 'Delete',
              onConfirmRemove: () => onDelete(p),
              onTap: () => onOpen(p),
              builder: (onTap) => TrackRow(
                title: p.name,
                duration: songCount(count(p)),
                playing: p.id == playingId,
                onTap: onTap,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A list panel with nothing in it yet.
class EmptyListPanel extends StatelessWidget {
  const EmptyListPanel({
    super.key,
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final c = SoftColors.of(context);
    return TrackListPanel(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, textAlign: TextAlign.center, style: SoftText.bodyStrong(c)),
              const SizedBox(height: 6),
              Text(message, textAlign: TextAlign.center, style: SoftText.callout(c)),
            ],
          ),
        ),
      ),
    );
  }
}
