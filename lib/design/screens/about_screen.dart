import 'package:flutter/material.dart';

import '../tokens.dart';
import '../typography.dart';
import '../widgets/soft_header.dart';
import '../widgets/soft_key.dart';
import '../widgets/soft_segments.dart';
import '../widgets/soft_surface.dart';
import 'soft_scaffold.dart';

/// 08S · About: privacy promise, theme, privacy policy, licenses, version.
class AboutScreen extends StatelessWidget {
  const AboutScreen({
    super.key,
    required this.version,
    required this.themeMode,
    required this.onThemeMode,
    required this.onBack,
    required this.onPrivacyPolicy,
    required this.onLicenses,
    this.copyright = '© 2026 ireuisu',
  });

  /// e.g. "1.0.0 (1)" — read from package_info_plus in the real app.
  final String version;

  /// Automatic follows the device.
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeMode;
  final VoidCallback onBack;
  final VoidCallback onPrivacyPolicy;
  final VoidCallback onLicenses;
  final String copyright;

  /// The LCD has a fixed size, so a line that doesn't fit shrinks.
  static Widget _shrink(Text line) =>
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: line);

  @override
  Widget build(BuildContext context) {
    final c = SoftColors.of(context);
    // Set like the title, only darker.
    final promise = SoftText.headerLabel(c).copyWith(color: c.text, height: 1.4);
    return SoftScaffold(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SoftHeader(
              title: 'ABOUT',
              leading: SoftSocketKey(
                socketSize: 52,
                keySize: 40,
                semanticLabel: 'Back to Library',
                onPressed: onBack,
                child: const Icon(Icons.chevron_left_rounded),
              ),
            ),
          ),
          // Scrolls when it doesn't fit; otherwise the last lines sit at the
          // bottom of the screen.
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 28),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SoftPanel(
                            radius: 32,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                LcdPanel(
                                  height: 112,
                                  radius: 18,
                                  child: MediaQuery.withClampedTextScaling(
                                    maxScaleFactor: 1.3,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Flexible(
                                              child: _shrink(
                                                Text('SYS INFO', style: SoftText.lcdMicro(c)),
                                              ),
                                            ),
                                            Flexible(
                                              child: _shrink(
                                                Text('v$version', style: SoftText.lcdMicro(c)),
                                              ),
                                            ),
                                          ],
                                        ),
                                        _shrink(Text('POCKET.MP3', style: SoftText.lcdHeadline(c))),
                                        _shrink(
                                          Text(
                                            'OFFLINE · NO DATA COLLECTED',
                                            style: SoftText.lcdMicro(c),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // As tall as the first line, to sit in its middle.
                                    SizedBox(
                                      height:
                                          MediaQuery.textScalerOf(
                                            context,
                                          ).scale(promise.fontSize!) *
                                          promise.height!,
                                      child: const Center(child: SoftLed(on: true, size: 10)),
                                    ),
                                    // Leaves the line just enough room on an iPhone SE.
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'YOUR FILES STAY ON THIS PHONE',
                                            semanticsLabel: 'Your files stay on this phone.',
                                            style: promise,
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            "This app plays the MP3s you add. It doesn't upload them or collect any data.",
                                            style: SoftText.footnote(c),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          SoftSurface(
                            borderRadius: BorderRadius.circular(22),
                            color: c.surface,
                            shadows: SoftShadows.list(c),
                            insetShadows: SoftShadows.faceHighlight(c),
                            clip: true,
                            child: Column(
                              children: [
                                _AboutRow(
                                  label: 'Theme',
                                  trailing: SoftSegments(
                                    segments: const [
                                      SoftSegment(
                                        ThemeMode.system,
                                        'AUTO',
                                        semanticLabel: 'Theme automatic',
                                      ),
                                      SoftSegment.icon(
                                        ThemeMode.light,
                                        Icons.light_mode_rounded,
                                        semanticLabel: 'Theme light',
                                      ),
                                      SoftSegment.icon(
                                        ThemeMode.dark,
                                        Icons.dark_mode_rounded,
                                        semanticLabel: 'Theme dark',
                                      ),
                                    ],
                                    value: themeMode,
                                    onChanged: onThemeMode,
                                    padding: 12,
                                  ),
                                ),
                                _AboutRow(
                                  label: 'Privacy Policy',
                                  icon: Icons.open_in_new_rounded,
                                  iconLabel: 'Opens in browser',
                                  onTap: onPrivacyPolicy,
                                ),
                                _AboutRow(
                                  label: 'Open Source Licenses',
                                  icon: Icons.chevron_right_rounded,
                                  onTap: onLicenses,
                                ),
                                _AboutRow(label: 'Version', value: version, divider: false),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(
                          '$copyright\nMade for the MP3s in your pocket.',
                          textAlign: TextAlign.center,
                          style: SoftText.footnote(c),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({
    required this.label,
    this.icon,
    this.iconLabel,
    this.value,
    this.trailing,
    this.onTap,
    this.divider = true,
  });

  final String label;
  final IconData? icon;
  final String? iconLabel;
  final String? value;

  /// A control of its own; the row itself does nothing.
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final c = SoftColors.of(context);
    final end = value == null
        ? trailing
        : Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Text(value!, style: SoftText.duration(c)),
          );
    final row = Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
      decoration: BoxDecoration(
        border: divider ? Border(bottom: BorderSide(color: c.separator)) : null,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (end == null)
            Expanded(child: Text(label, style: SoftText.body(c)))
          else ...[
            // Both shrink rather than overflow with a large text size.
            Flexible(
              flex: 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, style: SoftText.body(c)),
              ),
            ),
            Flexible(
              flex: 3,
              child: FittedBox(fit: BoxFit.scaleDown, child: end),
            ),
          ],
          if (icon != null)
            IgnorePointer(
              child: SoftSocketKey(
                socketSize: 44,
                keySize: 34,
                iconSize: 18,
                onPressed: () {},
                child: Icon(icon),
              ),
            ),
        ],
      ),
    );
    if (trailing != null) return row;
    if (onTap == null) {
      return Semantics(label: '$label ${value ?? ''}', excludeSemantics: true, child: row);
    }
    return Semantics(
      button: true,
      label: iconLabel == null ? label : '$label, $iconLabel',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: row),
    );
  }
}
