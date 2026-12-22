import 'package:material_ui/material_ui.dart';

import '../models/dns_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final state = c.connectionState;
    final isConnected = state == VpnConnectionState.connected;
    if (isConnected && !_pulseController.isAnimating) {
      _pulseController.repeat();
    } else if (!isConnected && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.reset();
    }
    final isBusy = state == VpnConnectionState.connecting ||
        state == VpnConnectionState.disconnecting;
    final theme = Theme.of(context);
    final server = c.selectedServer;
    final bench = c.benchmarks[server.id];
    final latencyLabel = bench != null && bench.success
        ? '${bench.latencyMs} ms'
        : (c.averageLatencyMs != null ? '${c.averageLatencyMs} ms' : '-- ms');

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight - 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Brand mark
                  Column(
                    children: [
                      const SizedBox(height: 12),
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [
                            AppColors.primaryOrange,
                            Color(0xFFFF9F4A),
                          ],
                        ).createShader(bounds),
                        child: Text(
                          server.ipv4,
                          style: const TextStyle(
                            fontSize: 50,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -2,
                            color: Colors.white,
                            height: 1.0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'DNS Pribadi, Cepat & Terenkripsi',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),

                  // Mega Toggle
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      children: [
                        _MegaToggleSwitch(
                          connectionState: state,
                          pulseAnimation: _pulseController,
                          onTap: c.toggleConnection,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          switch (state) {
                            VpnConnectionState.connected => 'Terhubung',
                            VpnConnectionState.connecting => 'Menghubungkan...',
                            VpnConnectionState.disconnecting => 'Memutuskan...',
                            VpnConnectionState.error => 'Gagal Terhubung',
                            VpnConnectionState.disconnected => 'Tidak Terhubung',
                          },
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: isConnected
                                ? AppColors.primaryOrange
                                : (state == VpnConnectionState.error
                                    ? AppColors.dangerRed
                                    : null),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isConnected
                              ? 'Kueri DNS Anda dienkripsi dengan ${c.protocol.fullLabel}.'
                              : (isBusy
                                  ? 'Menyiapkan antarmuka VPN lokal...'
                                  : 'Ketuk sakelar untuk mengaktifkan perlindungan DNS.'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (c.statusMessage != null && !isBusy) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: (isConnected
                                      ? AppColors.emerald
                                      : AppColors.primaryOrange)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              c.statusMessage!,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isConnected
                                    ? AppColors.emerald
                                    : AppColors.primaryOrange,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Bottom status cards
                  Column(
                    children: [
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: (isConnected
                                          ? AppColors.primaryOrange
                                          : theme.colorScheme.onSurface)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  isConnected
                                      ? Icons.verified_user_rounded
                                      : Icons.shield_outlined,
                                  color: isConnected
                                      ? AppColors.primaryOrange
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      server.name,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${c.protocol.shortLabel} · ${server.dotHostname}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                latencyLabel,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: isConnected ? AppColors.emerald : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _MiniStatCard(
                              label: 'Kueri',
                              value: '${c.totalQueries}',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MiniStatCard(
                              label: 'Diblokir',
                              value: '${c.blockedQueries}',
                              valueColor: AppColors.dangerRed,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MiniStatCard(
                              label: 'Durasi',
                              value: c.formattedDuration,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Text(
                                'Filter Aktif',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Wrap(
                                  alignment: WrapAlignment.end,
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    if (c.filters.blockMalware)
                                      const _FilterPill(
                                        label: 'Malware',
                                        color: AppColors.emerald,
                                      ),
                                    if (c.filters.blockAds)
                                      const _FilterPill(
                                        label: 'Iklan',
                                        color: AppColors.primaryOrange,
                                      ),
                                    if (c.filters.blockAdult)
                                      const _FilterPill(
                                        label: 'Dewasa',
                                        color: AppColors.violet,
                                      ),
                                    if (!c.filters.blockMalware &&
                                        !c.filters.blockAds &&
                                        !c.filters.blockAdult)
                                      Text(
                                        'Tidak ada',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MegaToggleSwitch extends StatelessWidget {
  const _MegaToggleSwitch({
    required this.connectionState,
    required this.pulseAnimation,
    required this.onTap,
  });

  final VpnConnectionState connectionState;
  final AnimationController pulseAnimation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isConnected = connectionState == VpnConnectionState.connected;
    final isBusy = connectionState == VpnConnectionState.connecting ||
        connectionState == VpnConnectionState.disconnecting;
    final theme = Theme.of(context);

    final alignment = isConnected
        ? Alignment.centerRight
        : (isBusy ? Alignment.center : Alignment.centerLeft);

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 240,
        height: 120,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (isConnected)
              AnimatedBuilder(
                animation: pulseAnimation,
                builder: (context, _) {
                  final scale = 1.0 + (pulseAnimation.value * 0.25);
                  final opacity = (1.0 - pulseAnimation.value) * 0.45;
                  return Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 204,
                      height: 102,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppColors.primaryOrange
                              .withValues(alpha: opacity),
                          width: 3,
                        ),
                      ),
                    ),
                  );
                },
              ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              width: 204,
              height: 102,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: isConnected
                    ? const LinearGradient(
                        colors: [
                          AppColors.primaryOrange,
                          AppColors.primaryOrangeBright,
                        ],
                      )
                    : null,
                color: isConnected ? null : theme.colorScheme.surface,
                border: Border.all(
                  color: isConnected
                      ? AppColors.primaryOrange
                      : theme.dividerColor.withValues(alpha: 0.4),
                  width: 2,
                ),
                boxShadow: isConnected
                    ? [
                        BoxShadow(
                          color: AppColors.primaryOrange.withValues(alpha: 0.4),
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ]
                    : null,
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutBack,
                alignment: alignment,
                child: Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isConnected
                        ? Colors.white
                        : theme.colorScheme.onSurface.withValues(alpha: 0.12),
                  ),
                  child: isBusy
                      ? const Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: AppColors.primaryOrange,
                          ),
                        )
                      : Icon(
                          Icons.power_settings_new_rounded,
                          size: 36,
                          color: isConnected
                              ? AppColors.primaryOrange
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  const _MiniStatCard({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: valueColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
