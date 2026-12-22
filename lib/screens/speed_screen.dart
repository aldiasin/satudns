import 'package:material_ui/material_ui.dart';

import '../models/dns_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class SpeedScreen extends StatelessWidget {
  const SpeedScreen({
    super.key,
    required this.controller,
    required this.onUseFastest,
  });

  final AppController controller;
  final VoidCallback onUseFastest;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final theme = Theme.of(context);
    final fastestId = c.fastestServerId;
    final fastestServer = fastestId == null
        ? null
        : c.servers.where((s) => s.id == fastestId).firstOrNull;
    final fastestMs =
        fastestId == null ? null : c.benchmarks[fastestId]?.latencyMs;

    final sortedServers = List<DnsServer>.from(c.servers)
      ..sort((a, b) {
        final ra = c.benchmarks[a.id];
        final rb = c.benchmarks[b.id];
        final va = (ra != null && ra.success) ? ra.latencyMs : 999999;
        final vb = (rb != null && rb.success) ? rb.latencyMs : 999999;
        return va.compareTo(vb);
      });

    final maxLatency = c.benchmarks.values
        .where((b) => b.success)
        .fold<int>(100, (prev, b) => b.latencyMs > prev ? b.latencyMs : prev);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Icon(
                  Icons.speed_rounded,
                  size: 40,
                  color: fastestServer != null
                      ? AppColors.emerald
                      : AppColors.primaryOrange,
                ),
                const SizedBox(height: 10),
                Text(
                  fastestServer != null
                      ? 'Tercepat: ${fastestServer.name} ($fastestMs ms)'
                      : 'Ukur Latensi Server ${c.protocol.shortLabel}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Mengirim kueri biner RFC 1035 nyata ke setiap endpoint ${c.protocol.fullLabel}.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryOrange,
                      ),
                      onPressed: c.isBenchmarking ? null : c.runBenchmark,
                      icon: c.isBenchmarking
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.play_arrow_rounded),
                      label: Text(
                        c.isBenchmarking ? 'Mengukur...' : 'Jalankan Tes',
                      ),
                    ),
                    if (fastestServer != null)
                      OutlinedButton.icon(
                        onPressed: () {
                          c.selectServer(fastestServer.id);
                          onUseFastest();
                        },
                        icon: const Icon(
                          Icons.check_circle_outline_rounded,
                          color: AppColors.emerald,
                        ),
                        label: const Text('Gunakan Tercepat'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        ...sortedServers.map((server) {
          final result = c.benchmarks[server.id];
          final isFastest = result != null &&
              result.success &&
              server.id == fastestId;
          final ratio = (result != null && result.success)
              ? (result.latencyMs / maxLatency).clamp(0.06, 1.0)
              : 0.0;
          final barColor = result == null
              ? Colors.grey
              : (!result.success
                  ? AppColors.dangerRed
                  : (result.latencyMs < 60
                      ? AppColors.emerald
                      : (result.latencyMs < 130
                          ? AppColors.primaryOrange
                          : AppColors.dangerRed)));

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: isFastest
                      ? AppColors.emerald
                      : theme.dividerColor.withValues(alpha: 0.35),
                  width: isFastest ? 1.8 : 1,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  server.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (isFastest) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.emerald
                                        .withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'TERCEPAT',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.emerald,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Text(
                          result == null
                              ? '--'
                              : (result.success
                                  ? '${result.latencyMs} ms'
                                  : 'Gagal'),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: result != null && !result.success
                                ? AppColors.dangerRed
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 8,
                        backgroundColor:
                            theme.dividerColor.withValues(alpha: 0.2),
                        color: barColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${server.ipv4} · ${server.endpointFor(c.protocol)}',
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
            ),
          );
        }),
      ],
    );
  }
}
