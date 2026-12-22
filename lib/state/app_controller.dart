import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/dns_models.dart';
import '../services/dns_resolver.dart';
import '../services/vpn_bridge.dart';

class AppController extends ChangeNotifier {
  AppController({
    EncryptedDnsResolver? resolver,
    VpnBridge? vpnBridge,
  })  : _resolver = resolver ?? EncryptedDnsResolver(),
        _vpnBridge = vpnBridge ?? VpnBridge() {
    _listenToNativeEvents();
  }

  final EncryptedDnsResolver _resolver;
  final VpnBridge _vpnBridge;

  VpnConnectionState _connectionState = VpnConnectionState.disconnected;
  DnsProtocol _protocol = DnsProtocol.doh;
  DnsFilterConfig _filters = const DnsFilterConfig();
  final List<DnsServer> _servers = List.of(DnsPresetServers.defaults);
  String _selectedServerId = DnsPresetServers.defaults.first.id;
  bool _isDarkMode = true;

  final List<DnsQueryLog> _logs = [];
  final Map<String, BenchmarkResult> _benchmarks = {};
  bool _isBenchmarking = false;
  bool _isTestingQuery = false;
  String? _statusMessage;

  Duration _sessionDuration = Duration.zero;
  Timer? _sessionTimer;
  StreamSubscription<Map<dynamic, dynamic>>? _eventSub;

  // Getters
  VpnConnectionState get connectionState => _connectionState;
  DnsProtocol get protocol => _protocol;
  DnsFilterConfig get filters => _filters;
  List<DnsServer> get servers => List.unmodifiable(_servers);
  String get selectedServerId => _selectedServerId;
  bool get isDarkMode => _isDarkMode;
  List<DnsQueryLog> get logs => List.unmodifiable(_logs);
  Map<String, BenchmarkResult> get benchmarks => Map.unmodifiable(_benchmarks);
  bool get isBenchmarking => _isBenchmarking;
  bool get isTestingQuery => _isTestingQuery;
  String? get statusMessage => _statusMessage;
  Duration get sessionDuration => _sessionDuration;
  List<String> get customBlockRules => _resolver.blocklist.customRules;

  DnsServer get selectedServer => _servers.firstWhere(
        (s) => s.id == _selectedServerId,
        orElse: () => _servers.first,
      );

  bool get isConnected => _connectionState == VpnConnectionState.connected;

  int get totalQueries => _logs.length;
  int get blockedQueries =>
      _logs.where((l) => l.status == QueryStatus.blocked).length;
  int get cachedQueries =>
      _logs.where((l) => l.status == QueryStatus.cached).length;

  double get blockRatePercent =>
      totalQueries == 0 ? 0 : (blockedQueries / totalQueries) * 100;

  int? get averageLatencyMs {
    final valid = _logs.where((l) => l.status != QueryStatus.failed).toList();
    if (valid.isEmpty) return null;
    final sum = valid.fold<int>(0, (acc, item) => acc + item.latencyMs);
    return (sum / valid.length).round();
  }

  String? get fastestServerId {
    final successful =
        _benchmarks.values.where((b) => b.success && b.protocol == _protocol);
    if (successful.isEmpty) return null;
    return successful
        .reduce((a, b) => a.latencyMs <= b.latencyMs ? a : b)
        .serverId;
  }

  String get formattedDuration {
    final hours = _sessionDuration.inHours;
    final mins = _sessionDuration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = _sessionDuration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$mins:$secs';
    }
    return '$mins:$secs';
  }

  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }

  Future<void> toggleConnection() async {
    if (_connectionState == VpnConnectionState.connecting ||
        _connectionState == VpnConnectionState.disconnecting) {
      return;
    }

    if (isConnected) {
      _connectionState = VpnConnectionState.disconnecting;
      notifyListeners();
      await _vpnBridge.stopVpn();
      _stopTimer();
      _connectionState = VpnConnectionState.disconnected;
      _statusMessage = 'Koneksi DNS terenkripsi diputuskan.';
      notifyListeners();
      return;
    }

    _connectionState = VpnConnectionState.connecting;
    _statusMessage = null;
    notifyListeners();

    final permitted = await _vpnBridge.prepareVpn();
    if (!permitted) {
      _connectionState = VpnConnectionState.disconnected;
      _statusMessage = 'Izin VPN ditolak oleh sistem.';
      notifyListeners();
      return;
    }

    final started = await _vpnBridge.startVpn(
      server: selectedServer,
      protocol: _protocol,
      filters: _filters,
      customBlockedDomains: _resolver.blocklist.customRules,
    );

    if (started) {
      _connectionState = VpnConnectionState.connected;
      _startTimer();
      _statusMessage = 'Terhubung ke ${selectedServer.name} (${_protocol.shortLabel}).';
    } else {
      _connectionState = VpnConnectionState.error;
      _statusMessage = 'Gagal memulai layanan VPN lokal.';
    }
    notifyListeners();
  }

  void setProtocol(DnsProtocol value) {
    if (_protocol == value) return;
    _protocol = value;
    _syncNativeConfig();
    notifyListeners();
  }

  void selectServer(String serverId) {
    if (_selectedServerId == serverId) return;
    _selectedServerId = serverId;
    _syncNativeConfig();
    notifyListeners();
  }

  void addCustomServer({
    required String name,
    required String ipv4,
    required String dohUrl,
    required String dotHostname,
  }) {
    final id = 'custom-${DateTime.now().millisecondsSinceEpoch}';
    final server = DnsServer(
      id: id,
      name: name.trim(),
      ipv4: ipv4.trim(),
      dohUrl: dohUrl.trim(),
      dotHostname: dotHostname.trim(),
      description: 'Server DNS kustom pengguna',
      isCustom: true,
    );
    _servers.add(server);
    _selectedServerId = id;
    _syncNativeConfig();
    notifyListeners();
  }

  void removeCustomServer(String id) {
    final idx = _servers.indexWhere((s) => s.id == id && s.isCustom);
    if (idx == -1) return;
    _servers.removeAt(idx);
    if (_selectedServerId == id) {
      _selectedServerId = _servers.first.id;
      _syncNativeConfig();
    }
    notifyListeners();
  }

  void updateFilters(DnsFilterConfig updated) {
    _filters = updated;
    _syncNativeConfig();
    notifyListeners();
  }

  void addCustomBlockRule(String domain) {
    _resolver.blocklist.addCustomRule(domain);
    _syncNativeConfig();
    notifyListeners();
  }

  void removeCustomBlockRule(String domain) {
    _resolver.blocklist.removeCustomRule(domain);
    _syncNativeConfig();
    notifyListeners();
  }

  /// Resolves a domain directly through the selected encrypted DNS server.
  Future<DnsQueryLog> testDomainQuery(
    String domain, {
    String recordType = 'A',
  }) async {
    _isTestingQuery = true;
    notifyListeners();
    try {
      final result = await _resolver.resolve(
        domain: domain,
        server: selectedServer,
        protocol: _protocol,
        filters: _filters,
        recordType: recordType,
      );
      _prependLog(result);
      return result;
    } finally {
      _isTestingQuery = false;
      notifyListeners();
    }
  }

  /// Runs real latency checks against all configured DNS servers.
  Future<void> runBenchmark() async {
    if (_isBenchmarking) return;
    _isBenchmarking = true;
    _benchmarks.clear();
    notifyListeners();

    try {
      final activeProtocol = _protocol;
      await Future.wait(
        _servers.map((server) async {
          final res = await _resolver.benchmarkServer(
            server: server,
            protocol: activeProtocol,
          );
          _benchmarks[server.id] = res;
          notifyListeners();
        }),
      );
    } finally {
      _isBenchmarking = false;
      notifyListeners();
    }
  }

  void clearLogs() {
    _logs.clear();
    _resolver.clearCache();
    notifyListeners();
  }

  void _prependLog(DnsQueryLog log) {
    _logs.insert(0, log);
    if (_logs.length > 200) {
      _logs.removeLast();
    }
  }

  void _syncNativeConfig() {
    if (!isConnected) return;
    unawaited(
      _vpnBridge.updateConfig(
        server: selectedServer,
        protocol: _protocol,
        filters: _filters,
        customBlockedDomains: _resolver.blocklist.customRules,
      ),
    );
  }

  void _listenToNativeEvents() {
    _eventSub = _vpnBridge.events.listen((event) {
      final type = event['type'] as String?;
      if (type == 'query') {
        final statusStr = (event['status'] as String?) ?? 'allowed';
        final status = QueryStatus.values.firstWhere(
          (s) => s.name == statusStr,
          orElse: () => QueryStatus.allowed,
        );
        final reasonStr = event['blockCategory'] as String?;
        final blockCat = reasonStr == null
            ? null
            : BlockCategory.values.firstWhere(
                (c) => c.name == reasonStr,
                orElse: () => BlockCategory.custom,
              );
        _prependLog(
          DnsQueryLog(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            domain: (event['domain'] as String?) ?? 'unknown',
            recordType: (event['recordType'] as String?) ?? 'A',
            status: status,
            serverIp: (event['serverIp'] as String?) ?? selectedServer.ipv4,
            protocol: _protocol,
            latencyMs: (event['latencyMs'] as num?)?.toInt() ?? 0,
            timestamp: DateTime.now(),
            answer: (event['answer'] as String?) ?? '',
            blockCategory: blockCat,
          ),
        );
        notifyListeners();
      } else if (type == 'state') {
        final stateStr = event['state'] as String?;
        if (stateStr == 'disconnected') {
          _stopTimer();
          _connectionState = VpnConnectionState.disconnected;
          notifyListeners();
        } else if (stateStr == 'connected') {
          _startTimer();
          _connectionState = VpnConnectionState.connected;
          notifyListeners();
        }
      }
    });
  }

  void _startTimer() {
    _sessionTimer?.cancel();
    _sessionDuration = Duration.zero;
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _sessionDuration += const Duration(seconds: 1);
      notifyListeners();
    });
  }

  void _stopTimer() {
    _sessionTimer?.cancel();
    _sessionTimer = null;
    _sessionDuration = Duration.zero;
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _eventSub?.cancel();
    super.dispose();
  }
}
