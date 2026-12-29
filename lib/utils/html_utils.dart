import 'package:html/parser.dart' as html_parser;

import '../config/api_config.dart';

/// Helper pengolah HTML dari WordPress (strip tag, ambil gambar, bersihkan konten).
class HtmlUtils {
  const HtmlUtils._();

  static final RegExp _whitespace = RegExp(r'\s+');
  static final RegExp _firstImage = RegExp(
    r'''<img[^>]+src=["']([^"']+)["']''',
    caseSensitive: false,
  );
  static final RegExp _scriptOrStyle = RegExp(
    r'<(script|style|noscript)\b[^>]*>[\s\S]*?</\1>',
    caseSensitive: false,
  );
  static final RegExp _iframe = RegExp(
    r'<iframe\b[^>]*>[\s\S]*?</iframe>',
    caseSensitive: false,
  );
  static final RegExp _iframeSelfClosing = RegExp(
    r'<iframe\b[^>]*/>',
    caseSensitive: false,
  );
  static final RegExp _figure = RegExp(
    r'<figure\b[^>]*>[\s\S]*?</figure>',
    caseSensitive: false,
  );
  static final RegExp _img = RegExp(r'<img\b[^>]*>', caseSensitive: false);
  static final RegExp _dataSrcAttr = RegExp(
    r'''\bdata-src=["']([^"']+)["']''',
    caseSensitive: false,
  );
  static final RegExp _srcAttr = RegExp(
    r'''((?<![\w-])src=["'])([^"']*)(["'])''',
    caseSensitive: false,
  );
  static final RegExp _inlineAttributes = RegExp(
    r'\s(?:loading|decoding|srcset|sizes|class|style|data-[\w-]+)="[^"]*"',
    caseSensitive: false,
  );
  static final RegExp _emptyParagraph = RegExp(
    r'<p[^>]*>\s*(?:&nbsp;)?\s*</p>',
    caseSensitive: false,
  );
  static final RegExp _thumbnailSuffix = RegExp(
    r'^(https?://.+/[^/]+)-\d+x\d+(\.(?:jpe?g|png|gif|webp))(\?.*)?$',
    caseSensitive: false,
  );

  /// Mengubah HTML menjadi teks biasa tanpa tag dan entity.
  static String stripHtml(String? html) {
    if (html == null || html.isEmpty) return '';
    final fragment = html_parser.parseFragment(html);
    return (fragment.text ?? '').replaceAll(_whitespace, ' ').trim();
  }

  /// Mengambil URL gambar pertama dari konten dan mengubahnya ke ukuran asli.
  static String extractFirstImage(String? html) {
    if (html == null || html.isEmpty) return '';
    final match = _firstImage.firstMatch(html);
    if (match == null) return '';
    return upgradeImageUrl(match.group(1)!);
  }

  /// Mengubah URL relatif dari konten WordPress menjadi URL absolut.
  static String resolveUrl(String url) {
    final value = url.trim();
    if (value.isEmpty) return '';
    if (value.startsWith('//')) return 'https:$value';
    if (value.startsWith('/')) return '${ApiConfig.siteUrl}$value';
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    if (value.startsWith('data:')) return value;
    return '${ApiConfig.siteUrl}/$value';
  }

  /// Mengubah `nama-300x225.jpg` menjadi `nama.jpg` (ukuran penuh).
  static String upgradeImageUrl(String url) {
    final clean = url.trim();
    final match = _thumbnailSuffix.firstMatch(clean);
    if (match == null) return clean;
    return '${match.group(1)}${match.group(2)}';
  }

  /// Membersihkan HTML agar aman dirender di Flutter (tanpa script, style, iframe, form).
  static String cleanContent(String? html, {bool removeImages = false}) {
    if (html == null || html.isEmpty) return '';
    var out = html;
    out = out.replaceAll(_scriptOrStyle, '');
    out = out.replaceAll(_iframe, '');
    out = out.replaceAll(_iframeSelfClosing, '');
    if (removeImages) {
      out = out.replaceAll(_figure, '');
      out = out.replaceAll(_img, '');
    } else {
      out = out.replaceAllMapped(_img, (match) {
        var tag = match.group(0)!;
        final dataSrc = _dataSrcAttr.firstMatch(tag)?.group(1) ?? '';
        if (dataSrc.isNotEmpty) {
          final currentSrc = _srcAttr.firstMatch(tag)?.group(2) ?? '';
          final isPlaceholder =
              currentSrc.isEmpty ||
              currentSrc.startsWith('data:') ||
              currentSrc.contains('blank.gif');
          if (isPlaceholder) {
            tag = tag.replaceFirst(_srcAttr, 'src="$dataSrc"');
          }
        }
        return tag.replaceAllMapped(
          _srcAttr,
          (srcMatch) =>
              '${srcMatch.group(1)}${resolveUrl(srcMatch.group(2) ?? '')}${srcMatch.group(3)}',
        );
      });
    }
    out = out.replaceAll(_inlineAttributes, '');
    out = out.replaceAll(_emptyParagraph, '');
    return out.trim();
  }

  static String truncate(String text, int maxLength) {
    final value = text.trim();
    if (value.length <= maxLength) return value;
    return '${value.substring(0, maxLength).trimRight()}…';
  }
}
