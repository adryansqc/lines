import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../config/api_config.dart';
import '../theme.dart';
import '../utils/html_utils.dart';

/// Titik masuk worker WorkManager (wajib top-level + vm:entry-point).
@pragma('vm:entry-point')
void newsBackgroundCallbackDispatcher() {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  Workmanager().executeTask((taskName, inputData) async {
    if (taskName == NewsNotificationService.backgroundTaskName) {
      return NewsNotificationService.instance.checkForNewPostsInBackground();
    }
    return true;
  });
}

/// Pengecekan berita baru di latar belakang + notifikasi lokal.
class NewsNotificationService {
  NewsNotificationService._();

  static final NewsNotificationService instance = NewsNotificationService._();

  static const String backgroundTaskName = 'ldiiJambiCheckNews';
  static const Duration checkInterval = Duration(minutes: 15);

  static const String _uniqueWorkName = 'ldii-jambi-news-check';
  static const String _channelId = 'ldii_jambi_news';
  static const String _channelName = 'Berita LDII Jambi';
  static const String _channelDescription =
      'Notifikasi saat ada berita baru dari LDII Jambi';
  static const String _lastSeenKey = 'news_notif_last_seen_id';
  static const String _permissionAskedKey = 'news_notif_permission_asked';
  static const String _notificationIcon = '@drawable/ic_stat_notification';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  ValueChanged<int>? _onOpenPost;
  int? _pendingPostId;
  bool _pluginReady = false;
  bool _navigationReady = false;

  Future<void> initialize({required ValueChanged<int> onOpenPost}) async {
    _onOpenPost = onOpenPost;
    await _ensurePluginInitialized();
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      _handlePayload(launchDetails?.notificationResponse?.payload);
    }
  }

  /// Meminta izin notifikasi Android 13+ satu kali saat aplikasi pertama dibuka.
  Future<void> requestPermissionIfNeeded() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_permissionAskedKey) ?? false) return;
      await prefs.setBool(_permissionAskedKey, true);
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
    } catch (error) {
      debugPrint('Gagal meminta izin notifikasi: $error');
    }
  }

  /// Mendaftarkan pengecekan berkala ke WorkManager Android.
  Future<void> initializeBackgroundCheck() async {
    try {
      await Workmanager().initialize(newsBackgroundCallbackDispatcher);
      await Workmanager().registerPeriodicTask(
        _uniqueWorkName,
        backgroundTaskName,
        frequency: checkInterval,
        initialDelay: checkInterval,
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      );
    } catch (error) {
      debugPrint('Gagal menjadwalkan cek berita berkala: $error');
    }
  }

  /// Dipanggil setelah navigasi utama siap (HomeScreen tampil).
  void markNavigationReady() {
    _navigationReady = true;
    final pending = _pendingPostId;
    if (pending != null) {
      _pendingPostId = null;
      _onOpenPost?.call(pending);
    }
  }

  /// Tandai berita yang sudah terlihat di aplikasi agar tidak dinotifikasi ulang.
  Future<void> markLatestAsSeen(Iterable<int> postIds) async {
    int? latest;
    for (final id in postIds) {
      if (id <= 0) continue;
      latest = latest == null ? id : math.max(latest, id);
    }
    if (latest == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getInt(_lastSeenKey);
      if (stored == null || latest > stored) {
        await prefs.setInt(_lastSeenKey, latest);
      }
    } catch (error) {
      debugPrint('Gagal menyimpan status berita terakhir: $error');
    }
  }

  /// Dijalankan di background isolate oleh WorkManager.
  Future<bool> checkForNewPostsInBackground() async {
    try {
      await _ensurePluginInitialized();
      final prefs = await SharedPreferences.getInstance();
      final lastSeen = prefs.getInt(_lastSeenKey);
      final items = await _fetchLatestPosts();
      if (items.isEmpty) return true;

      final latestId = items
          .map((item) => item.id)
          .reduce((a, b) => math.max(a, b));

      if (lastSeen == null) {
        // Pemasangan baru: jadikan berita terbaru sebagai patokan awal.
        await prefs.setInt(_lastSeenKey, latestId);
        return true;
      }
      if (latestId <= lastSeen) return true;

      final fresh = items.where((item) => item.id > lastSeen).toList();
      for (final item in fresh.take(3)) {
        await _showPostNotification(item);
      }
      await prefs.setInt(_lastSeenKey, latestId);
      return true;
    } catch (error) {
      debugPrint('Cek berita latar belakang gagal: $error');
      return false;
    }
  }

  Future<void> _ensurePluginInitialized() async {
    if (_pluginReady) return;
    _pluginReady = true;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_notificationIcon),
      ),
      onDidReceiveNotificationResponse: (response) {
        _handlePayload(response.payload);
      },
    );
  }

  void _handlePayload(String? payload) {
    final postId = int.tryParse(payload ?? '');
    if (postId == null || postId <= 0) return;
    if (_navigationReady && _onOpenPost != null) {
      _onOpenPost!(postId);
    } else {
      _pendingPostId = postId;
    }
  }

  Future<List<_NewsItem>> _fetchLatestPosts() async {
    final uri = ApiConfig.endpoint(ApiConfig.postsPath, const {
      'page': '1',
      'per_page': '5',
      'orderby': 'date',
      'order': 'desc',
      '_fields': 'id,date,title,excerpt',
    });
    final response = await http
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(ApiConfig.timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Server membalas ${response.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) return const [];
    final items = <_NewsItem>[];
    for (final raw in decoded) {
      if (raw is! Map) continue;
      final id = raw['id'];
      if (id is! int || id <= 0) continue;
      final title = HtmlUtils.truncate(
        HtmlUtils.stripHtml(_rendered(raw['title'])),
        100,
      );
      if (title.isEmpty) continue;
      final excerpt = HtmlUtils.truncate(
        HtmlUtils.stripHtml(_rendered(raw['excerpt'])),
        180,
      );
      items.add(_NewsItem(id: id, title: title, excerpt: excerpt));
    }
    return items;
  }

  String _rendered(dynamic field) {
    if (field is Map && field['rendered'] != null) {
      return field['rendered'].toString();
    }
    return field?.toString() ?? '';
  }

  Future<void> _showPostNotification(_NewsItem item) async {
    final body = item.excerpt.isNotEmpty
        ? item.excerpt
        : 'Buka aplikasi untuk membaca berita selengkapnya.';
    await _plugin.show(
      id: item.id,
      title: item.title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          color: AppColors.primary,
          ticker: item.title,
          styleInformation: BigTextStyleInformation(
            body,
            contentTitle: item.title,
          ),
        ),
      ),
      payload: '${item.id}',
    );
  }
}

class _NewsItem {
  const _NewsItem({
    required this.id,
    required this.title,
    required this.excerpt,
  });

  final int id;
  final String title;
  final String excerpt;
}
