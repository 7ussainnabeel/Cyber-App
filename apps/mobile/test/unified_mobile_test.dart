import 'dart:typed_data';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unified_cyber_platform/core/config/server_config.dart';
import 'package:unified_cyber_platform/core/registry/service_catalog.dart';
import 'package:unified_cyber_platform/modules/it_tools/it_tools_catalog.dart';
import 'package:unified_cyber_platform/modules/it_tools/it_tools_screen.dart';
import 'package:unified_cyber_platform/modules/vault/kdbx_decryptor.dart';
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

  group('KdbxDecryptor', () {
    test('detects KDBX magic bytes and parses KeePass XML entries', () {
      expect(KdbxDecryptor.isKdbx(Uint8List.fromList([0x03, 0xD9, 0xA2, 0x9A, 0, 0, 0, 0, 1, 0, 3, 0])), isTrue);
      expect(KdbxDecryptor.isKdbx(Uint8List.fromList([1, 2, 3, 4])), isFalse);

      const xml = '''
<KeePassFile><Root><Group><Entry>
  <String><Key>Title</Key><Value>Prod Server</Value></String>
  <String><Key>UserName</Key><Value>root</Value></String>
  <String><Key>Password</Key><Value>S3cr3t!</Value></String>
  <String><Key>URL</Key><Value>https://srv.local</Value></String>
</Entry></Group></Root></KeePassFile>''';
      final entries = KdbxDecryptor.parseXmlEntries(xml);
      expect(entries.length, 1);
      expect(entries.first.title, 'Prod Server');
      expect(entries.first.username, 'root');
      expect(entries.first.password, 'S3cr3t!');
    });
  });
}
