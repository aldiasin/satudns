import 'dart:async';

import 'package:flutter/services.dart';

import '../models/dns_models.dart';

/// Platform channel bridge to Android `SatuDnsVpnService` and iOS `NEPacketTunnelProvider`.
class VpnBridge {
  static const MethodChannel _method = MethodChannel('id.satudns.satudns/vpn');
  static const EventChannel _events = EventChannel('id.satudns.satudns/vpn_events');

  Stream<Map<dynamic, dynamic>> get events {
    return _events
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .cast<Map<dynamic, dynamic>>()
        .handleError((_) {});
  }

  /// Requests OS VPN permission dialog if needed. Returns true when authorized.
  Future<bool> prepareVpn() async {
    try {
      final result = await _method.invokeMethod<bool>('prepareVpn');
      return result ?? false;
    } on MissingPluginException {
      // Fallback mode for tests / simulator / desktop previews.
      return true;
    } on PlatformException {
      return false;
    }
  }

  /// Starts native TUN DNS proxy tunnel with the given server, protocol, and filters.
  Future<bool> startVpn({
    required DnsServer server,
    required DnsProtocol protocol,
    required DnsFilterConfig filters,
    required List<String> customBlockedDomains,
  }) async {
    try {
      final started = await _method.invokeMethod<bool>('startVpn', {
        ...server.toMap(protocol),
        ...filters.toMap(),
        'customBlockedDomains': customBlockedDomains,
      });
      return started ?? false;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  Future<void> stopVpn() async {
    try {
      await _method.invokeMethod<void>('stopVpn');
    } on MissingPluginException {
      // No-op in preview mode.
    }
  }

  Future<void> updateConfig({
    required DnsServer server,
    required DnsProtocol protocol,
    required DnsFilterConfig filters,
    required List<String> customBlockedDomains,
  }) async {
    try {
      await _method.invokeMethod<void>('updateConfig', {
        ...server.toMap(protocol),
        ...filters.toMap(),
        'customBlockedDomains': customBlockedDomains,
      });
    } on MissingPluginException {
      // No-op in preview mode.
    }
  }
}
