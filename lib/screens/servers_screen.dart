import 'package:material_ui/material_ui.dart';

import '../models/dns_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class ServersScreen extends StatelessWidget {
  const ServersScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text(
          'Protokol Enkripsi',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        SegmentedButton<DnsProtocol>(
          segments: const [
            ButtonSegment(
              value: DnsProtocol.doh,
              icon: Icon(Icons.lock_rounded),
              label: Text('DoH (HTTPS · 443)'),
            ),
            ButtonSegment(
              value: DnsProtocol.dot,
              icon: Icon(Icons.security_rounded),
              label: Text('DoT (TLS · 853)'),
            ),
          ],
          selected: {c.protocol},
          onSelectionChanged: (selection) => c.setProtocol(selection.first),
        ),
        const SizedBox(height: 22),

        Text(
          'Filter Keamanan',
          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                title: const Text(
                  'Blokir Malware & Phishing',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: const Text('Cegah akses domain berbahaya'),
                value: c.filters.blockMalware,
                activeThumbColor: AppColors.primaryOrange,
                onChanged: (v) =>
                    c.updateFilters(c.filters.copyWith(blockMalware: v)),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text(
                  'Blokir Iklan & Tracker',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: const Text('Kurangi pelacakan & hemat kuota'),
                value: c.filters.blockAds,
                activeThumbColor: AppColors.primaryOrange,
                onChanged: (v) =>
                    c.updateFilters(c.filters.copyWith(blockAds: v)),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text(
                  'Blokir Konten Dewasa',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: const Text('Perlindungan ramah keluarga'),
                value: c.filters.blockAdult,
                activeThumbColor: AppColors.primaryOrange,
                onChanged: (v) =>
                    c.updateFilters(c.filters.copyWith(blockAdult: v)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Server DNS',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            TextButton.icon(
              onPressed: () => _showAddCustomServerSheet(context, c),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Tambah Custom'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...c.servers.map((server) {
          final isSelected = server.id == c.selectedServerId;
          final bench = c.benchmarks[server.id];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: isSelected
                      ? AppColors.primaryOrange
                      : theme.dividerColor.withValues(alpha: 0.35),
                  width: isSelected ? 1.8 : 1,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => c.selectServer(server.id),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      RadioGroup<String>(
                        groupValue: c.selectedServerId,
                        onChanged: (val) {
                          if (val != null) c.selectServer(val);
                        },
                        child: Radio<String>(
                          value: server.id,
                          activeColor: AppColors.primaryOrange,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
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
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryOrange
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    server.ipv4,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryOrange,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              server.description,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              server.endpointFor(c.protocol),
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
                      if (bench != null && bench.success)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            '${bench.latencyMs} ms',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: bench.latencyMs < 60
                                  ? AppColors.emerald
                                  : AppColors.amber,
                            ),
                          ),
                        ),
                      if (server.isCustom)
                        IconButton(
                          tooltip: 'Hapus server custom',
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: AppColors.dangerRed,
                          ),
                          onPressed: () => c.removeCustomServer(server.id),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 16),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Aturan Blokir Kustom',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            TextButton.icon(
              onPressed: () => _showAddRuleDialog(context, c),
              icon: const Icon(Icons.block_rounded, size: 18),
              label: const Text('Tambah Domain'),
            ),
          ],
        ),
        if (c.customBlockRules.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Belum ada domain kustom yang diblokir.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: c.customBlockRules
                .map(
                  (rule) => InputChip(
                    label: Text(rule),
                    onDeleted: () => c.removeCustomBlockRule(rule),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  void _showAddCustomServerSheet(BuildContext context, AppController c) {
    final nameCtrl = TextEditingController();
    final ipCtrl = TextEditingController();
    final dohCtrl = TextEditingController();
    final dotCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tambah Server DNS Custom',
                style: Theme.of(ctx)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Server',
                  hintText: 'Mis. NextDNS Pribadi',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: ipCtrl,
                decoration: const InputDecoration(
                  labelText: 'Alamat IPv4',
                  hintText: 'Mis. 45.90.28.0',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: dohCtrl,
                decoration: const InputDecoration(
                  labelText: 'URL DoH',
                  hintText: 'https://dns.nextdns.io/<id>',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || !v.trim().startsWith('https://'))
                    ? 'Harus diawali https://'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: dotCtrl,
                decoration: const InputDecoration(
                  labelText: 'Hostname DoT',
                  hintText: 'dns.nextdns.io',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryOrange,
                ),
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    c.addCustomServer(
                      name: nameCtrl.text,
                      ipv4: ipCtrl.text,
                      dohUrl: dohCtrl.text,
                      dotHostname: dotCtrl.text,
                    );
                    Navigator.pop(ctx);
                  }
                },
                child: const Text('Simpan Server'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddRuleDialog(BuildContext context, AppController c) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Blokir Domain Kustom'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            hintText: 'contoh-iklan.com',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryOrange,
            ),
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                c.addCustomBlockRule(ctrl.text);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Blokir'),
          ),
        ],
      ),
    );
  }
}
