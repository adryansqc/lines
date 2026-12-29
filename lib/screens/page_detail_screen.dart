import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/wp_page.dart';
import '../utils/html_utils.dart';
import '../utils/page_meta.dart';
import '../widgets/contact_card.dart';
import '../widgets/html_content.dart';

class PageDetailScreen extends StatelessWidget {
  const PageDetailScreen({super.key, required this.page});

  final WpPage page;

  Future<void> _openSource(BuildContext context) async {
    if (page.link.isEmpty) return;
    final uri = Uri.tryParse(page.link);
    if (uri == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Tidak dapat membuka situs LDII Jambi.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final meta = metaForPage(page.slug, fallbackTitle: page.title);
    final isContact = page.isContactPage;
    final cleaned = HtmlUtils.cleanContent(page.contentHtml);
    final body = cleaned.isEmpty ? page.excerpt : cleaned;

    return Scaffold(
      appBar: AppBar(title: Text(meta.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _HeaderCard(page: page, meta: meta),
          const SizedBox(height: 16),
          if (isContact)
            const ContactCard()
          else if (body.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Konten halaman ini belum tersedia.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: HtmlContent(html: body),
              ),
            ),
          if (page.link.isNotEmpty) ...[
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () => _openSource(context),
              icon: const Icon(Icons.open_in_browser_rounded, size: 18),
              label: const Text('Buka di situs LDII Jambi'),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.page, required this.meta});

  final WpPage page;
  final PageMeta meta;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gradienAwal = meta.color;
    final gradienAkhir = Color.lerp(meta.color, Colors.black, 0.3)!;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [gradienAwal, gradienAkhir],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
            ),
            child: Icon(meta.icon, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meta.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  meta.subtitle,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
                if (page.date != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Diperbarui ${_bulanSingkat(page.date!)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _bulanSingkat(DateTime date) {
    const bulan = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final local = date.toLocal();
    return '${local.day} ${bulan[local.month - 1]} ${local.year}';
  }
}
