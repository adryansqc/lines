import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../models/wp_post.dart';
import 'html_utils.dart';

final RegExp _urlPattern = RegExp(
  r'(?:https?:\/\/|www\.)[^\s]+',
  caseSensitive: false,
);
final RegExp _invisibleCharacters = RegExp(r'[\u00AD\u200B-\u200D\uFEFF]');
final RegExp _disallowedCharacters = RegExp(
  r'''[^\p{L}\p{N}\s.,!?;:'"()\-–—%&/+]''',
  unicode: true,
);
final RegExp _lineSpaces = RegExp(r'[ \t\f\v\u00A0]+');
final RegExp _lineBreaks = RegExp(r'\r\n?');

const Set<String> _blockTags = {
  'p',
  'div',
  'li',
  'ul',
  'ol',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'blockquote',
  'section',
  'article',
  'header',
  'footer',
  'aside',
  'main',
  'figure',
  'figcaption',
  'table',
  'tr',
  'td',
  'th',
  'pre',
};

const List<String> _namaBulan = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Pola tanggal dengan pemisah garis miring: 27/12 atau 27/12/2026.
final RegExp _slashDatePattern = RegExp(
  r'(?<![\d/])(\d{1,2})/(\d{1,2})(?:/(\d{4}|\d{2}))?(?![\d/])',
);

/// Singkatan yang diganti menjadi kata utuh agar dibaca TTS dengan benar.
/// Urutan penting: bentuk yang lebih panjang diletakkan lebih dulu.
final List<(RegExp, String)> _speechAbbreviations = [
  // Lafaz dan shalawat
  (_word(r'S\.?W\.?T\.?'), "subhanahu wa ta'ala"),
  (_word(r'S\.?A\.?W\.?'), "shallallahu 'alaihi wa sallam"),
  (_word(r'[aA]\.[sS]\.'), 'alaihissalam'),
  (_word(r'[rR]\.[aA]\.'), 'radhiyallahu anhu'),

  // Gelar akademik dan sebutan
  (_word(r'S\.Pd\.?'), 'Sarjana Pendidikan'),
  (_word(r'S\.Ag\.?'), 'Sarjana Agama'),
  (_word(r'S\.Kom\.?'), 'Sarjana Komputer'),
  (_word(r'S\.Si\.?'), 'Sarjana Sains'),
  (_word(r'S\.H\.?'), 'Sarjana Hukum'),
  (_word(r'S\.E\.?'), 'Sarjana Ekonomi'),
  (_word(r'S\.T\.?'), 'Sarjana Teknik'),
  (_word(r'M\.Pd\.?'), 'Magister Pendidikan'),
  (_word(r'M\.Si\.?'), 'Magister Sains'),
  (_word(r'M\.Kom\.?'), 'Magister Komputer'),
  (_word(r'M\.Ag\.?'), 'Magister Agama'),
  (_word(r'M\.M\.?'), 'Magister Manajemen'),
  (_word(r'Drs\.?'), 'Doktorandus'),
  (_word(r'Dr\.?'), 'Doktor'),
  (_word(r'Prof\.?'), 'Profesor'),
  (_word(r'Ir\.?'), 'Insinyur'),
  (_word(r'Hj\.?'), 'Hajah'),
  (_word(r'H\.'), 'Haji'),

  // Singkatan umum
  (_word(r'Rp\.?'), 'rupiah'),
  (_word(r'dll\.?'), 'dan lain-lain'),
  (_word(r'dsb\.?'), 'dan sebagainya'),
  (_word(r'dst\.?'), 'dan seterusnya'),
  (_word(r'tgl\.?'), 'tanggal'),
  (_word(r'Jl\.?'), 'Jalan'),
  (_word(r'yg'), 'yang'),
];

/// Membuat pola kata utuh: tidak didahului huruf atau titik, dan tidak diikuti huruf.
RegExp _word(String core) =>
    RegExp('(?<![\\p{L}.])(?:$core)(?![\\p{L}])', unicode: true);

String _bulanDari(int month) => _namaBulan[month - 1];

String _expandSlashDate(Match match) {
  final day = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  if (day < 1 || day > 31 || month < 1 || month > 12) {
    return match.group(0)!;
  }
  final buffer = StringBuffer('$day ${_bulanDari(month)}');
  final yearText = match.group(3);
  if (yearText != null) {
    final year = yearText.length == 2 ? '20$yearText' : yearText;
    buffer.write(' $year');
  }
  return buffer.toString();
}

String _expandSpeechAbbreviations(String input) {
  var text = input;
  for (final (pattern, replacement) in _speechAbbreviations) {
    text = text.replaceAllMapped(pattern, (_) => replacement);
  }
  return text.replaceAllMapped(_slashDatePattern, _expandSlashDate);
}

/// Menyusun teks ucapan dari berita: judul lalu isi berita yang sudah bersih.
///
/// Tag HTML, script, style, iframe, gambar, URL, dan simbol aneh dibuang agar
/// mesin TTS hanya membacakan kalimat yang wajar. Singkatan dan tanggal
/// juga diubah menjadi bentuk lisan.
String buildPostSpeechText(WpPost post) {
  final title = _cleanText(HtmlUtils.stripHtml(post.title));
  var body = _htmlToSpeechText(post.contentHtml);
  if (body.isEmpty) {
    body = _cleanText(HtmlUtils.stripHtml(post.excerpt));
  }

  final String combined;
  if (title.isEmpty) {
    combined = body;
  } else if (body.isEmpty) {
    combined = title;
  } else {
    combined = '$title\n\n$body';
  }
  return _expandSpeechAbbreviations(combined);
}

String _htmlToSpeechText(String? html) {
  if (html == null || html.trim().isEmpty) return '';
  final cleaned = HtmlUtils.cleanContent(html, removeImages: true);
  if (cleaned.isEmpty) return '';
  final fragment = html_parser.parseFragment(cleaned);
  final buffer = StringBuffer();
  for (final node in fragment.nodes) {
    _writeNode(node, buffer);
  }
  return _cleanText(buffer.toString());
}

void _writeNode(dom.Node node, StringBuffer buffer) {
  if (node is dom.Text) {
    buffer.write(node.data);
    return;
  }
  if (node is dom.Element) {
    final tag = node.localName?.toLowerCase() ?? '';
    if (tag == 'br') {
      buffer.write('\n');
      return;
    }
    final isBlock = _blockTags.contains(tag);
    if (isBlock) buffer.write('\n');
    for (final child in node.nodes) {
      _writeNode(child, buffer);
    }
    if (isBlock) buffer.write('\n');
  }
}

final RegExp _sentenceEnd = RegExp(r'[.!?;](?=\s)');

/// Memecah teks panjang menjadi potongan yang aman untuk mesin TTS.
///
/// Android membatasi panjang input TextToSpeech (sekitar 4000 karakter),
/// sehingga teks yang lebih panjang harus dipecah di batas kalimat/paragraf.
List<String> splitTextForSpeech(String text, {int maxLength = 3500}) {
  final clean = text.trim();
  if (clean.isEmpty) return const [];
  final limit = maxLength < 100 ? 100 : maxLength;
  if (clean.length <= limit) return [clean];

  final chunks = <String>[];
  var remaining = clean;
  while (remaining.length > limit) {
    final window = remaining.substring(0, limit + 1);
    var cut = -1;
    for (final match in _sentenceEnd.allMatches(window).toList().reversed) {
      if (match.end <= limit && match.end >= (limit * 0.5).round()) {
        cut = match.end;
        break;
      }
    }
    if (cut <= 0) {
      final newline = window.lastIndexOf('\n');
      if (newline >= (limit * 0.5).round()) cut = newline;
    }
    if (cut <= 0) {
      final space = window.lastIndexOf(' ');
      if (space >= (limit * 0.5).round()) cut = space;
    }
    if (cut <= 0) cut = limit;
    final chunk = remaining.substring(0, cut).trim();
    if (chunk.isNotEmpty) chunks.add(chunk);
    remaining = remaining.substring(cut).trim();
  }
  if (remaining.isNotEmpty) chunks.add(remaining);
  return chunks;
}

String _cleanText(String input) {
  if (input.isEmpty) return '';
  var text = input.replaceAll(_invisibleCharacters, '');
  text = text.replaceAll(_lineBreaks, '\n');
  text = text.replaceAll(_urlPattern, ' ');
  text = text.replaceAll(_disallowedCharacters, ' ');
  final lines = text
      .split('\n')
      .map((line) => line.replaceAll(_lineSpaces, ' ').trim())
      .where((line) => line.isNotEmpty)
      .toList();
  return lines.join('\n');
}
