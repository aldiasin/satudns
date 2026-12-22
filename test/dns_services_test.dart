import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:satudns/models/dns_models.dart';
import 'package:satudns/services/blocklist_service.dart';
import 'package:satudns/services/dns_packet.dart';

void main() {
  group('DnsPacketCodec', () {
    test('builds valid RFC 1035 A query packet', () {
      final packet = DnsPacketCodec.buildQuery(
        domain: 'example.com',
        qType: DnsRecordType.a,
        transactionId: 0x1234,
      );

      expect(packet.length, 29);
      expect(packet[0], 0x12);
      expect(packet[1], 0x34);
      // RD flag set (0x0100)
      expect(packet[2], 0x01);
      expect(packet[3], 0x00);
      // QDCOUNT = 1
      expect(packet[4], 0x00);
      expect(packet[5], 0x01);
      // Label length for "example" == 7
      expect(packet[12], 7);
    });

    test('parses A record response with compression pointer', () {
      final responseBytes = Uint8List.fromList([
        0x12, 0x34, // ID
        0x81, 0x80, // Flags: response, no error
        0x00, 0x01, // QDCOUNT = 1
        0x00, 0x01, // ANCOUNT = 1
        0x00, 0x00, // NSCOUNT = 0
        0x00, 0x00, // ARCOUNT = 0
        // Question: example.com
        7, ...'example'.codeUnits,
        3, ...'com'.codeUnits,
        0x00,
        0x00, 0x01, // QTYPE = A
        0x00, 0x01, // QCLASS = IN
        // Answer: pointer to offset 12 (0xC00C)
        0xC0, 0x0C,
        0x00, 0x01, // TYPE = A
        0x00, 0x01, // CLASS = IN
        0x00, 0x00, 0x00, 0x3C, // TTL = 60
        0x00, 0x04, // RDLEN = 4
        93, 184, 216, 34,
      ]);

      final parsed = DnsPacketCodec.parseResponse(responseBytes);
      expect(parsed.transactionId, 0x1234);
      expect(parsed.responseCode, 0);
      expect(parsed.answers.length, 1);
      expect(parsed.answers.first.name, 'example.com');
      expect(parsed.answers.first.value, '93.184.216.34');
      expect(parsed.answers.first.ttl, 60);
    });
  });

  group('BlocklistService', () {
    test('matches exact, subdomain, and respects filter toggles', () {
      final engine = BlocklistService();
      const defaultFilters = DnsFilterConfig(
        blockMalware: true,
        blockAds: true,
        blockAdult: false,
      );

      expect(
        engine.match('doubleclick.net', defaultFilters),
        BlockCategory.ads,
      );
      expect(
        engine.match('stats.doubleclick.net', defaultFilters),
        BlockCategory.ads,
      );
      expect(
        engine.match('eicar.org', defaultFilters),
        BlockCategory.malware,
      );
      expect(engine.match('adult-example.xxx', defaultFilters), isNull);
      expect(
        engine.match(
          'adult-example.xxx',
          defaultFilters.copyWith(blockAdult: true),
        ),
        BlockCategory.adult,
      );

      engine.addCustomRule('tracker.lokal.id');
      expect(
        engine.match('sub.tracker.lokal.id', defaultFilters),
        BlockCategory.custom,
      );
    });
  });
}
