import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens.dart';
import '../typography.dart';
import 'soft_key.dart';
import 'soft_surface.dart';

/// One library row: file name (".mp3" hidden) in Space Grotesk + mono duration.
/// The playing row sinks into the panel and gets an orange LED.
class TrackRow extends StatelessWidget {
  const TrackRow({
    super.key,
    required this.title,
    required this.duration,
    this.playing = false,
    this.showDivider = true,
    this.checked,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String duration;
  final bool playing;
  final bool showDivider;

  /// Ticked or not while selecting (F15); null shows no tick.
  final bool? checked;

  /// Shown after the duration, e.g. a drag handle.
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Taller than [SoftSpace.rowHeight] when a large text size needs it.
  static double heightOf(BuildContext context) {
    const size = 17.0, line = 22.0; // SoftText.trackTitle
    return math.max(
        SoftSpace.rowHeight, MediaQuery.textScalerOf(context).scale(size) * line / size + 16);
  }

  @override
  Widget build(BuildContext context) {
    final c = SoftColors.of(context);
    final row = Container(
      height: heightOf(context),
      padding: EdgeInsets.only(left: checked == null ? 16 : 14, right: trailing == null ? 16 : 4),
      decoration: BoxDecoration(
        color: (checked ?? false) && !playing ? c.rowSelected : null,
        border: showDivider ? Border(bottom: BorderSide(color: c.separator)) : null,
      ),
      child: Row(
        children: [
          if (checked != null) ...[
            _Tick(checked: checked!),
            const SizedBox(width: 12),
          ],
          if (playing) ...[
            const SoftLed(on: true, size: 10),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: playing
                  ? SoftText.trackTitleStrong(c).copyWith(color: c.accentText)
                  : SoftText.trackTitle(c),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            duration,
            style: SoftText.duration(c).copyWith(color: playing ? c.accentText : null),
          ),
          ?trailing,
        ],
      ),
    );

    return Semantics(
      button: true,
      enabled: true, // or VoiceOver calls a ticked row dimmed
      // While selecting, it would sound like a tick; the label says it's playing.
      selected: playing && checked == null,
      checked: checked,
      label: '$title, $duration${playing ? ', now playing' : ''}',
      excludeSemantics: true,
      // The gesture's own tap action is excluded with the children.
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: playing
            ? SoftSurface(
                borderRadius: BorderRadius.zero,
                color: c.rowPlaying,
                insetShadows: SoftShadows.playingRow(c),
                child: row,
              )
            : row,
      ),
    );
  }
}

/// Ticks every track (F15). Sits above the rows, set apart from them by its
/// ground and the lettering of the header.
class SelectAllRow extends StatelessWidget {
  const SelectAllRow({super.key, required this.checked, required this.onTap});

  final bool checked;

  /// Null when there is nothing to tick.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = SoftColors.of(context);
    return Semantics(
      button: true,
      enabled: onTap != null,
      checked: checked,
      label: 'All',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: TrackRow.heightOf(context),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: c.ground,
            border: Border(bottom: BorderSide(color: c.separator)),
          ),
          child: Row(
            children: [
              _Tick(checked: checked),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'ALL',
                  maxLines: 1,
                  style: SoftText.headerLabel(c).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A round socket; ticked, an orange key with a check mark sits in it.
class _Tick extends StatelessWidget {
  const _Tick({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    final ink = SoftColors.of(context).onAccent;
    return SoftWell(
      width: 26,
      height: 26,
      child: checked
          ? SoftKeyFace(
              width: 22,
              height: 22,
              tone: SoftKeyTone.accent,
              iconSize: 14,
              child: Icon(Icons.check_rounded, shadows: [
                // Thickens the mark; the icon font has one weight.
                Shadow(color: ink, offset: const Offset(0.5, 0)),
                Shadow(color: ink, offset: const Offset(-0.5, 0)),
              ]),
            )
          : null,
    );
  }
}

/// Background with a label revealed when a row is swiped: red for Delete and
/// Remove (F5), quiet for Add (F14).
class SwipeActionBackground extends StatelessWidget {
  const SwipeActionBackground({super.key, required this.label, required this.danger});

  final String label;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = SoftColors.of(context);
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: danger ? [c.dangerTop, c.dangerBottom] : [c.facePressedTop, c.facePressedBottom],
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      // One line always: shrinks instead of wrapping in the narrow open pane
      // or with a large text size.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
              color: danger ? Colors.white : c.text, fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// Flat list panel the rows sit on. They scroll inside it.
class TrackListPanel extends StatelessWidget {
  const TrackListPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = SoftColors.of(context);
    return SoftSurface(
      borderRadius: BorderRadius.circular(SoftRadius.list),
      color: c.surface,
      shadows: SoftShadows.list(c),
      insetShadows: SoftShadows.faceHighlight(c),
      clip: true,
      child: child,
    );
  }
}
