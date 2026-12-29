import '../utils/html_utils.dart';
import '../utils/parse_utils.dart';

class WpComment {
  const WpComment({
    required this.id,
    required this.postId,
    required this.parentId,
    required this.authorName,
    required this.date,
    required this.content,
    required this.avatarUrl,
  });

  final int id;
  final int postId;
  final int parentId;
  final String authorName;
  final DateTime? date;
  final String content;
  final String avatarUrl;

  String get displayName => authorName.trim().isEmpty ? 'Anonim' : authorName;

  factory WpComment.fromJson(Map<String, dynamic> json) {
    return WpComment(
      id: asInt(json['id']),
      postId: asInt(json['post']),
      parentId: asInt(json['parent']),
      authorName: HtmlUtils.stripHtml(asString(json['author_name'])),
      date: DateTime.tryParse(asString(json['date'])),
      content: HtmlUtils.stripHtml(_rendered(json['content'])),
      avatarUrl: _avatarUrl(json['author_avatar_urls']),
    );
  }

  static String _rendered(dynamic field) {
    if (field is Map && field['rendered'] != null) {
      return asString(field['rendered']);
    }
    return '';
  }

  static String _avatarUrl(dynamic field) {
    if (field is! Map) return '';
    for (final key in const ['96', '48', '24']) {
      final value = asString(field[key]);
      if (value.isNotEmpty) return value;
    }
    return '';
  }
}
