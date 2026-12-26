import 'package:flutter/material.dart';

import '../widgets/library_controls.dart';
import '../widgets/track_list.dart';
import 'library_screen.dart';
import 'list_frame.dart';
import 'playlists_view.dart';

/// Picks songs for a playlist (F13): the library without those already in it.
class AddSongsScreen extends StatefulWidget {
  const AddSongsScreen({
    super.key,
    required this.tracks,
    required this.onCancel,
    required this.onAdd,
  });

  final List<SoftTrack> tracks;
  final VoidCallback onCancel;
  final ValueChanged<List<SoftTrack>> onAdd;

  @override
  State<AddSongsScreen> createState() => _AddSongsScreenState();
}

class _AddSongsScreenState extends State<AddSongsScreen> with TrackSelection<AddSongsScreen> {
  @override
  List<SoftTrack> get selectable => widget.tracks;

  @override
  void initState() {
    super.initState();
    startSelecting();
  }

  @override
  Widget build(BuildContext context) {
    final picked = selectedTracks;
    return ListFrame(
      header: selectionHeader('Cancel', onClose: widget.onCancel),
      now: null,
      bar: AddSongsBar(
        label: picked.isEmpty ? 'Add songs' : 'Add ${songCount(picked.length)}',
        onAdd: picked.isEmpty ? null : () => widget.onAdd(picked),
      ),
      list: widget.tracks.isEmpty
          ? const EmptyListPanel(
              title: 'Nothing to add',
              message: 'Every song is already in this playlist.',
            )
          : TrackList.picking(
              tracks: widget.tracks,
              selected: selected!,
              onToggle: toggle,
              onToggleAll: toggleAll,
            ),
    );
  }
}
