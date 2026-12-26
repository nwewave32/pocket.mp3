import 'package:flutter/material.dart';

import 'app/theme_setting.dart';
import 'design/design_preview.dart';
import 'design/licenses.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  // Before the first frame, so a chosen theme doesn't flash the other one.
  final theme = ThemeSetting();
  await theme.load();
  runApp(DesignPreviewApp(theme: theme));
}
