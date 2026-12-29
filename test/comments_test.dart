import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ldii_jambi_app/models/wp_comment.dart';
import 'package:ldii_jambi_app/models/wp_post.dart';
import 'package:ldii_jambi_app/screens/post_detail_screen.dart';
import 'package:ldii_jambi_app/services/tts_service.dart';
import 'package:ldii_jambi_app/services/wp_api.dart';
import 'package:ldii_jambi_app/theme.dart';
import 'package:ldii_jambi_app/widgets/comments_sheet.dart';

class _NoopTtsService implements TtsService {
  @override
  bool get isSpeaking => false;

  @override
  Future<void> speak(String text) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

WpPost _testPost() {
  return WpPost(
    id: 11401,
    slug: 'uji-komentar',
    title: 'Judul Berita Uji',
    excerpt: 'Ringkasan berita uji.',
    contentHtml: '<p>Isi berita.</p>',
    date: DateTime(2026, 12, 22),
    link: 'https://ldiijambi.or.id/uji/',
    imageUrl: '',
    category: 'Berita Daerah',
  );
}

Widget _wrapDetail(Future<List<WpComment>> Function(int postId) loader) {
  return MaterialApp(
    theme: buildAppTheme(Brightness.light),
    home: PostDetailScreen(
      post: _testPost(),
      ttsService: _NoopTtsService(),
      commentsLoader: loader,
    ),
  );
}

void main() {
  test('WpComment.fromJson membersihkan HTML dan memetakan data', () {
    final comment = WpComment.fromJson({
      'id': 1392,
      'post': 11158,
      'parent': 0,
      'author_name': 'hamzah',
      'date': '2026-12-06T10:32:17',
      'content': {'rendered': '<p>Keren &amp; mantap PC LDII Kota Baru</p>\n'},
      'author_avatar_urls': {
        '96': 'https://secure.gravatar.com/avatar/abc?s=96&d=mm&r=g',
      },
    });

    expect(comment.id, 1392);
    expect(comment.postId, 11158);
    expect(comment.displayName, 'hamzah');
    expect(comment.content, 'Keren & mantap PC LDII Kota Baru');
    expect(comment.date, DateTime(2026, 12, 6, 10, 32, 17));
    expect(comment.avatarUrl, contains('gravatar.com'));
  });

  test('WpComment memakai nama Anonim saat author_name kosong', () {
    final comment = WpComment.fromJson({
      'id': 1,
      'post': 2,
      'author_name': '',
      'content': {'rendered': '<p>Isi</p>'},
    });
    expect(comment.displayName, 'Anonim');
  });

  testWidgets('tombol Komentar membuka modal setengah layar berisi komentar', (
    tester,
  ) async {
    final comments = [
      WpComment(
        id: 1,
        postId: 11401,
        parentId: 0,
        authorName: 'hamzah',
        date: DateTime(2026, 12, 6, 10, 32),
        content: 'Keren PC LDII Kota Baru',
        avatarUrl: '',
      ),
      WpComment(
        id: 2,
        postId: 11401,
        parentId: 0,
        authorName: 'Budi Santoso',
        date: DateTime(2026, 12, 7, 9, 15),
        content: 'Semoga semakin maju.',
        avatarUrl: '',
      ),
    ];

    await tester.pumpWidget(_wrapDetail((postId) async => comments));
    await tester.pump();

    final button = find.text('Komentar');
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.byType(CommentsSheet), findsOneWidget);
    expect(find.text('Keren PC LDII Kota Baru'), findsOneWidget);
    expect(find.text('Semoga semakin maju.'), findsOneWidget);
    expect(find.text('hamzah'), findsOneWidget);
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    final sheetSize = tester.getSize(find.byType(CommentsSheet));
    final screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(sheetSize.height, closeTo(screenHeight * 0.6, 1));
  });

  testWidgets('modal menampilkan pesan saat belum ada komentar', (
    tester,
  ) async {
    await tester.pumpWidget(_wrapDetail((postId) async => const []));
    await tester.pump();

    final button = find.text('Komentar');
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Belum ada komentar untuk berita ini.'), findsOneWidget);
  });

  testWidgets('modal menampilkan error dan tombol Coba Lagi', (tester) async {
    await tester.pumpWidget(
      _wrapDetail((postId) async {
        throw const WpApiException('Tidak ada koneksi internet.');
      }),
    );
    await tester.pump();

    final button = find.text('Komentar');
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.text('Tidak ada koneksi internet.'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
  });
}
