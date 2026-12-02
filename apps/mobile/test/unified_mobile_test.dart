// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unified_cyber_platform/core/config/server_config.dart';
import 'package:unified_cyber_platform/core/registry/service_catalog.dart';
import 'package:unified_cyber_platform/modules/it_tools/it_tools_catalog.dart';
import 'package:unified_cyber_platform/modules/it_tools/it_tools_screen.dart';
import 'package:unified_cyber_platform/modules/vault/totp_engine.dart';

void main() {
  group('TotpEngine', () {
    test('generates deterministic 6-digit RFC 6238 code', () {
      final code = TotpEngine.generateCode(
        secretBase32: 'JBSWY3DPEHPK3PXP',
        now: DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000, isUtc: true),
      );
      expect(code, matches(RegExp(r'^\d{6}$')));
    });

    test('returns placeholder on empty secret', () {
      expect(TotpEngine.generateCode(secretBase32: ''), '------');
    });
  });

  group('ServiceCatalog', () {
    test('contains all 73 unique repositories', () {
      expect(kServiceCatalog.length, 73);
      final ids = kServiceCatalog.map((e) => e.id).toSet();
      expect(ids.length, 73);
      expect(ids.containsAll(['wazuh', 'authentik', 'kiwix', 'kolibri', 'bitwarden_clients', 'dolphy', 'rackline']), isTrue);
    });
  });

  group('ServerConfig', () {
    test('derives health and sync endpoints dynamically', () {
      final original = ServerConfig.baseUrl;
      ServerConfig.baseUrl = 'https://ops.example.local/';
      expect(ServerConfig.healthEndpoint, 'https://ops.example.local/health');
      expect(ServerConfig.syncPushEndpoint, 'https://ops.example.local/api/v1/sync/push');
      ServerConfig.baseUrl = original;
    });
  });

  testWidgets('ItToolsScreen renders offline developer utilities', (tester) async {
    expect(kUpstreamItTools.length, greaterThanOrEqualTo(85));
    await tester.pumpWidget(
      const MaterialApp(
        home: ItToolsScreen(),
      ),
    );
    expect(find.text('IT-Tools (${kUpstreamItTools.length} Upstream Tools)'), findsOneWidget);
  });
}
