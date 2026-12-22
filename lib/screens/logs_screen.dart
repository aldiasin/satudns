import 'package:material_ui/material_ui.dart';

import '../models/dns_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class LogsScreen extends StatefulWidget {
  const LogsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  final TextEditingController _queryController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  String _selectedType = 'A';
  QueryStatus? _statusFilter;

  @override
  void dispose() {
    _queryController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _submitTestQuery() async {
    final domain = _queryController.text.trim();
    if (domain.isEmpty) return;
    await widget.controller.testDomainQuery(domain, recordType: _selectedType);
    _queryController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final theme = Theme.of(context);
    final searchTerm = _searchController.text.trim().toLowerCase();

    final filtered = c.logs.where((log) {
      if (_statusFilter != null && log.status != _statusFilter) return false;
      if (searchTerm.isNotEmpty &&
          !log.domain.toLowerCase().contains(searchTerm)) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              // Live DNS query tester
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _queryController,
                      onSubmitted: (_) => _submitTestQuery(),
                      decoration: InputDecoration(
                        hintText: 'Uji domain (mis. google.com)',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: _selectedType,
                    underline: const SizedBox.shrink(),
                    items: const ['A', 'AAAA', 'CNAME', 'MX', 'TXT']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedType = v);
                    },
                  ),
                  const SizedBox(width: 4),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryOrange,
                    ),
                    onPressed: c.isTestingQuery ? null : _submitTestQuery,
                    child: c.isTestingQuery
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Cek'),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Summary row
              Row(
                children: [
                  Expanded(
                    child: _StatPill(
                      label: 'Rasio Blokir',
                      value: '${c.blockRatePercent.toStringAsFixed(0)}%',
                      color: AppColors.dangerRed,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatPill(
                      label: 'Rata-rata',
                      value: c.averageLatencyMs == null
                          ? '-- ms'
                          : '${c.averageLatencyMs} ms',
                      color: AppColors.skyBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatPill(
                      label: 'Cache Hit',
                      value: '${c.cachedQueries}',
                      color: AppColors.emerald,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Search & Filter chips
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Cari domain di log...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('Semua'),
                      selected: _statusFilter == null,
                      onSelected: (_) => setState(() => _statusFilter = null),
                    ),
                    const SizedBox(width: 6),
                    FilterChip(
                      label: const Text('Diizinkan'),
                      selected: _statusFilter == QueryStatus.allowed,
                      onSelected: (_) =>
                          setState(() => _statusFilter = QueryStatus.allowed),
                    ),
                    const SizedBox(width: 6),
                    FilterChip(
                      label: const Text('Diblokir'),
                      selected: _statusFilter == QueryStatus.blocked,
                      onSelected: (_) =>
                          setState(() => _statusFilter = QueryStatus.blocked),
                    ),
                    const SizedBox(width: 6),
                    FilterChip(
                      label: const Text('Cache'),
                      selected: _statusFilter == QueryStatus.cached,
                      onSelected: (_) =>
                          setState(() => _statusFilter = QueryStatus.cached),
                    ),
                    const SizedBox(width: 6),
                    FilterChip(
                      label: const Text('Gagal'),
                      selected: _statusFilter == QueryStatus.failed,
                      onSelected: (_) =>
                          setState(() => _statusFilter = QueryStatus.failed),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: c.logs.isEmpty ? null : c.clearLogs,
                      icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                      label: const Text('Hapus'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Belum ada log kueri DNS.\nAktifkan VPN atau uji domain langsung di kolom atas.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _QueryLogTile(log: filtered[index]),
                ),
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueryLogTile extends StatelessWidget {
  const _QueryLogTile({required this.log});

  final DnsQueryLog log;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (badgeLabel, badgeColor) = switch (log.status) {
      QueryStatus.blocked => (
          'DIBLOKIR${log.blockCategory != null ? ' · ${log.blockCategory!.label}' : ''}',
          AppColors.dangerRed,
        ),
      QueryStatus.cached => ('CACHE', AppColors.emerald),
      QueryStatus.failed => ('GAGAL', AppColors.amber),
      QueryStatus.allowed => ('OK', AppColors.skyBlue),
    };

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    log.domain,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${log.recordType} · ${log.answer} · ${log.serverIp} · ${log.formattedTime}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badgeLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: badgeColor,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${log.latencyMs} ms',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
