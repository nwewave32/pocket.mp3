import 'package:flutter/cupertino.dart';

import '../../app/playlist_controller.dart';
import '../../library/playlist_store.dart';
import 'playlists_view.dart';

/// What the user chose in [pickPlaylist]: a playlist, or null for a new one.
typedef PlaylistChoice = ({Playlist? playlist});

/// Asks which playlist to add to (F14). Null if the user cancels.
Future<PlaylistChoice?> pickPlaylist(
  BuildContext context, {
  required String message,
  required List<Playlist> playlists,
  required int Function(Playlist playlist) count,
}) =>
    showCupertinoModalPopup<PlaylistChoice>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        message: Text(message, maxLines: 2, overflow: TextOverflow.ellipsis),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(context).pop((playlist: null)),
            child: const Text('New Playlist…'),
          ),
          for (final p in playlists)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(context).pop((playlist: p)),
              child: Text(
                '${p.name} · ${songCount(count(p))}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );

/// Asks for a playlist's name, starting from [initial]. Null if the user
/// cancels; never blank.
Future<String?> askPlaylistName(BuildContext context, {required String title, String initial = ''}) =>
    showCupertinoDialog<String>(
      context: context,
      builder: (context) => _NameDialog(title: title, initial: initial),
    );

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _text = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final name = PlaylistController.cleanName(_text.text);
    if (name != null) Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: Text(widget.title),
      content: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: CupertinoTextField(
          controller: _text,
          autofocus: true,
          placeholder: 'Name',
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ValueListenableBuilder(
          valueListenable: _text,
          builder: (context, value, _) => CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: PlaylistController.cleanName(value.text) == null ? null : _save,
            child: const Text('Save'),
          ),
        ),
      ],
    );
  }
}
