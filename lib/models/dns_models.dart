enum DnsProtocol {
  doh('DoH', 'DNS-over-HTTPS', 443),
  dot('DoT', 'DNS-over-TLS', 853);

  const DnsProtocol(this.shortLabel, this.fullLabel, this.defaultPort);

  final String shortLabel;
  final String fullLabel;
  final int defaultPort;
}

enum VpnConnectionState {
  disconnected,
  connecting,
  connected,
  disconnecting,
  error,
}

enum BlockCategory {
  malware('Malware'),
  ads('Iklan & Tracker'),
  adult('Konten Dewasa'),
  custom('Aturan Kustom');

  const BlockCategory(this.label);
  final String label;
}

enum QueryStatus {
  allowed,
  blocked,
  cached,
  failed,
}

class DnsFilterConfig {
  const DnsFilterConfig({
    this.blockMalware = true,
    this.blockAds = true,
    this.blockAdult = false,
  });

  final bool blockMalware;
  final bool blockAds;
  final bool blockAdult;

  DnsFilterConfig copyWith({
    bool? blockMalware,
    bool? blockAds,
    bool? blockAdult,
  }) {
    return DnsFilterConfig(
      blockMalware: blockMalware ?? this.blockMalware,
      blockAds: blockAds ?? this.blockAds,
      blockAdult: blockAdult ?? this.blockAdult,
    );
  }

  Map<String, dynamic> toMap() => {
        'blockMalware': blockMalware,
        'blockAds': blockAds,
        'blockAdult': blockAdult,
      };
}

class DnsServer {
  const DnsServer({
    required this.id,
    required this.name,
    required this.ipv4,
    required this.dohUrl,
    required this.dotHostname,
    required this.description,
    this.ipv6,
    this.isCustom = false,
    this.supportsMalwareFilter = false,
    this.supportsAdultFilter = false,
    this.supportsAdFilter = false,
  });

  final String id;
  final String name;
  final String ipv4;
  final String? ipv6;
  final String dohUrl;
  final String dotHostname;
  final String description;
  final bool isCustom;
  final bool supportsMalwareFilter;
  final bool supportsAdultFilter;
  final bool supportsAdFilter;

  String endpointFor(DnsProtocol protocol) =>
      protocol == DnsProtocol.doh ? dohUrl : '$dotHostname:${protocol.defaultPort}';

  Map<String, dynamic> toMap(DnsProtocol protocol) => {
        'id': id,
        'name': name,
        'ipv4': ipv4,
        'ipv6': ipv6 ?? '',
        'dohUrl': dohUrl,
        'dotHostname': dotHostname,
        'protocol': protocol.name,
      };
}

class DnsPresetServers {
  static const List<DnsServer> defaults = [
    DnsServer(
      id: 'cloudflare',
      name: 'Cloudflare',
      ipv4: '1.1.1.1',
      ipv6: '2606:4700:4700::1111',
      dohUrl: 'https://cloudflare-dns.com/dns-query',
      dotHostname: 'one.one.one.one',
      description: 'Tercepat & fokus privasi tanpa log',
    ),
    DnsServer(
      id: 'cloudflare-security',
      name: 'Cloudflare Security',
      ipv4: '1.1.1.2',
      ipv6: '2606:4700:4700::1112',
      dohUrl: 'https://security.cloudflare-dns.com/dns-query',
      dotHostname: 'security.cloudflare-dns.com',
      description: '1.1.1.1 dengan blokir malware otomatis',
      supportsMalwareFilter: true,
    ),
    DnsServer(
      id: 'cloudflare-family',
      name: 'Cloudflare Family',
      ipv4: '1.1.1.3',
      ipv6: '2606:4700:4700::1113',
      dohUrl: 'https://family.cloudflare-dns.com/dns-query',
      dotHostname: 'family.cloudflare-dns.com',
      description: 'Blokir malware & konten dewasa',
      supportsMalwareFilter: true,
      supportsAdultFilter: true,
    ),
    DnsServer(
      id: 'google',
      name: 'Google Public DNS',
      ipv4: '8.8.8.8',
      ipv6: '2001:4860:4860::8888',
      dohUrl: 'https://dns.google/dns-query',
      dotHostname: 'dns.google',
      description: 'Anycast global yang stabil & andal',
    ),
    DnsServer(
      id: 'quad9',
      name: 'Quad9',
      ipv4: '9.9.9.9',
      ipv6: '2620:fe::fe',
      dohUrl: 'https://dns.quad9.net/dns-query',
      dotHostname: 'dns.quad9.net',
      description: 'Perlindungan ancaman siber & phishing',
      supportsMalwareFilter: true,
    ),
    DnsServer(
      id: 'adguard',
      name: 'AdGuard DNS',
      ipv4: '94.140.14.14',
      ipv6: '2a10:50c0::ad1:ff',
      dohUrl: 'https://dns.adguard-dns.com/dns-query',
      dotHostname: 'dns.adguard-dns.com',
      description: 'Blokir iklan, tracker & domain berbahaya',
      supportsMalwareFilter: true,
      supportsAdFilter: true,
    ),
  ];
}

class DnsQueryLog {
  const DnsQueryLog({
    required this.id,
    required this.domain,
    required this.recordType,
    required this.status,
    required this.serverIp,
    required this.protocol,
    required this.latencyMs,
    required this.timestamp,
    this.answer = '',
    this.blockCategory,
    this.errorMessage,
  });

  final String id;
  final String domain;
  final String recordType;
  final QueryStatus status;
  final String serverIp;
  final DnsProtocol protocol;
  final int latencyMs;
  final DateTime timestamp;
  final String answer;
  final BlockCategory? blockCategory;
  final String? errorMessage;

  String get formattedTime {
    final hh = timestamp.hour.toString().padLeft(2, '0');
    final mm = timestamp.minute.toString().padLeft(2, '0');
    final ss = timestamp.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }
}

class BenchmarkResult {
  const BenchmarkResult({
    required this.serverId,
    required this.protocol,
    required this.latencyMs,
    required this.success,
    this.error,
  });

  final String serverId;
  final DnsProtocol protocol;
  final int latencyMs;
  final bool success;
  final String? error;
}
