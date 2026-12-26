import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens.dart';
import '../typography.dart';
import 'player_controls.dart';
import 'soft_key.dart';
import 'soft_surface.dart';

/// One position of a [SoftSegments] switch: a word or an icon.
@immutable
class SoftSegment<T> {
  const SoftSegment(this.value, String this.label, {required this.semanticLabel}) : icon = null;
  const SoftSegment.icon(this.value, IconData this.icon, {required this.semanticLabel})
      : label = null;

  final T value;
  final String? label;
  final IconData? icon;
  final String semanticLabel;
}

/// A switch with a word or icon at each position, e.g. SONGS / PLAYLISTS. The knob is
/// as wide as the word it's on.
class SoftSegments<T> extends StatelessWidget {
  const SoftSegments({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.padding = 16,
  });

  final List<SoftSegment<T>> segments;
  final T value;
  final ValueChanged<T> onChanged;

  static const double _iconSize = 18;

  /// On both sides of a word or icon.
  final double padding;

  TextStyle _style(SoftColors c, bool on) => SoftText.microLabel(c).copyWith(
        color: on ? c.text : c.textSecondary,
        fontWeight: on ? FontWeight.w600 : FontWeight.w400,
      );

  @override
  Widget build(BuildContext context) {
    final c = SoftColors.of(context);
    // Larger wouldn't leave room for what's beside it on a small phone.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    double width(SoftSegment<T> segment) {
      if (segment.icon != null) return _iconSize + padding * 2;
      final text = TextPainter(
        text: TextSpan(text: segment.label, style: _style(c, true)),
        textScaler: scaler,
        textDirection: TextDirection.ltr,
      )..layout();
      final width = text.width.ceilToDouble() + padding * 2;
      text.dispose();
      return width;
    }

    final widths = [for (final s in segments) width(s)];
    final selected = segments.indexWhere((s) => s.value == value);
    double sum(Iterable<double> widths) => widths.fold(0, (a, b) => a + b);
    return SoftWell(
      width: sum(widths) + SoftTextKey.inset * 2,
      height: SoftTextKey.defaultHeight,
      alignment: null,
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: SoftMotion.knob,
            curve: SoftMotion.curve,
            top: SoftTextKey.inset,
            left: SoftTextKey.inset + sum(widths.take(selected)),
            width: widths[selected],
            child: const SoftKnob(width: double.infinity),
          ),
          Positioned.fill(
            left: SoftTextKey.inset,
            right: SoftTextKey.inset,
            child: Row(
              children: [
                for (final (i, s) in segments.indexed)
                  SizedBox(width: widths[i], child: _segment(c, scaler, s)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _segment(SoftColors c, TextScaler scaler, SoftSegment<T> segment) {
    final on = segment.value == value;
    void select() {
      if (on) return;
      HapticFeedback.selectionClick();
      onChanged(segment.value);
    }

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: on,
      selected: on, // iOS doesn't read `checked` in a group
      label: segment.semanticLabel,
      excludeSemantics: true,
      onTap: select,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: select,
        child: Center(
          child: segment.icon != null
              ? Icon(segment.icon, size: _iconSize, color: on ? c.text : c.textSecondary)
              : Padding(
                  padding: const EdgeInsets.only(left: SoftText.microLabelSpacing),
                  child: Text(
                    segment.label!,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    textScaler: scaler,
                    style: _style(c, on),
                  ),
                ),
        ),
      ),
    );
  }
}
