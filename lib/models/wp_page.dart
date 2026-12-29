import '../utils/html_utils.dart';
import '../utils/parse_utils.dart';

class WpPage {
  const WpPage({
    required this.id,
    required this.slug,
    required this.title,
    required this.contentHtml,
    required this.excerpt,
    required this.link,
    required this.date,
    required this.imageUrl,
  });

  final int id;
  final String slug;
  final String title;
  final String contentHtml;
  final String excerpt;
  final String link;
  final DateTime? date;
  final String imageUrl;

  factory WpPage.fromJson(Map<String, dynamic> json) {
    final rawContent = _rendered(json['content']);
    final rawTitle = _rendered(json['title']);
    final rawExcerpt = _rendered(json['excerpt']);
    final rawDate = asString(json['date']);

    return WpPage(
      id: asInt(json['id']),
      slug: asString(json['slug']),
      title: HtmlUtils.stripHtml(rawTitle),
      contentHtml: rawContent,
      excerpt: HtmlUtils.stripHtml(rawExcerpt),
      link: asString(json['link']),
      date: rawDate.isEmpty ? null : DateTime.tryParse(rawDate),
      imageUrl: _resolveImage(json, rawContent),
    );
  }

  /// Halaman teknis WordPress yang tidak perlu ditampilkan di aplikasi.
  bool get isHidden => slug == 'home' || slug == 'login-page';

  /// Halaman kontak & lokasi ditampilkan dengan kartu kontak khusus.
  bool get isContactPage =>
      slug == 'alamat-kontak-dpw-ldii-jambi' || slug == 'lokasi-sekretariat';

  static String _rendered(dynamic field) {
    if (field is Map && field['rendered'] != null) {
      return asString(field['rendered']);
    }
    return '';
  }

  static String _resolveImage(Map<String, dynamic> json, String contentHtml) {
    final embedded = json['_embedded'];
    if (embedded is Map) {
      final media = embedded['wp:featuredmedia'];
      if (media is List && media.isNotEmpty && media.first is Map) {
        final first = media.first as Map;
        final details = first['media_details'];
        if (details is Map) {
          final sizes = details['sizes'];
          if (sizes is Map) {
            for (final key in const ['large', 'medium_large', 'full']) {
              final size = sizes[key];
              if (size is Map && size['source_url'] is String) {
                final url = size['source_url'] as String;
                if (url.isNotEmpty) return url;
              }
            }
          }
        }
        final source = first['source_url'];
        if (source is String && source.isNotEmpty) return source;
      }
    }
    return HtmlUtils.extractFirstImage(contentHtml);
  }
}
