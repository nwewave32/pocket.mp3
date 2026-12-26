import 'package:flutter/material.dart';

import '../tokens.dart';
import 'soft_key.dart';
import 'soft_surface.dart';

/// What to do with the ticked tracks (F15), in the mini player's place.
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.removeLabel,
    required this.removeIcon,
    required this.onRemove,
    required this.addLabel,
    required this.addIcon,
    required this.onAdd,
  });

  /// "Delete" or "Remove".
  final String removeLabel;
  final IconData removeIcon;

  /// Null while nothing is ticked.
  final VoidCallback? onRemove;

  /// "Add to playlist", or "Add songs" in a playlist.
  final String addLabel;
  final IconData addIcon;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => _KeyBar(
        children: [
          Expanded(
            flex: 3,
            child: SoftTextKey(
              label: removeLabel,
              icon: removeIcon,
              width: null,
              height: _KeyBar.keyHeight,
              color: SoftColors.of(context).dangerText,
              onPressed: onRemove,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(flex: 5, child: _addKey(addLabel, addIcon, onAdd)),
        ],
      );
}

/// Adds the songs picked for a playlist (F13).
class AddSongsBar extends StatelessWidget {
  const AddSongsBar({super.key, required this.label, required this.onAdd});

  final String label;

  /// Null while nothing is ticked.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) =>
      _KeyBar(children: [Expanded(child: _addKey(label, Icons.add_rounded, onAdd))]);
}

Widget _addKey(String label, IconData icon, VoidCallback? onPressed) => SoftTextKey(
      label: label,
      icon: icon,
      tone: SoftKeyTone.accent,
      width: null,
      height: _KeyBar.keyHeight,
      onPressed: onPressed,
    );

/// A bar of keys as tall as the mini player.
class _KeyBar extends StatelessWidget {
  const _KeyBar({required this.children});

  static const double keyHeight = 60;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SoftPanel(
        height: 76,
        radius: SoftRadius.pill,
        floating: true,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: children),
      );
}
