import '../config/api_config.dart';
import '../models/wp_post.dart';

/// Teks berbagi berita untuk share sheet (WhatsApp, Telegram, dll).
String buildPostShareText(WpPost post) {
  final link = post.link.isNotEmpty ? post.link : ApiConfig.siteUrl;
  return '${post.title}\n\n'
      'Baca berita selengkapnya di situs resmi LDII Jambi:\n'
      '$link\n\n'
      '#LDIIJambi #LDII';
}
