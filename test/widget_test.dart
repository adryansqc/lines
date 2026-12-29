import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ldii_jambi_app/models/wp_category.dart';
import 'package:ldii_jambi_app/models/wp_page.dart';
import 'package:ldii_jambi_app/models/wp_post.dart';
import 'package:ldii_jambi_app/models/wp_site_media.dart';
import 'package:ldii_jambi_app/screens/home_screen.dart';
import 'package:ldii_jambi_app/screens/post_detail_screen.dart';
import 'package:ldii_jambi_app/screens/posts_screen.dart';
import 'package:ldii_jambi_app/screens/splash_screen.dart';
import 'package:ldii_jambi_app/theme.dart';
import 'package:ldii_jambi_app/utils/html_utils.dart';
import 'package:ldii_jambi_app/utils/share_utils.dart';
import 'package:ldii_jambi_app/widgets/html_content.dart';
import 'package:ldii_jambi_app/widgets/news_widgets.dart';

void main() {
  group('HtmlUtils', () {
    test('stripHtml menghapus tag dan men-decode entity', () {
      expect(
        HtmlUtils.stripHtml('<p>Alamat &amp; Kontak</p>'),
        'Alamat & Kontak',
      );
    });

    test('extractFirstImage mengubah thumbnail ke ukuran penuh', () {
      const html =
          '<p><img loading="lazy" src="https://ldiijambi.or.id/wp-content/uploads/2026/12/foto-300x225.jpg" width="300" height="225" /></p>';
      expect(
        HtmlUtils.extractFirstImage(html),
        'https://ldiijambi.or.id/wp-content/uploads/2026/12/foto.jpg',
      );
    });

    test('extractFirstImage mengembalikan string kosong tanpa gambar', () {
      expect(HtmlUtils.extractFirstImage('<p>Tanpa gambar</p>'), '');
    });

    test('cleanContent membuang script, iframe, dan gambar', () {
      const html =
          '<p>Isi</p><script>alert(1)</script><iframe src="https://x"></iframe><figure><img src="a.jpg" /></figure>';
      final cleaned = HtmlUtils.cleanContent(html, removeImages: true);
      expect(cleaned, '<p>Isi</p>');
    });
  });

  group('Model', () {
    test('WpPost.fromJson memetakan data berita WordPress', () {
      final post = WpPost.fromJson({
        'id': 11401,
        'slug': 'berita-uji',
        'title': {'rendered': 'Kesbangpol Kerinci Apresiasi LDII'},
        'content': {
          'rendered': '<p>Kerinci (22/12). <img src="https://ldiijambi.or.id/wp-content/uploads/2026/12/foto-300x225.jpg" width="300" height="225" /></p><p>Isi berita lengkap.</p>',
        },
        'excerpt': {'rendered': '<p>Kerinci (22/12). Ringkasan berita.</p>'},
        'date': '2026-12-22T22:02:34',
        'link': 'https://ldiijambi.or.id/berita-uji/',
        '_embedded': {
          'wp:term': [
            [
              {'taxonomy': 'category', 'name': 'Berita Daerah'},
            ],
          ],
        },
      });

      expect(post.title, 'Kesbangpol Kerinci Apresiasi LDII');
      expect(post.category, 'Berita Daerah');
      expect(
        post.imageUrl,
        'https://ldiijambi.or.id/wp-content/uploads/2026/12/foto.jpg',
      );
      expect(post.dateLabel, '22 Desember 2026');
      expect(post.excerpt, 'Kerinci (22/12). Ringkasan berita.');
      expect(post.contentHtml, contains('Isi berita lengkap.'));
      expect(post.readingMinutes, greaterThanOrEqualTo(1));
    });

    test('WpPage.fromJson memakai featured media dari _embedded', () {
      final page = WpPage.fromJson({
        'id': 1278,
        'slug': 'contoh-halaman',
        'title': {'rendered': 'Contoh &#038; Halaman'},
        'content': {'rendered': '<p>Isi halaman</p>'},
        'excerpt': {'rendered': '<p>Ringkasan halaman</p>'},
        'link': 'https://ldiijambi.or.id/contoh/',
        'date': '2024-10-31T10:24:16',
        '_embedded': {
          'wp:featuredmedia': [
            {
              'source_url': 'https://ldiijambi.or.id/wp-content/uploads/a.jpg',
              'media_details': {
                'sizes': {
                  'large': {
                    'source_url': 'https://ldiijambi.or.id/wp-content/uploads/a-large.jpg',
                  },
                },
              },
            },
          ],
        },
      });

      expect(page.title, 'Contoh & Halaman');
      expect(
        page.imageUrl,
        'https://ldiijambi.or.id/wp-content/uploads/a-large.jpg',
      );
      expect(page.isHidden, isFalse);
      expect(page.isContactPage, isFalse);
    });

    test('halaman teknis ditandai tersembunyi', () {
      final page = WpPage.fromJson({
        'id': 713,
        'slug': 'home',
        'title': {'rendered': 'Home'},
        'content': {'rendered': ''},
      });
      expect(page.isHidden, isTrue);
    });

    test('WpCategory.fromJson memetakan kategori dan filter', () {
      final category = WpCategory.fromJson({
        'id': 178,
        'name': 'Berita Daerah',
        'slug': 'berita-daerah',
        'count': 1673,
        'parent': 0,
      });
      final uncategorized = WpCategory.fromJson({
        'id': 1,
        'name': 'Uncategorized',
        'slug': 'uncategorized',
        'count': 12,
        'parent': 0,
      });
      final lowercase = WpCategory.fromJson({
        'id': 3,
        'name': 'dakwah',
        'slug': 'dakwah',
        'count': 32,
        'parent': 0,
      });

      expect(category.id, 178);
      expect(category.displayName, 'Berita Daerah');
      expect(category.isFilterable, isTrue);
      expect(uncategorized.displayName, 'Lainnya');
      expect(uncategorized.isFilterable, isFalse);
      expect(lowercase.displayName, 'Dakwah');
    });

    test('WpSiteMedia memetakan logo dan foto dari API', () {
      final media = WpSiteMedia.fromJson({
        'logoUrl': 'https://ldiijambi.or.id/logo.png',
        'photoUrl': 'https://ldiijambi.or.id/foto.jpg',
      });

      expect(media.hasLogo, isTrue);
      expect(media.hasPhoto, isTrue);
      expect(media.logoUrl, 'https://ldiijambi.or.id/logo.png');
      expect(media.toJson()['photoUrl'], 'https://ldiijambi.or.id/foto.jpg');
    });
  });

  test('buildPostShareText memuat judul dan tautan berita', () {
    final post = WpPost(
      id: 1,
      slug: 'uji',
      title: 'Judul Berita Uji',
      excerpt: '',
      contentHtml: '',
      date: DateTime(2026, 12, 22),
      link: 'https://ldiijambi.or.id/uji/',
      imageUrl: '',
      category: '',
    );

    final text = buildPostShareText(post);
    expect(text, contains('Judul Berita Uji'));
    expect(text, contains('https://ldiijambi.or.id/uji/'));
  });

  testWidgets('HtmlContent meratakan kiri-kanan paragraf berita', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: const Scaffold(
          body: HtmlContent(
            html: '<p>Paragraf berita LDII Jambi yang cukup panjang untuk diuji perataan teksnya.</p>',
          ),
        ),
      ),
    );
    await tester.pump();

    final richTexts = tester.widgetList<RichText>(find.byType(RichText));
    expect(
      richTexts.any(
        (text) =>
            text.text.toPlainText().contains('Paragraf berita') &&
            text.textAlign == TextAlign.justify,
      ),
      isTrue,
    );
  });

  testWidgets('PostDetailScreen menampilkan tombol berbagi', (tester) async {
    final post = WpPost(
      id: 1,
      slug: 'uji',
      title: 'Judul Berita Uji',
      excerpt: 'Ringkasan berita uji.',
      contentHtml: '<p>Isi berita.</p>',
      date: DateTime(2026, 12, 22),
      link: 'https://ldiijambi.or.id/uji/',
      imageUrl: '',
      category: 'Berita Daerah',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: PostDetailScreen(post: post),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Bagikan ke Media Sosial'), findsOneWidget);
    expect(find.byIcon(Icons.share_rounded), findsWidgets);
  });

  testWidgets('PostsScreen menampilkan kolom pencarian berita', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: const PostsScreen(),
      ),
    );
    await tester.pump();

    expect(find.text('Cari berita...'), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'kerinci');
    await tester.pump();
    expect(find.text('kerinci'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('NewsCard menampilkan judul dan tanggal berita', (tester) async {
    final post = WpPost(
      id: 1,
      slug: 'uji',
      title: 'Judul Berita Uji',
      excerpt: 'Ringkasan berita uji.',
      contentHtml: '<p>Isi berita.</p>',
      date: DateTime(2026, 12, 22, 22, 2),
      link: 'https://ldiijambi.or.id/uji/',
      imageUrl: '',
      category: 'Berita Daerah',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: NewsCard(post: post, onTap: () {}),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Judul Berita Uji'), findsOneWidget);
    expect(find.text('22 Desember 2026'), findsOneWidget);
    expect(find.text('Berita Daerah'), findsOneWidget);
  });

  testWidgets('SplashScreen menampilkan LDII JAMBI lalu pindah ke Home', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: const SplashScreen(),
      ),
    );

    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byIcon(Icons.mosque_rounded), findsOneWidget);
    expect(find.text('D'), findsOneWidget);
    expect(find.text('Lembaga Dakwah Islam Indonesia'), findsOneWidget);
    expect(find.text('DPW LDII Provinsi Jambi'), findsOneWidget);

    // Selesaikan animasi intro, jeda, dan transisi ke HomeScreen.
    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(HomeScreen), findsOneWidget);

    // Bersihkan pohon widget agar tidak ada ticker/timer tertinggal.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
