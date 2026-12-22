import '../models/dns_models.dart';

/// Local DNS blocklist engine supporting exact and subdomain matching.
class BlocklistService {
  static const Set<String> _malwareDomains = {
    'malware-test.badssl.com',
    'eicar.org',
    'phishing-example.com',
    'ransomware-tracker.net',
    'cryptominer.example',
    'evil-payload.test',
  };

  static const Set<String> _adAndTrackerDomains = {
    'doubleclick.net',
    'googlesyndication.com',
    'googleadservices.com',
    'adservice.google.com',
    'analytics.tiktok.com',
    'ads.youtube.com',
    'ads.facebook.com',
    'pixel.facebook.com',
    'telemetry.microsoft.com',
    'scorecardresearch.com',
    'taboola.com',
    'outbrain.com',
    'criteo.com',
    'adnxs.com',
    'moatads.com',
  };

  static const Set<String> _adultDomains = {
    'adult-example.xxx',
    'nsfw-demo.test',
    'porn-example.com',
  };

  final Set<String> _customBlockedDomains = {};

  void addCustomRule(String domain) {
    final cleaned = _normalize(domain);
    if (cleaned.isNotEmpty) {
      _customBlockedDomains.add(cleaned);
    }
  }

  void removeCustomRule(String domain) {
    _customBlockedDomains.remove(_normalize(domain));
  }

  List<String> get customRules => _customBlockedDomains.toList()..sort();

  /// Returns the matching [BlockCategory] if [domain] should be blocked, else null.
  BlockCategory? match(String domain, DnsFilterConfig config) {
    final normalized = _normalize(domain);
    if (normalized.isEmpty) return null;

    if (_matchesAny(normalized, _customBlockedDomains)) {
      return BlockCategory.custom;
    }
    if (config.blockMalware && _matchesAny(normalized, _malwareDomains)) {
      return BlockCategory.malware;
    }
    if (config.blockAds && _matchesAny(normalized, _adAndTrackerDomains)) {
      return BlockCategory.ads;
    }
    if (config.blockAdult && _matchesAny(normalized, _adultDomains)) {
      return BlockCategory.adult;
    }
    return null;
  }

  bool _matchesAny(String domain, Set<String> rules) {
    for (final rule in rules) {
      if (domain == rule || domain.endsWith('.$rule')) {
        return true;
      }
    }
    return false;
  }

  String _normalize(String raw) =>
      raw.trim().toLowerCase().replaceAll(RegExp(r'\.+$'), '');
}
