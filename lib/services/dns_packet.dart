import 'dart:typed_data';

class DnsRecordType {
  static const int a = 1;
  static const int cname = 5;
  static const int mx = 15;
  static const int txt = 16;
  static const int aaaa = 28;
  static const int https = 65;

  static int fromName(String name) {
    switch (name.toUpperCase()) {
      case 'AAAA':
        return aaaa;
      case 'CNAME':
        return cname;
      case 'MX':
        return mx;
      case 'TXT':
        return txt;
      case 'HTTPS':
        return https;
      case 'A':
      default:
        return a;
    }
  }

  static String toName(int code) {
    switch (code) {
      case a:
        return 'A';
      case aaaa:
        return 'AAAA';
      case cname:
        return 'CNAME';
      case mx:
        return 'MX';
      case txt:
        return 'TXT';
      case https:
        return 'HTTPS';
      default:
        return 'TYPE$code';
    }
  }
}

class DnsAnswer {
  const DnsAnswer({
    required this.name,
    required this.type,
    required this.ttl,
    required this.value,
  });

  final String name;
  final int type;
  final int ttl;
  final String value;

  String get typeName => DnsRecordType.toName(type);
}

class DnsResponse {
  const DnsResponse({
    required this.transactionId,
    required this.responseCode,
    required this.answers,
  });

  final int transactionId;
  final int responseCode;
  final List<DnsAnswer> answers;

  int get minTtl {
    if (answers.isEmpty) return 60;
    return answers.map((a) => a.ttl).reduce((a, b) => a < b ? a : b);
  }

  String get primaryAnswer {
    if (answers.isEmpty) return responseCode == 3 ? 'NXDOMAIN' : 'NOANSWER';
    return answers.first.value;
  }
}

/// Minimal RFC 1035 binary DNS packet encoder and decoder.
class DnsPacketCodec {
  /// Encodes a standard recursive DNS query message for [domain] and [qType].
  static Uint8List buildQuery({
    required String domain,
    int qType = DnsRecordType.a,
    int transactionId = 0x1A2B,
  }) {
    final normalized = domain.trim().replaceAll(RegExp(r'\.+$'), '');
    final builder = BytesBuilder(copy: false);

    // Header (12 bytes)
    builder.add(_uint16(transactionId));
    builder.add(_uint16(0x0100)); // Standard query, Recursion Desired (RD=1)
    builder.add(_uint16(1)); // QDCOUNT = 1
    builder.add(_uint16(0)); // ANCOUNT = 0
    builder.add(_uint16(0)); // NSCOUNT = 0
    builder.add(_uint16(0)); // ARCOUNT = 0

    // Question section
    _writeDomainName(builder, normalized);
    builder.add(_uint16(qType));
    builder.add(_uint16(1)); // QCLASS = IN

    return builder.toBytes();
  }

  /// Decodes a binary RFC 1035 DNS response into structured answers.
  static DnsResponse parseResponse(Uint8List packet) {
    if (packet.length < 12) {
      throw const FormatException('Paket DNS terlalu pendek (< 12 byte).');
    }

    final data = ByteData.sublistView(packet);
    final txId = data.getUint16(0);
    final flags = data.getUint16(2);
    final rCode = flags & 0x000F;
    final qdCount = data.getUint16(4);
    final anCount = data.getUint16(6);

    var offset = 12;

    // Skip Question section
    for (var i = 0; i < qdCount; i++) {
      final skipped = _readDomainName(packet, offset);
      offset = skipped.nextOffset + 4; // QTYPE (2) + QCLASS (2)
      if (offset > packet.length) {
        return DnsResponse(
          transactionId: txId,
          responseCode: rCode,
          answers: const [],
        );
      }
    }

    final answers = <DnsAnswer>[];
    for (var i = 0; i < anCount && offset < packet.length; i++) {
      final nameRes = _readDomainName(packet, offset);
      offset = nameRes.nextOffset;
      if (offset + 10 > packet.length) break;

      final type = data.getUint16(offset);
      final ttl = data.getUint32(offset + 4);
      final rdLength = data.getUint16(offset + 8);
      offset += 10;
      if (offset + rdLength > packet.length) break;

      final rdataStart = offset;
      String value;
      if (type == DnsRecordType.a && rdLength == 4) {
        value =
            '${packet[rdataStart]}.${packet[rdataStart + 1]}.${packet[rdataStart + 2]}.${packet[rdataStart + 3]}';
      } else if (type == DnsRecordType.aaaa && rdLength == 16) {
        value = _formatIpv6(packet.sublist(rdataStart, rdataStart + 16));
      } else if (type == DnsRecordType.cname) {
        value = _readDomainName(packet, rdataStart).name;
      } else if (type == DnsRecordType.mx && rdLength > 2) {
        final pref = data.getUint16(rdataStart);
        final exchange = _readDomainName(packet, rdataStart + 2).name;
        value = '$pref $exchange';
      } else if (type == DnsRecordType.txt && rdLength > 0) {
        final txtLen = packet[rdataStart];
        final end = (rdataStart + 1 + txtLen).clamp(0, rdataStart + rdLength);
        value = String.fromCharCodes(packet.sublist(rdataStart + 1, end));
      } else {
        value = '$rdLength byte';
      }

      answers.add(
        DnsAnswer(name: nameRes.name, type: type, ttl: ttl, value: value),
      );
      offset += rdLength;
    }

    return DnsResponse(
      transactionId: txId,
      responseCode: rCode,
      answers: answers,
    );
  }

  static void _writeDomainName(BytesBuilder builder, String domain) {
    if (domain.isEmpty) {
      builder.addByte(0);
      return;
    }
    for (final label in domain.split('.')) {
      if (label.isEmpty) continue;
      final bytes = label.codeUnits;
      if (bytes.length > 63) {
        throw FormatException('Label domain terlalu panjang: $label');
      }
      builder.addByte(bytes.length);
      builder.add(bytes);
    }
    builder.addByte(0);
  }

  static ({String name, int nextOffset}) _readDomainName(
    Uint8List packet,
    int startOffset,
  ) {
    final labels = <String>[];
    var offset = startOffset;
    var jumped = false;
    var nextOffset = startOffset;
    var safety = 0;

    while (offset < packet.length && safety++ < 64) {
      final length = packet[offset];
      if (length == 0) {
        if (!jumped) nextOffset = offset + 1;
        break;
      }
      // Compression pointer (top 2 bits == 11)
      if ((length & 0xC0) == 0xC0) {
        if (offset + 1 >= packet.length) break;
        final pointer = ((length & 0x3F) << 8) | packet[offset + 1];
        if (!jumped) nextOffset = offset + 2;
        offset = pointer;
        jumped = true;
        continue;
      }
      offset++;
      if (offset + length > packet.length) break;
      labels.add(String.fromCharCodes(packet.sublist(offset, offset + length)));
      offset += length;
      if (!jumped) nextOffset = offset;
    }

    return (name: labels.join('.'), nextOffset: nextOffset);
  }

  static Uint8List _uint16(int value) =>
      Uint8List.fromList([(value >> 8) & 0xFF, value & 0xFF]);

  static String _formatIpv6(Uint8List bytes) {
    final groups = <String>[];
    for (var i = 0; i < 16; i += 2) {
      final val = (bytes[i] << 8) | bytes[i + 1];
      groups.add(val.toRadixString(16));
    }
    return groups.join(':');
  }
}
