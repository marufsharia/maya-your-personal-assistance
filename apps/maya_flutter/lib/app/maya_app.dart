import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/maya_shell.dart';

class MayaApp extends StatelessWidget {
  const MayaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Maya',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      home: const MayaShell(),
    );
  }
}
