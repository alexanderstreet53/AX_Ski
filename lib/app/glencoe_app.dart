import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_theme.dart';
import '../state/mountain_report_controller.dart';
import 'home_shell.dart';

class GlencoeApp extends StatelessWidget {
  const GlencoeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => MountainReportController()..init()),
      ],
      child: MaterialApp(
        title: 'Glencoe Ski',
        debugShowCheckedModeBanner: false,
        theme: CairngormTheme.light(),
        darkTheme: CairngormTheme.dark(),
        themeMode: ThemeMode.system,
        home: const HomeShell(),
      ),
    );
  }
}

