import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:satudns/main.dart';
import 'package:satudns/models/dns_models.dart';
import 'package:satudns/services/vpn_bridge.dart';
import 'package:satudns/state/app_controller.dart';

class _FakeVpnBridge extends VpnBridge {
  @override
  Stream<Map<dynamic, dynamic>> get events => const Stream.empty();

  @override
  Future<bool> prepareVpn() async => true;

  @override
  Future<bool> startVpn({
    required DnsServer server,
    required DnsProtocol protocol,
    required DnsFilterConfig filters,
    required List<String> customBlockedDomains,
  }) async =>
      true;

  @override
  Future<void> stopVpn() async {}

  @override
  Future<void> updateConfig({
    required DnsServer server,
    required DnsProtocol protocol,
    required DnsFilterConfig filters,
    required List<String> customBlockedDomains,
  }) async {}
}

void main() {
  testWidgets('SatuDnsApp renders home screen, toggles connection, and navigates tabs',
      (tester) async {
    final controller = AppController(vpnBridge: _FakeVpnBridge());
    addTearDown(controller.dispose);

    await tester.pumpWidget(SatuDnsApp(controller: controller));
    expect(find.text('SatuDNS'), findsOneWidget);
    expect(find.text('1.1.1.1'), findsOneWidget);
    expect(find.text('Tidak Terhubung'), findsOneWidget);

    // Tap the mega toggle switch icon
    await tester.tap(find.byIcon(Icons.power_settings_new_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Terhubung'), findsOneWidget);

    // Navigate to Server tab
    await tester.tap(find.text('Server'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Protokol Enkripsi'), findsOneWidget);
    expect(find.text('Blokir Malware & Phishing'), findsOneWidget);

    // Navigate to Kecepatan tab
    await tester.tap(find.text('Kecepatan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Jalankan Tes'), findsOneWidget);

    // Navigate to Log tab and verify blocked domain resolves locally
    await tester.tap(find.text('Log'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.enterText(
      find.widgetWithText(TextField, 'Uji domain (mis. google.com)'),
      'doubleclick.net',
    );
    await tester.tap(find.text('Cek'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('doubleclick.net'), findsOneWidget);
    expect(find.textContaining('DIBLOKIR'), findsOneWidget);
  });
}
