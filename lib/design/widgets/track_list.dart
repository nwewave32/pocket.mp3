import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import '../screens/library_screen.dart';
import '../tokens.dart';
import 'player_controls.dart';
import 'swipe_row.dart';
import 'track_row.dart';

/// The tracks of the library or of a playlist. With [selected] set, rows are
/// ticked instead of played and can't be swiped (F15).
class TrackList extends StatelessWidget {
  const TrackList({
    super.key,
    required this.tracks,
    required this.now,
    required this.removeLabel,
    required this.onTap,
    required this.onRemove,
    required this.onAdd,
    required this.selected,
    required this.onToggle,
    required this.onToggleAll,
    this.onReorder,
  });

  /// Only for ticking tracks.
  TrackList.picking({
    super.key,
    required this.tracks,
    required Set<String> this.selected,
    required this.onToggle,
    required this.onToggleAll,
  })  : now = null,
        removeLabel = '',
        onTap = ((_) {}),
        onRemove = ((_) {}),
        onAdd = ((_) async {}),
        onReorder = null;

  final List<SoftTrack> tracks;
  final NowBar? now;
  final String removeLabel;
  final ValueChanged<int> onTap;
  final ValueChanged<SoftTrack> onRemove;
  final Future<void> Function(SoftTrack track) onAdd;

  /// Ids of the ticked tracks; null when not selecting.
  final Set<String>? selected;
  final ValueChanged<SoftTrack> onToggle;
  final VoidCallback onToggleAll;

  /// Shows drag handles while selecting. The track at `from` ends up at `to`.
  final void Function(int from, int to)? onReorder;

  @override
  Widget build(BuildContext context) {
    final selected = this.selected;
    final list = LayoutBuilder(builder: (context, constraints) {
      // In a full panel the last row ends at its edge and needs no line.
      final full = tracks.length * TrackRow.heightOf(context) >= constraints.maxHeight;
      Widget row(BuildContext context, int i) =>
          _row(context, i, divider: !full || i < tracks.length - 1);
      // No padding: a ticked or playing row at either end reaches the edge.
      if (selected != null && onReorder != null) {
        return ReorderableListView.builder(
          padding: EdgeInsets.zero,
          buildDefaultDragHandles: false,
          itemCount: tracks.length,
          onReorderItem: onReorder,
          itemBuilder: row,
        );
      }
      // Opening a row, or tapping another, closes the open one.
      return SlidableAutoCloseBehavior(
        child: ListView.builder(
          padding: EdgeInsets.zero,
          itemCount: tracks.length,
          itemBuilder: row,
        ),
      );
    });
    return TrackListPanel(
      child: selected == null
          ? list
          : Column(
              children: [
                SelectAllRow(
                  checked: tracks.isNotEmpty && tracks.every((t) => selected.contains(t.id)),
                  onTap: tracks.isEmpty ? null : onToggleAll,
                ),
                Expanded(child: list),
              ],
            ),
    );
  }

  Widget _row(BuildContext context, int i, {required bool divider}) {
    final t = tracks[i];
    final playing = t.id == now?.trackId;
    final length = playing ? now!.duration ?? t.duration : t.duration;
    final duration = length == null ? '--:--' : formatDuration(length);
    final selected = this.selected;
    if (selected != null) {
      return TrackRow(
        key: ValueKey(t.id),
        title: t.title,
        duration: duration,
        playing: playing,
        showDivider: divider,
        checked: selected.contains(t.id),
        trailing: onReorder == null
            ? null
            : ReorderableDragStartListener(
                index: i,
                child: SizedBox(
                  width: SoftSpace.minTap,
                  height: TrackRow.heightOf(context),
                  child: Icon(Icons.drag_handle_rounded,
                      size: 22, color: SoftColors.of(context).textSecondary),
                ),
              ),
        onTap: () => onToggle(t),
      );
    }
    return SwipeRow(
      key: ValueKey(t.id),
      removeLabel: removeLabel,
      onRemove: () => onRemove(t),
      onAdd: () => onAdd(t),
      onTap: () => onTap(i),
      builder: (onTap) => TrackRow(
        title: t.title,
        duration: duration,
        playing: playing,
        showDivider: divider,
        onTap: onTap,
      ),
    );
  }
}
