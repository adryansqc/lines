import 'dart:async';

import 'package:flutter/material.dart';

import '../models/wp_category.dart';
import '../models/wp_post.dart';
import '../services/news_notification_service.dart';
import '../services/wp_api.dart';
import '../widgets/news_widgets.dart';
import '../widgets/state_views.dart';
import 'post_detail_screen.dart';

class PostsScreen extends StatefulWidget {
  const PostsScreen({super.key});

  @override
  State<PostsScreen> createState() => _PostsScreenState();
}

class _PostsScreenState extends State<PostsScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final List<WpPost> _posts = [];
  List<WpCategory> _categories = const [];

  Timer? _searchDebounce;
  String _query = '';
  int? _selectedCategoryId;
  int _page = 0;
  int _totalPages = 1;
  bool _initialLoading = true;
  bool _loadingMore = false;
  String? _error;
  int _requestToken = 0;

  bool get _hasMore => _page < _totalPages;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadCategories();
    _loadFirst(showLoading: false);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 320) {
      _loadMore();
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _loadCategories() async {
    try {
      final categories = await WpApi.instance.fetchCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories
            .where((category) => category.isFilterable)
            .toList();
      });
    } catch (_) {
      // Bar kategori opsional; daftar berita tetap bisa digunakan.
    }
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 450),
      () => _applySearch(value),
    );
  }

  void _applySearch(String raw) {
    _searchDebounce?.cancel();
    final keyword = raw.trim();
    if (keyword == _query) return;
    _requestToken++;
    setState(() {
      _query = keyword;
      _posts.clear();
      _page = 0;
      _totalPages = 1;
      _error = null;
      _initialLoading = true;
      _loadingMore = false;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    _loadFirst(showLoading: false);
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    _applySearch('');
  }

  void _selectCategory(int? categoryId) {
    if (_selectedCategoryId == categoryId) return;
    _requestToken++;
    setState(() {
      _selectedCategoryId = categoryId;
      _posts.clear();
      _page = 0;
      _totalPages = 1;
      _error = null;
      _initialLoading = true;
      _loadingMore = false;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    _loadFirst(showLoading: false);
  }

  Future<void> _loadFirst({
    bool showLoading = true,
    bool forceRefresh = false,
  }) async {
    final token = ++_requestToken;
    final categoryId = _selectedCategoryId;
    final search = _query;
    if (showLoading) {
      setState(() {
        _initialLoading = true;
        _error = null;
      });
    }
    try {
      final result = await WpApi.instance.fetchPosts(
        page: 1,
        categoryId: categoryId,
        search: search,
        forceRefresh: forceRefresh,
      );
      if (!mounted || token != _requestToken) return;
      unawaited(
        NewsNotificationService.instance.markLatestAsSeen(
          result.posts.map((post) => post.id),
        ),
      );
      setState(() {
        _posts
          ..clear()
          ..addAll(result.posts);
        _page = result.page;
        _totalPages = result.totalPages;
        _initialLoading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || token != _requestToken) return;
      final message = error is WpApiException
          ? error.message
          : 'Gagal memuat berita. Silakan coba lagi.';
      if (_posts.isEmpty) {
        setState(() {
          _initialLoading = false;
          _error = message;
        });
      } else {
        setState(() => _initialLoading = false);
        _showSnack(message);
      }
    }
  }

  Future<void> _refresh() async {
    final token = ++_requestToken;
    final categoryId = _selectedCategoryId;
    final search = _query;
    try {
      final result = await WpApi.instance.fetchPosts(
        page: 1,
        categoryId: categoryId,
        search: search,
        forceRefresh: true,
      );
      if (!mounted || token != _requestToken) return;
      unawaited(
        NewsNotificationService.instance.markLatestAsSeen(
          result.posts.map((post) => post.id),
        ),
      );
      setState(() {
        _posts
          ..clear()
          ..addAll(result.posts);
        _page = result.page;
        _totalPages = result.totalPages;
        _error = null;
      });
    } catch (error) {
      if (!mounted || token != _requestToken) return;
      final message = error is WpApiException
          ? error.message
          : 'Gagal memuat berita.';
      _showSnack(message);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _initialLoading || !_hasMore) return;
    final token = _requestToken;
    final categoryId = _selectedCategoryId;
    final search = _query;
    setState(() => _loadingMore = true);
    try {
      final result = await WpApi.instance.fetchPosts(
        page: _page + 1,
        categoryId: categoryId,
        search: search,
      );
      if (!mounted || token != _requestToken) return;
      setState(() {
        final existingIds = _posts.map((post) => post.id).toSet();
        _posts.addAll(
          result.posts.where((post) => !existingIds.contains(post.id)),
        );
        _page = result.page;
        _totalPages = result.totalPages;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || token != _requestToken) return;
      setState(() => _loadingMore = false);
      final message = error is WpApiException
          ? error.message
          : 'Gagal memuat berita berikutnya.';
      _showSnack(message);
    }
  }

  String? get _selectedCategoryName {
    for (final category in _categories) {
      if (category.id == _selectedCategoryId) return category.displayName;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Berita LDII Jambi'),
        actions: [
          if (_posts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_posts.length} berita',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          _buildSearchField(theme),
          if (_categories.isNotEmpty)
            _CategoryBar(
              categories: _categories,
              selectedId: _selectedCategoryId,
              onSelected: _selectCategory,
            ),
          Expanded(child: _buildBody(theme)),
        ],
      ),
    );
  }

  Widget _buildSearchField(ThemeData theme) {
    final scheme = theme.colorScheme;
    final hasText = _searchController.text.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      child: TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        onSubmitted: _applySearch,
        textInputAction: TextInputAction.search,
        style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13.5),
        decoration: InputDecoration(
          hintText: 'Cari berita...',
          hintStyle: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
            fontSize: 13.5,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 20,
            color: scheme.onSurfaceVariant,
          ),
          suffixIcon: hasText
              ? IconButton(
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.close_rounded, size: 19),
                  tooltip: 'Hapus pencarian',
                  visualDensity: VisualDensity.compact,
                )
              : null,
          filled: true,
          fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 11,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: scheme.primary, width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_initialLoading && _posts.isEmpty) {
      return const NewsListSkeleton();
    }
    if (_error != null && _posts.isEmpty) {
      return ErrorView(
        message: _error!,
        onRetry: () => _loadFirst(showLoading: true),
      );
    }
    if (_posts.isEmpty) {
      final categoryName = _selectedCategoryName;
      final message = _query.isNotEmpty
          ? 'Tidak ada berita yang cocok dengan "$_query".'
          : categoryName == null
          ? 'Belum ada berita yang bisa ditampilkan.'
          : 'Belum ada berita untuk kategori $categoryName.';
      return RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            EmptyView(
              message: message,
              icon: _query.isNotEmpty
                  ? Icons.search_off_rounded
                  : Icons.newspaper_rounded,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        itemCount: _posts.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index == _posts.length) return _buildFooter(theme);
          final post = _posts[index];
          final heroTag = 'posts-post-${post.id}';
          return NewsCard(
            post: post,
            heroTag: heroTag,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PostDetailScreen(post: post, heroTag: heroTag),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFooter(ThemeData theme) {
    if (_loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    if (_hasMore) return const SizedBox(height: 8);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Text(
          'Semua berita sudah ditampilkan',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  final List<WpCategory> categories;
  final int? selectedId;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        itemCount: categories.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _CategoryChip(
              label: 'Semua',
              icon: Icons.grid_view_rounded,
              selected: selectedId == null,
              onTap: () => onSelected(null),
            );
          }
          final category = categories[index - 1];
          return _CategoryChip(
            label: category.displayName,
            selected: selectedId == category.id,
            onTap: () => onSelected(category.id),
          );
        },
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = selected ? scheme.onPrimary : scheme.onSurfaceVariant;

    return Material(
      color: selected
          ? scheme.primary
          : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? scheme.primary
              : scheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: foreground),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: foreground,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
