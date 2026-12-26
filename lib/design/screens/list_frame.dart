import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens.dart';
import '../widgets/player_controls.dart';
import 'soft_scaffold.dart';

/// Header, a list that fills the screen and a bar under it: the mini player,
/// or [bar] while tracks are being selected.
class ListFrame extends StatelessWidget {
  const ListFrame({
    super.key,
    required this.header,
    this.controls,
    required this.now,
    this.bar,
    required this.list,
  });

  final Widget header;

  /// A row under the header.
  final Widget? controls;
  final NowBar? now;
  final Widget? bar;
  final Widget list;

  static const double _side = 16;
  static const double _gap = 12;
  static const double _barHeight = 76;

  /// How far a message reaches past the list panel on every side.
  static const double _messageOverhang = 6;

  /// Under the last panel: clear of the home indicator, or a plain margin on
  /// phones without one.
  static double _bottom(BuildContext context) =>
      math.max(_gap, MediaQuery.viewPaddingOf(context).bottom - 4);

  /// Lays a floating message over the end of the list panel, a little wider
  /// than it, clear of the bar. Flutter already keeps it out of the bottom
  /// safe area.
  static EdgeInsets messageMargin(BuildContext context) => EdgeInsets.fromLTRB(
        _side - _messageOverhang,
        0,
        _side - _messageOverhang,
        _bottom(context) +
            _barHeight +
            _gap -
            _messageOverhang -
            MediaQuery.viewPaddingOf(context).bottom,
      );

  /// Follows the panel's corners.
  static const ShapeBorder messageShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(SoftRadius.list + _messageOverhang)),
  );

  @override
  Widget build(BuildContext context) {
    final now = this.now;
    final bar = this.bar ?? (now == null ? null : SoftMiniPlayer.of(now));
    return SoftScaffold(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(_side, 0, _side, _bottom(context)),
        child: Column(
          children: [
            header,
            if (controls != null) Padding(padding: const EdgeInsets.only(top: 4), child: controls),
            const SizedBox(height: _gap),
            Expanded(child: list),
            if (bar != null) Padding(padding: const EdgeInsets.only(top: _gap), child: bar),
          ],
        ),
      ),
    );
  }
}
