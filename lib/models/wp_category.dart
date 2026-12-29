import '../utils/html_utils.dart';
import '../utils/parse_utils.dart';

class WpCategory {
  const WpCategory({
    required this.id,
    required this.name,
    required this.slug,
    required this.count,
    required this.parent,
  });

  final int id;
  final String name;
  final String slug;
  final int count;
  final int parent;

  factory WpCategory.fromJson(Map<String, dynamic> json) {
    return WpCategory(
      id: asInt(json['id']),
      name: HtmlUtils.stripHtml(asString(json['name'])).trim(),
      slug: asString(json['slug']),
      count: asInt(json['count']),
      parent: asInt(json['parent']),
    );
  }

  /// Nama tampilan: kapitalisasi huruf awal (mis. "dakwah" -> "Dakwah").
  String get displayName {
    if (slug == 'uncategorized') return 'Lainnya';
    final clean = HtmlUtils.stripHtml(name).trim();
    if (clean.isEmpty) return 'Tanpa Kategori';
    if (clean == clean.toUpperCase()) return clean;
    return '${clean[0].toUpperCase()}${clean.substring(1)}';
  }

  /// Kategori yang relevan untuk filter berita.
  bool get isFilterable => count > 0 && slug != 'uncategorized';
}
