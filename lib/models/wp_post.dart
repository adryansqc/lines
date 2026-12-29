import '../utils/formatters.dart';
import '../utils/html_utils.dart';
import '../utils/parse_utils.dart';

class WpPost {
  const WpPost({
    required this.id,
    required this.slug,
    required this.title,
    required this.excerpt,
    required this.contentHtml,
    required this.date,
    required this.link,
    required this.imageUrl,
    required this.category,
  });

  final int id;
  final String slug;
  final String title;
  final String excerpt;
  final String contentHtml;
  final DateTime? date;
  final String link;
  final String imageUrl;
  final String category;

  factory WpPost.fromJson(Map<String, dynamic> json) {
    final rawContent = _rendered(json['content']);
    final rawTitle = _rendered(json['title']);
    final rawExcerpt = _rendered(json['excerpt']);
    final rawDate = asString(json['date']);

    return WpPost(
      id: asInt(json['id']),
      slug: asString(json['slug']),
      title: HtmlUtils.stripHtml(rawTitle),
      excerpt: HtmlUtils.stripHtml(rawExcerpt),
      contentHtml: rawContent,
      date: rawDate.isEmpty ? null : DateTime.tryParse(rawDate),
      link: asString(json['link']),
      imageUrl: _resolveImage(json, rawContent),
      category: _resolveCategory(json),
    );
  }

  String get dateLabel => formatTanggal(date);

  int get readingMinutes {
    final text = HtmlUtils.stripHtml(contentHtml);
    if (text.isEmpty) return 1;
    final words = text.split(RegExp(r'\s+')).length;
    final minutes = (words / 200).ceil();
    return minutes < 1 ? 1 : minutes;
  }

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

  static String _resolveCategory(Map<String, dynamic> json) {
    final embedded = json['_embedded'];
    if (embedded is Map) {
      final terms = embedded['wp:term'];
      if (terms is List && terms.isNotEmpty) {
        for (final group in terms) {
          if (group is List) {
            for (final term in group) {
              if (term is Map) {
                final taxonomy = asString(term['taxonomy']);
                final name = HtmlUtils.stripHtml(asString(term['name']));
                if (name.isNotEmpty &&
                    (taxonomy == 'category' || taxonomy.isEmpty)) {
                  return name;
                }
              }
            }
          }
        }
      }
    }
    return '';
  }
}
