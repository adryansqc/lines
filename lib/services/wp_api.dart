import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../models/wp_category.dart';
import '../models/wp_comment.dart';
import '../models/wp_page.dart';
import '../models/wp_post.dart';
import '../models/wp_site_media.dart';
import '../utils/parse_utils.dart';

class WpApiException implements Exception {
  const WpApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Hasil satu halaman daftar berita (untuk pagination).
class PostsPage {
  const PostsPage({
    required this.posts,
    required this.page,
    required this.totalPages,
    this.fromCache = false,
  });

  final List<WpPost> posts;
  final int page;
  final int totalPages;
  final bool fromCache;

  bool get hasMore => page < totalPages;
}

/// Satu-satunya pintu akses API WordPress LDII Jambi.
///
/// Semua URL, request HTTP, pemetaan error, dan cache offline ada di sini.
/// UI cukup memanggil `WpApi.instance.fetchPages()` / `fetchPosts()`.
class WpApi {
  WpApi._();

  static final WpApi instance = WpApi._();

  final http.Client _client = http.Client();

  static const String _pagesCacheKey = 'wp_cache_pages_v1';
  static const String _postsCachePrefix = 'wp_cache_posts_v1';
  static const String _categoriesCacheKey = 'wp_cache_categories_v1';
  static const String _siteMediaCacheKey = 'wp_cache_site_media_v1';

  /// Data segar di memori (mis. hasil pemanasan Splash) dipakai ulang sebentar
  /// agar layar tidak meminta jaringan dua kali untuk data yang sama.
  static const Duration _memoryCacheTtl = Duration(seconds: 30);
  final Map<String, _MemoryCacheEntry> _memoryCache = {};

  // ============================ PUBLIC API ============================

  Future<List<WpPage>> fetchPages({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final memory = _readMemory<List<WpPage>>(_pagesCacheKey);
      if (memory != null) return memory;
    }
    final cached = await _readCache(_pagesCacheKey);

    try {
      final data = await _getJson(
        ApiConfig.endpoint(ApiConfig.pagesPath, const {
          'per_page': '${ApiConfig.pagesPerPage}',
          '_embed': '1',
        }),
      );
      if (data is! List) {
        throw const WpApiException('Format data halaman tidak dikenali.');
      }
      final pages = data
          .whereType<Map>()
          .map((item) => WpPage.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      await _writeCache(_pagesCacheKey, jsonEncode(data));
      _writeMemory(_pagesCacheKey, pages);
      return pages;
    } catch (error) {
      final fallback = _parsePagesCache(cached);
      if (fallback != null) return fallback;
      throw _toApiException(error);
    }
  }

  Future<PostsPage> fetchPosts({
    int page = 1,
    int perPage = ApiConfig.postsPerPage,
    int? categoryId,
    String search = '',
    bool forceRefresh = false,
  }) async {
    final keyword = search.trim();
    final searchKey = keyword.isEmpty
        ? 'all'
        : Uri.encodeComponent(keyword.toLowerCase());
    final cacheKey =
        '${_postsCachePrefix}_${categoryId ?? 'all'}_${searchKey}_${page}_$perPage';
    if (!forceRefresh) {
      final memory = _readMemory<PostsPage>(cacheKey);
      if (memory != null) return memory;
    }
    final cached = await _readCache(cacheKey);

    try {
      final response = await _getResponse(
        ApiConfig.endpoint(ApiConfig.postsPath, {
          'page': '$page',
          'per_page': '$perPage',
          '_embed': '1',
          if (categoryId != null) 'categories': '$categoryId',
          if (keyword.isNotEmpty) 'search': keyword,
        }),
      );
      final decoded = _decodeJson(response);
      if (decoded is! List) {
        throw const WpApiException('Format data berita tidak dikenali.');
      }
      final posts = decoded
          .whereType<Map>()
          .map((item) => WpPost.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      final headerTotal =
          int.tryParse(response.headers['x-wp-totalpages'] ?? '') ?? page;
      final totalPages = headerTotal < page ? page : headerTotal;
      await _writeCache(
        cacheKey,
        jsonEncode({'posts': decoded, 'totalPages': totalPages}),
      );
      final result = PostsPage(
        posts: posts,
        page: page,
        totalPages: totalPages,
      );
      _writeMemory(cacheKey, result);
      return result;
    } catch (error) {
      final fallback = _parsePostsCache(cached, page);
      if (fallback != null) return fallback;
      throw _toApiException(error);
    }
  }

  Future<List<WpCategory>> fetchCategories({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final memory = _readMemory<List<WpCategory>>(_categoriesCacheKey);
      if (memory != null) return memory;
    }
    final cached = await _readCache(_categoriesCacheKey);

    try {
      final data = await _getJson(
        ApiConfig.endpoint(ApiConfig.categoriesPath, const {
          'per_page': '100',
          'orderby': 'count',
          'order': 'desc',
          'hide_empty': 'true',
        }),
      );
      if (data is! List) {
        throw const WpApiException('Format data kategori tidak dikenali.');
      }
      final categories =
          data
              .whereType<Map>()
              .map(
                (item) => WpCategory.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
            ..sort((a, b) => b.count.compareTo(a.count));
      await _writeCache(_categoriesCacheKey, jsonEncode(data));
      _writeMemory(_categoriesCacheKey, categories);
      return categories;
    } catch (error) {
      final fallback = _parseCategoriesCache(cached);
      if (fallback != null) return fallback;
      throw _toApiException(error);
    }
  }

  /// Logo situs (site icon) dan foto LDII dari media library WordPress.
  Future<WpSiteMedia> fetchSiteMedia({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final memory = _readMemory<WpSiteMedia>(_siteMediaCacheKey);
      if (memory != null) return memory;
    }
    final cached = await _readCache(_siteMediaCacheKey);

    final results = await Future.wait<dynamic>([
      _tryGetJson(Uri.parse(ApiConfig.rootUrl)),
      _tryGetJson(
        ApiConfig.endpoint(ApiConfig.mediaPath, const {
          'search': ApiConfig.homePhotoSearch,
          'per_page': '10',
          'orderby': 'date',
          'order': 'desc',
          '_fields': 'id,source_url,mime_type,title,media_details',
        }),
      ),
    ]);

    var logoUrl = '';
    final root = results[0];
    if (root is Map) {
      logoUrl = asString(root['site_icon_url']);
      if (logoUrl.isEmpty) logoUrl = asString(root['icon']);
    }

    var photoUrl = '';
    final media = results[1];
    if (media is List) {
      for (final item in media.whereType<Map>()) {
        final url = asString(item['source_url']);
        final mime = asString(item['mime_type']);
        final isImage = mime.isEmpty || mime.startsWith('image/');
        if (url.isNotEmpty && isImage) {
          photoUrl = url;
          break;
        }
      }
    }

    if (logoUrl.isEmpty && photoUrl.isEmpty) {
      final fallback = _parseSiteMediaCache(cached);
      if (fallback != null) return fallback;
      return const WpSiteMedia(logoUrl: '', photoUrl: '');
    }

    final siteMedia = WpSiteMedia(logoUrl: logoUrl, photoUrl: photoUrl);
    await _writeCache(_siteMediaCacheKey, jsonEncode(siteMedia.toJson()));
    _writeMemory(_siteMediaCacheKey, siteMedia);
    return siteMedia;
  }

  /// Komentar berita yang sudah disetujui, diurutkan dari yang terlama.
  Future<List<WpComment>> fetchComments(int postId) async {
    try {
      final data = await _getJson(
        ApiConfig.endpoint(ApiConfig.commentsPath, {
          'post': '$postId',
          'per_page': '100',
          'orderby': 'date',
          'order': 'asc',
          '_fields':
              'id,post,parent,author_name,date,content,author_avatar_urls',
        }),
      );
      if (data is! List) {
        throw const WpApiException('Format data komentar tidak dikenali.');
      }
      return data
          .whereType<Map>()
          .map((item) => WpComment.fromJson(Map<String, dynamic>.from(item)))
          .where((comment) => comment.content.trim().isNotEmpty)
          .toList();
    } catch (error) {
      throw _toApiException(error);
    }
  }

  Future<WpPost> fetchPost(int id) async {
    try {
      final data = await _getJson(
        ApiConfig.endpoint('${ApiConfig.postsPath}/$id', const {'_embed': '1'}),
      );
      if (data is! Map) {
        throw const WpApiException('Format detail berita tidak dikenali.');
      }
      return WpPost.fromJson(Map<String, dynamic>.from(data));
    } catch (error) {
      throw _toApiException(error);
    }
  }

  Future<void> clearCache() async {
    _memoryCache.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs
          .getKeys()
          .where(
            (key) =>
                key == _pagesCacheKey ||
                key == _categoriesCacheKey ||
                key == _siteMediaCacheKey ||
                key.startsWith(_postsCachePrefix),
          )
          .toList();
      for (final key in keys) {
        await prefs.remove(key);
      }
    } catch (_) {
      // Cache gagal dihapus bukan kesalahan fatal.
    }
  }

  // ============================ HTTP INTERNAL ============================

  Future<http.Response> _getResponse(Uri uri) async {
    final response = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(ApiConfig.timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw WpApiException(_statusMessage(response.statusCode));
    }
    return response;
  }

  Future<dynamic> _tryGetJson(Uri uri) async {
    try {
      return await _getJson(uri);
    } catch (_) {
      return null;
    }
  }

  Future<dynamic> _getJson(Uri uri) async {
    final response = await _getResponse(uri);
    return _decodeJson(response);
  }

  dynamic _decodeJson(http.Response response) {
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const WpApiException('Respons server tidak valid.');
    }
  }

  String _statusMessage(int statusCode) {
    if (statusCode == 404) {
      return 'Data yang diminta tidak ditemukan.';
    }
    if (statusCode >= 500) {
      return 'Server LDII Jambi sedang mengalami gangguan. Coba lagi nanti.';
    }
    return 'Server membalas dengan kode $statusCode.';
  }

  WpApiException _toApiException(Object error) {
    if (error is WpApiException) return error;
    if (error is TimeoutException) {
      return const WpApiException(
        'Koneksi terlalu lama. Periksa jaringan Anda lalu coba lagi.',
      );
    }
    if (error is SocketException) {
      return const WpApiException(
        'Tidak ada koneksi internet. Pastikan Anda terhubung lalu coba lagi.',
      );
    }
    if (error is http.ClientException) {
      return const WpApiException(
        'Tidak dapat terhubung ke server LDII Jambi. Coba lagi.',
      );
    }
    return const WpApiException(
      'Terjadi kesalahan saat memuat data. Silakan coba lagi.',
    );
  }

  // ============================ CACHE INTERNAL ============================

  T? _readMemory<T>(String key) {
    final entry = _memoryCache[key];
    if (entry == null) return null;
    if (DateTime.now().difference(entry.storedAt) > _memoryCacheTtl) {
      _memoryCache.remove(key);
      return null;
    }
    final data = entry.data;
    if (data is T) return data as T;
    return null;
  }

  void _writeMemory(String key, Object data) {
    _memoryCache[key] = _MemoryCacheEntry(data, DateTime.now());
  }

  Future<String?> _readCache(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(String key, String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (_) {
      // Cache bersifat opsional; kegagalan menyimpan tidak menggagalkan request.
    }
  }

  List<WpPage>? _parsePagesCache(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map>()
          .map((item) => WpPage.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  List<WpCategory>? _parseCategoriesCache(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map>()
          .map((item) => WpCategory.fromJson(Map<String, dynamic>.from(item)))
          .toList()
        ..sort((a, b) => b.count.compareTo(a.count));
    } catch (_) {
      return null;
    }
  }

  WpSiteMedia? _parseSiteMediaCache(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return WpSiteMedia.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  PostsPage? _parsePostsCache(String? raw, int page) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final rawPosts = decoded['posts'];
      if (rawPosts is! List) return null;
      final posts = rawPosts
          .whereType<Map>()
          .map((item) => WpPost.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      final totalPages = _safeInt(decoded['totalPages'], page);
      return PostsPage(
        posts: posts,
        page: page,
        totalPages: totalPages < page ? page : totalPages,
        fromCache: true,
      );
    } catch (_) {
      return null;
    }
  }

  int _safeInt(dynamic value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return fallback;
  }
}

class _MemoryCacheEntry {
  const _MemoryCacheEntry(this.data, this.storedAt);

  final Object data;
  final DateTime storedAt;
}
