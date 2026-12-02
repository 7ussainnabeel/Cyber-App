// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'app/app_shell.dart';
import 'core/database/unified_db.dart';
import 'core/registry/service_catalog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await UnifiedDatabase.instance.database;
  await syncCatalogToDb();
  runApp(const UnifiedPlatformApp());
}

class UnifiedPlatformApp extends StatelessWidget {
  const UnifiedPlatformApp({super.key});

  @override
  Widget build(BuildContext context) {
    const obsidianBg = Color(0xFF06090F);
    const surfaceDark = Color(0xFF0C121D);
    const borderDark = Color(0xFF1E2B3E);
    const cyberCyan = Color(0xFF00E5C3);
    const cyberBlue = Color(0xFF0EA5E9);
    const threatRed = Color(0xFFFF4D5A);

    return MaterialApp(
      title: 'AEGIS // SecOps Platform',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: obsidianBg,
        colorScheme: const ColorScheme.dark(
          primary: cyberCyan,
          secondary: cyberBlue,
          surface: surfaceDark,
          error: threatRed,
          onPrimary: obsidianBg,
          onSurface: Color(0xFFE2E8F0),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: surfaceDark,
          foregroundColor: Color(0xFFF8FAFC),
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        cardTheme: CardThemeData(
          color: surfaceDark,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: borderDark, width: 1),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: surfaceDark,
          indicatorColor: cyberCyan.withValues(alpha: 0.16),
          labelTextStyle: WidgetStateProperty.all(
            const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      home: const AppShell(),
    );
  }
}
