import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/wp_post.dart';
import '../services/tts_service.dart';
import '../utils/formatters.dart';
import '../utils/html_utils.dart';
import '../utils/share_utils.dart';
import '../utils/speech_utils.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/html_content.dart';
import '../widgets/news_widgets.dart';

class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({
    super.key,
    required this.post,
    this.heroTag,
    this.ttsService,
    this.commentsLoader,
  });

  final WpPost post;

  /// Tag Hero yang sama dengan kartu asal (opsional).
  final String? heroTag;

  /// Layanan TTS yang dapat diinjeksi (mis. fake saat pengujian).
  final TtsService? ttsService;

  /// Pemuat komentar yang dapat diinjeksi untuk pengujian.
  final CommentsLoader? commentsLoader;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen>
    with WidgetsBindingObserver {
  late final TtsService _tts;
  bool _isSpeaking = false;
  int _speechSession = 0;

  WpPost get post => widget.post;
  String? get heroTag => widget.heroTag;

  @override
  void initState() {
    super.initState();
    _tts = widget.ttsService ?? TtsService();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Bacaan tetap berjalan saat layar mati atau aplikasi di background.
    // Hanya hentikan ketika aplikasi benar-benar ditutup.
    if (state == AppLifecycleState.detached && _isSpeaking) {
      unawaited(_stopSpeech());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _speechSession++;
    unawaited(_tts.stop());
    unawaited(_tts.dispose());
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _stopSpeech() async {
    _speechSession++;
    if (mounted && _isSpeaking) {
      setState(() => _isSpeaking = false);
    }
    await _tts.stop();
  }

  Future<void> _toggleSpeech() async {
    if (_isSpeaking) {
      await _stopSpeech();
      return;
    }
    final text = buildPostSpeechText(post);
    if (text.isEmpty) {
      _showSnack('Teks berita belum tersedia untuk dibacakan.');
      return;
    }
    final session = ++_speechSession;
    setState(() => _isSpeaking = true);
    try {
      await _tts.speak(text);
      if (!mounted || session != _speechSession) return;
      if (_isSpeaking) {
        setState(() => _isSpeaking = false);
      }
    } on TtsException catch (error) {
      if (!mounted || session != _speechSession) return;
      setState(() => _isSpeaking = false);
      _showSnack(error.message);
    } catch (error) {
      debugPrint('TTS gagal: $error');
      if (!mounted || session != _speechSession) return;
      setState(() => _isSpeaking = false);
      _showSnack(
        'Gagal membacakan berita. Pastikan mesin Text-to-Speech tersedia.',
      );
    }
  }

  Future<void> _openComments() async {
    // Bacaan TTS tetap berjalan saat membuka modal komentar.
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (_) =>
          CommentsSheet(postId: post.id, loadComments: widget.commentsLoader),
    );
  }

  Future<void> _openSource(BuildContext context) async {
    if (post.link.isEmpty) return;
    final uri = Uri.tryParse(post.link);
    if (uri == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Tidak dapat membuka situs LDII Jambi.')),
      );
    }
  }

  Future<void> _share(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = buildPostShareText(post);
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: post.title),
      );
    } catch (error) {
      debugPrint('SharePlus gagal: $error');
      // Cadangan bila share sheet sistem tidak tersedia.
      var opened = false;
      try {
        opened = await launchUrl(
          Uri.https('wa.me', '/', {'text': text}),
          mode: LaunchMode.externalApplication,
        );
      } catch (_) {
        opened = false;
      }
      if (!opened) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat membuka menu berbagi. Coba lagi.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cleaned = HtmlUtils.cleanContent(post.contentHtml);
    final ringkasan = cleaned.isEmpty
        ? '<p>${post.excerpt.isNotEmpty ? post.excerpt : 'Detail berita belum tersedia.'}</p>'
        : cleaned;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Berita'),
        actions: [
          IconButton(
            onPressed: _toggleSpeech,
            icon: Icon(
              _isSpeaking ? Icons.stop_circle_rounded : Icons.volume_up_rounded,
            ),
            tooltip: _isSpeaking ? 'Hentikan bacaan' : 'Bacakan berita',
          ),
          IconButton(
            onPressed: () => _share(context),
            icon: const Icon(Icons.share_rounded),
            tooltip: 'Bagikan berita',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 36),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: heroTag == null
                    ? NewsThumbnail(imageUrl: post.imageUrl, iconSize: 46)
                    : Hero(
                        tag: heroTag!,
                        child: NewsThumbnail(
                          imageUrl: post.imageUrl,
                          iconSize: 46,
                        ),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (post.category.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          post.category,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    _MetaItem(
                      icon: Icons.calendar_today_rounded,
                      label: formatTanggal(post.date, withTime: true),
                    ),
                    _MetaItem(
                      icon: Icons.schedule_rounded,
                      label: '${post.readingMinutes} mnt baca',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  post.title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.mosque_rounded,
                        size: 18,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'LDII Jambi',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Sumber resmi ldiijambi.or.id',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 14),
                HtmlContent(html: ringkasan),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _toggleSpeech,
                    style: _isSpeaking
                        ? FilledButton.styleFrom(
                            backgroundColor: scheme.error,
                            foregroundColor: scheme.onError,
                          )
                        : null,
                    icon: Icon(
                      _isSpeaking
                          ? Icons.stop_circle_rounded
                          : Icons.volume_up_rounded,
                      size: 18,
                    ),
                    label: Text(
                      _isSpeaking ? 'Hentikan Bacaan' : 'Bacakan Berita',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _openComments,
                    icon: const Icon(Icons.forum_outlined, size: 18),
                    label: const Text('Komentar'),
                  ),
                ),
                if (post.link.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _share(context),
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const Text('Bagikan ke Media Sosial'),
                    ),
                  ),
                  if (post.link.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _openSource(context),
                        icon: const Icon(
                          Icons.open_in_browser_rounded,
                          size: 18,
                        ),
                        label: const Text('Baca di situs LDII Jambi'),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: muted),
        const SizedBox(width: 5),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: muted,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}
