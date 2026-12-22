import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../models/dns_models.dart';
import 'blocklist_service.dart';
import 'dns_packet.dart';

class _CacheEntry {
  _CacheEntry({required this.response, required this.expiresAt});

  final DnsResponse response;
  final DateTime expiresAt;

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

/// Real encrypted DNS resolver supporting DoH (RFC 8484) and DoT (RFC 7858).
class EncryptedDnsResolver {
  EncryptedDnsResolver({BlocklistService? blocklist})
      : blocklist = blocklist ?? BlocklistService();

  final BlocklistService blocklist;
  final Map<String, _CacheEntry> _cache = {};
  final Random _random = Random();

  void clearCache() => _cache.clear();

  /// Resolves [domain] against [server] using [protocol] (DoH or DoT).
  Future<DnsQueryLog> resolve({
    required String domain,
    required DnsServer server,
    required DnsProtocol protocol,
    required DnsFilterConfig filters,
    String recordType = 'A',
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final cleanedDomain = domain.trim().toLowerCase();
    final now = DateTime.now();
    final logId = '${now.microsecondsSinceEpoch}-${_random.nextInt(9999)}';

    // 1. Local blocklist check
    final blockedCategory = blocklist.match(cleanedDomain, filters);
    if (blockedCategory != null) {
      return DnsQueryLog(
        id: logId,
        domain: cleanedDomain,
        recordType: recordType,
        status: QueryStatus.blocked,
        serverIp: server.ipv4,
        protocol: protocol,
        latencyMs: 1,
        timestamp: now,
        answer: recordType == 'AAAA' ? '::' : '0.0.0.0',
        blockCategory: blockedCategory,
      );
    }

    // 2. Cache check
    final cacheKey = '${server.id}:${protocol.name}:$cleanedDomain:$recordType';
    final cached = _cache[cacheKey];
    if (cached != null && !cached.isExpired) {
      return DnsQueryLog(
        id: logId,
        domain: cleanedDomain,
        recordType: recordType,
        status: QueryStatus.cached,
        serverIp: server.ipv4,
        protocol: protocol,
        latencyMs: 1,
        timestamp: now,
        answer: cached.response.primaryAnswer,
      );
    }

    // 3. Send encrypted upstream DNS query
    final qType = DnsRecordType.fromName(recordType);
    final txId = _random.nextInt(0xFFFF);
    final queryBytes = DnsPacketCodec.buildQuery(
      domain: cleanedDomain,
      qType: qType,
      transactionId: txId,
    );

    final stopwatch = Stopwatch()..start();
    try {
      final rawResponse = protocol == DnsProtocol.doh
          ? await _queryDoH(server.dohUrl, queryBytes, timeout)
          : await _queryDoT(server.dotHostname, queryBytes, timeout);
      stopwatch.stop();

      final parsed = DnsPacketCodec.parseResponse(rawResponse);
      final ttlSeconds = parsed.minTtl.clamp(15, 600);
      _cache[cacheKey] = _CacheEntry(
        response: parsed,
        expiresAt: DateTime.now().add(Duration(seconds: ttlSeconds)),
      );

      return DnsQueryLog(
        id: logId,
        domain: cleanedDomain,
        recordType: recordType,
        status: QueryStatus.allowed,
        serverIp: server.ipv4,
        protocol: protocol,
        latencyMs: stopwatch.elapsedMilliseconds,
        timestamp: now,
        answer: parsed.primaryAnswer,
      );
    } catch (e) {
      stopwatch.stop();
      return DnsQueryLog(
        id: logId,
        domain: cleanedDomain,
        recordType: recordType,
        status: QueryStatus.failed,
        serverIp: server.ipv4,
        protocol: protocol,
        latencyMs: stopwatch.elapsedMilliseconds,
        timestamp: now,
        answer: '-',
        errorMessage: e.toString(),
      );
    }
  }

  /// Measures latency for [server] using [protocol].
  Future<BenchmarkResult> benchmarkServer({
    required DnsServer server,
    required DnsProtocol protocol,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final queryBytes = DnsPacketCodec.buildQuery(
      domain: 'cloudflare.com',
      qType: DnsRecordType.a,
      transactionId: _random.nextInt(0xFFFF),
    );
    final stopwatch = Stopwatch()..start();
    try {
      if (protocol == DnsProtocol.doh) {
        await _queryDoH(server.dohUrl, queryBytes, timeout);
      } else {
        await _queryDoT(server.dotHostname, queryBytes, timeout);
      }
      stopwatch.stop();
      return BenchmarkResult(
        serverId: server.id,
        protocol: protocol,
        latencyMs: stopwatch.elapsedMilliseconds,
        success: true,
      );
    } catch (e) {
      stopwatch.stop();
      return BenchmarkResult(
        serverId: server.id,
        protocol: protocol,
        latencyMs: stopwatch.elapsedMilliseconds,
        success: false,
        error: e.toString(),
      );
    }
  }

  /// Sends RFC 8484 DNS-over-HTTPS POST request with `application/dns-message`.
  Future<Uint8List> _queryDoH(
    String dohUrl,
    Uint8List queryBytes,
    Duration timeout,
  ) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final request = await client.postUrl(Uri.parse(dohUrl)).timeout(timeout);
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/dns-message');
      request.headers.set(HttpHeaders.acceptHeader, 'application/dns-message');
      request.contentLength = queryBytes.length;
      request.add(queryBytes);

      final response = await request.close().timeout(timeout);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('DoH status HTTP ${response.statusCode}');
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(timeout)) {
        builder.add(chunk);
      }
      return builder.toBytes();
    } finally {
      client.close(force: true);
    }
  }

  /// Sends RFC 7858 DNS-over-TLS query over port 853 with 2-byte length prefix.
  Future<Uint8List> _queryDoT(
    String hostname,
    Uint8List queryBytes,
    Duration timeout,
  ) async {
    final socket = await SecureSocket.connect(
      hostname,
      853,
      timeout: timeout,
    );
    try {
      final framed = BytesBuilder(copy: false)
        ..addByte((queryBytes.length >> 8) & 0xFF)
        ..addByte(queryBytes.length & 0xFF)
        ..add(queryBytes);
      socket.add(framed.toBytes());
      await socket.flush();

      final buffer = <int>[];
      int? expectedLength;
      await for (final chunk in socket.timeout(timeout)) {
        buffer.addAll(chunk);
        if (expectedLength == null && buffer.length >= 2) {
          expectedLength = (buffer[0] << 8) | buffer[1];
        }
        if (expectedLength != null && buffer.length >= expectedLength + 2) {
          return Uint8List.fromList(buffer.sublist(2, expectedLength + 2));
        }
      }
      throw const SocketException('Koneksi DoT ditutup sebelum respons lengkap.');
    } finally {
      socket.destroy();
    }
  }
}
