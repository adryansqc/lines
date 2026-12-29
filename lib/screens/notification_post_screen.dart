import 'package:flutter/material.dart';

import '../models/wp_post.dart';
import '../services/wp_api.dart';
import '../widgets/state_views.dart';
import 'post_detail_screen.dart';

/// Memuat satu berita dari ID notifikasi lalu menampilkan detailnya.
class NotificationPostScreen extends StatefulWidget {
  const NotificationPostScreen({super.key, required this.postId});

  final int postId;

  @override
  State<NotificationPostScreen> createState() => _NotificationPostScreenState();
}

class _NotificationPostScreenState extends State<NotificationPostScreen> {
  WpPost? _post;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() => _error = null);
    }
    try {
      final post = await WpApi.instance.fetchPost(widget.postId);
      if (!mounted) return;
      setState(() => _post = post);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is WpApiException
            ? error.message
            : 'Gagal memuat berita. Silakan coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = _post;
    if (post != null) {
      return PostDetailScreen(post: post);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Berita')),
      body: _error != null
          ? ErrorView(
              message: _error!,
              onRetry: () {
                setState(() {
                  _post = null;
                  _error = null;
                });
                _load();
              },
            )
          : const LoadingView(label: 'Memuat berita…'),
    );
  }
}
