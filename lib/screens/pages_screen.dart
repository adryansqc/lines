import 'package:flutter/material.dart';

import '../models/wp_page.dart';
import '../services/wp_api.dart';
import '../utils/html_utils.dart';
import '../utils/page_meta.dart';
import '../widgets/state_views.dart';
import 'page_detail_screen.dart';

class PagesScreen extends StatefulWidget {
  const PagesScreen({super.key});

  @override
  State<PagesScreen> createState() => _PagesScreenState();
}

class _PagesScreenState extends State<PagesScreen> {
  List<WpPage> _pages = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({
    bool forceRefresh = false,
    bool showLoading = false,
  }) async {
    if (showLoading) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final result = await WpApi.instance.fetchPages(
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _pages = visiblePages(result);
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      final message = error is WpApiException
          ? error.message
          : 'Gagal memuat halaman. Silakan coba lagi.';
      if (_pages.isEmpty) {
        setState(() {
          _loading = false;
          _error = message;
        });
      } else {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Halaman')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading && _pages.isEmpty) {
      return const PageListSkeleton();
    }
    if (_error != null && _pages.isEmpty) {
      return ErrorView(
        message: _error!,
        onRetry: () => _load(showLoading: true),
      );
    }
    if (_pages.isEmpty) {
      return const EmptyView(
        message: 'Belum ada halaman yang tersedia.',
        icon: Icons.menu_book_rounded,
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(forceRefresh: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        itemCount: _pages.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _PageTile(page: _pages[index]),
      ),
    );
  }
}

class _PageTile extends StatelessWidget {
  const _PageTile({required this.page});

  final WpPage page;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final meta = metaForPage(page.slug, fallbackTitle: page.title);
    final deskripsi = page.excerpt.isNotEmpty
        ? HtmlUtils.truncate(page.excerpt, 80)
        : meta.subtitle;

    return Card(
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => PageDetailScreen(page: page)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: meta.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(meta.icon, color: meta.color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meta.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      deskripsi,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
