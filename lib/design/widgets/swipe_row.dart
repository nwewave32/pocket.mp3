import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import 'track_row.dart';

/// A list row with swipe actions, iOS style: a short swipe reveals the
/// button and stays open, a full swipe acts at once. Left removes the row
/// (F5), right adds it to a playlist (F14).
class SwipeRow extends StatefulWidget {
  /// [onRemove] takes the row off the list right away.
  const SwipeRow({
    super.key,
    required this.removeLabel,
    required VoidCallback this.onRemove,
    this.onAdd,
    required this.onTap,
    required this.builder,
  }) : onConfirmRemove = null;

  /// [onConfirmRemove] asks first, with the row still in place. The row
  /// closes again if it's still in the list when that completes.
  const SwipeRow.confirm({
    super.key,
    required this.removeLabel,
    required Future<void> Function() this.onConfirmRemove,
    required this.onTap,
    required this.builder,
  })  : onRemove = null,
        onAdd = null;

  /// "Delete" or "Remove".
  final String removeLabel;
  final VoidCallback? onRemove;
  final Future<void> Function()? onConfirmRemove;

  /// Asks which playlist to add to; the row stays.
  final Future<void> Function()? onAdd;
  final VoidCallback onTap;

  /// Builds the row with the tap handler to use.
  final Widget Function(VoidCallback onTap) builder;

  @override
  State<SwipeRow> createState() => _SwipeRowState();
}

class _SwipeRowState extends State<SwipeRow> with SingleTickerProviderStateMixin {
  late final _slidable = SlidableController(this);

  @override
  void dispose() {
    _slidable.dispose();
    super.dispose();
  }

  /// Runs [action] with the row held open, then closes it.
  Future<void> _ask(Future<void> Function() action) async {
    try {
      await action();
    } catch (e, stack) {
      // Called from a gesture, so nothing above would see it.
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack, library: 'library'));
    }
    // A removed row closes too until the list rebuilds without it.
    if (mounted) _slidable.close();
  }

  void _remove() {
    final confirm = widget.onConfirmRemove;
    confirm == null ? widget.onRemove!() : _ask(confirm);
  }

  void _add() => _ask(widget.onAdd!);

  Widget _button(String label, VoidCallback onTap, {bool danger = false}) => Expanded(
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            onTap: onTap,
            child: SwipeActionBackground(label: label, danger: danger),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Slidable(
      // DismissiblePane needs a keyed Slidable.
      key: widget.key,
      controller: _slidable,
      startActionPane: widget.onAdd == null
          ? null
          : ActionPane(
              motion: const BehindMotion(),
              extentRatio: 0.25,
              dismissible: DismissiblePane(
                confirmDismiss: () async {
                  HapticFeedback.mediumImpact();
                  // Back to the revealed button while the sheet asks.
                  _slidable.openStartActionPane();
                  await _ask(widget.onAdd!);
                  return false;
                },
                onDismissed: () {},
              ),
              children: [_button('Add', _add)],
            ),
      endActionPane: ActionPane(
        motion: const BehindMotion(),
        extentRatio: 0.25,
        dismissible: DismissiblePane(
          confirmDismiss: () async {
            HapticFeedback.mediumImpact();
            final confirm = widget.onConfirmRemove;
            if (confirm == null) return true;
            _slidable.openEndActionPane();
            await _ask(confirm);
            // The list rebuilds from the model, so the pane never dismisses it.
            return false;
          },
          onDismissed: () => widget.onRemove?.call(),
        ),
        children: [_button(widget.removeLabel, _remove, danger: true)],
      ),
      // VoiceOver can't swipe a row, so both are also among its actions.
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: widget.removeLabel): _remove,
          if (widget.onAdd != null) const CustomSemanticsAction(label: 'Add to Playlist'): _add,
        },
        // While open, a tap on the row closes it instead of playing.
        child: widget.builder(() => _slidable.ratio != 0 ? _slidable.close() : widget.onTap()),
      ),
    );
  }
}
