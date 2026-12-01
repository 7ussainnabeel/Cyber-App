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
    return MaterialApp(
      title: 'Unified Cyber & IT Platform',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0F766E),
        brightness: Brightness.dark,
      ),
      home: const AppShell(),
    );
  }
}
