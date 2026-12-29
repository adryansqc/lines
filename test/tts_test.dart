import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ldii_jambi_app/models/wp_post.dart';
import 'package:ldii_jambi_app/screens/post_detail_screen.dart';
import 'package:ldii_jambi_app/services/tts_service.dart';
import 'package:ldii_jambi_app/theme.dart';
import 'package:ldii_jambi_app/utils/speech_utils.dart';

class FakeTtsService implements TtsService {
  final List<String> spoken = [];
  int stopCalls = 0;
  int disposeCalls = 0;
  bool failOnSpeak = false;
  bool _isSpeaking = false;
  Completer<void>? _speechCompleter;

  @override
  bool get isSpeaking => _isSpeaking;

  @override
  Future<void> speak(String text) async {
    spoken.add(text);
    if (failOnSpeak) {
      throw const TtsException('Mesin Text-to-Speech tidak tersedia.');
    }
    _isSpeaking = true;
    final completer = Completer<void>();
    _speechCompleter = completer;
    await completer.future;
    _isSpeaking = false;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _isSpeaking = false;
    final completer = _speechCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }

  void completeSpeech() {
    final completer = _speechCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }
}

WpPost buildTestPost() {
  return WpPost(
    id: 1,
    slug: 'uji-tts',
    title: 'Judul Berita Uji',
    excerpt: 'Ringkasan berita uji.',
    contentHtml: '<p>Isi berita pertama.</p><p>Isi berita kedua.</p>',
    date: DateTime(2026, 12, 22),
    link: 'https://ldiijambi.or.id/uji/',
    imageUrl: '',
    category: 'Berita Daerah',
  );
}

Widget wrapDetail(WpPost post, TtsService tts) {
  return MaterialApp(
    theme: buildAppTheme(Brightness.light),
    home: PostDetailScreen(post: post, ttsService: tts),
  );
}

Future<void> tapSpeechButton(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  group('buildPostSpeechText', () {
    test('memuat judul dan isi berita yang bersih dari HTML', () {
      final post = WpPost(
        id: 1,
        slug: 'uji',
        title: 'Judul Berita Uji',
        excerpt: 'Ringkasan berita uji.',
        contentHtml:
            '<p>Kerinci (22/12).&nbsp;Pemerintah &amp; LDII bekerja sama.</p>'
            '<script>alert("x")</script>'
            '<style>.x { color: red; }</style>'
            '<iframe src="https://contoh.id/embed"></iframe>'
            '<figure><img src="https://contoh.id/foto.jpg" />'
            '<figcaption>Keterangan foto</figcaption></figure>'
            '<p>Kunjungi https://ldiijambi.or.id/berita/ untuk detail 😀</p>',
        date: DateTime(2026, 12, 22),
        link: 'https://ldiijambi.or.id/uji/',
        imageUrl: '',
        category: 'Berita Daerah',
      );

      final speech = buildPostSpeechText(post);

      expect(speech, contains('Judul Berita Uji'));
      expect(
        speech,
        contains('Kerinci (22/12). Pemerintah & LDII bekerja sama.'),
      );
      expect(speech, contains('Kunjungi'));
      expect(speech, contains('untuk detail'));
      expect(speech, isNot(contains('<')));
      expect(speech, isNot(contains('alert')));
      expect(speech, isNot(contains('color: red')));
      expect(speech, isNot(contains('iframe')));
      expect(speech, isNot(contains('foto.jpg')));
      expect(speech, isNot(contains('Keterangan foto')));
      expect(speech, isNot(contains('http')));
      expect(speech, isNot(contains('😀')));
      expect(speech, isNot(contains('  ')));
      expect(speech, isNot(contains('\n\n\n')));
    });

    test('memisahkan judul dan paragraf dengan rapi', () {
      final post = buildTestPost();
      final speech = buildPostSpeechText(post);
      expect(
        speech,
        'Judul Berita Uji\n\nIsi berita pertama.\nIsi berita kedua.',
      );
    });

    test('memecah teks panjang di batas kalimat tanpa menghilangkan isi', () {
      final sentence =
          'Ini kalimat berita LDII Jambi yang cukup panjang untuk diuji. ';
      final text = List.filled(150, sentence).join();
      final chunks = splitTextForSpeech(text, maxLength: 1000);

      expect(chunks.length, greaterThan(1));
      expect(chunks.every((chunk) => chunk.length <= 1000), isTrue);
      expect(chunks.first.endsWith('.'), isTrue);
      expect(
        chunks.join().replaceAll(RegExp(r'\s+'), ''),
        text.replaceAll(RegExp(r'\s+'), ''),
      );
    });

    test('memotong kata sangat panjang tanpa spasi agar tetap aman', () {
      final text = 'a' * 250;
      final chunks = splitTextForSpeech(text, maxLength: 100);

      expect(chunks.length, 3);
      expect(chunks.every((chunk) => chunk.length <= 100), isTrue);
      expect(chunks.join(), text);
    });

    test('memakai excerpt saat isi berita kosong', () {
      final post = WpPost(
        id: 2,
        slug: 'uji',
        title: 'Judul Berita Uji',
        excerpt: 'Ringkasan berita uji.',
        contentHtml: '',
        date: null,
        link: '',
        imageUrl: '',
        category: '',
      );
      expect(
        buildPostSpeechText(post),
        'Judul Berita Uji\n\nRingkasan berita uji.',
      );
    });
  });

  group('PostDetailScreen TTS', () {
    testWidgets('menampilkan tombol Bacakan Berita', (tester) async {
      final fake = FakeTtsService();
      await tester.pumpWidget(wrapDetail(buildTestPost(), fake));
      await tester.pump();

      expect(find.text('Bacakan Berita'), findsOneWidget);
      expect(find.byIcon(Icons.volume_up_rounded), findsWidgets);
      expect(find.byTooltip('Bacakan berita'), findsOneWidget);
    });

    testWidgets('klik tombol membacakan judul + isi berita', (tester) async {
      final fake = FakeTtsService();
      await tester.pumpWidget(wrapDetail(buildTestPost(), fake));
      await tester.pump();

      await tapSpeechButton(tester, 'Bacakan Berita');

      expect(fake.spoken, hasLength(1));
      expect(fake.spoken.single, contains('Judul Berita Uji'));
      expect(fake.spoken.single, contains('Isi berita pertama.'));
      expect(fake.spoken.single, contains('Isi berita kedua.'));
      expect(find.text('Hentikan Bacaan'), findsOneWidget);
      expect(find.byIcon(Icons.stop_circle_rounded), findsWidgets);
      expect(find.byTooltip('Hentikan bacaan'), findsOneWidget);
    });

    testWidgets('klik saat membaca menghentikan bacaan', (tester) async {
      final fake = FakeTtsService();
      await tester.pumpWidget(wrapDetail(buildTestPost(), fake));
      await tester.pump();

      await tapSpeechButton(tester, 'Bacakan Berita');
      expect(find.text('Hentikan Bacaan'), findsOneWidget);

      await tapSpeechButton(tester, 'Hentikan Bacaan');

      expect(fake.stopCalls, greaterThanOrEqualTo(1));
      expect(find.text('Bacakan Berita'), findsOneWidget);
      expect(find.text('Hentikan Bacaan'), findsNothing);
    });

    testWidgets('tombol kembali normal setelah ucapan selesai', (tester) async {
      final fake = FakeTtsService();
      await tester.pumpWidget(wrapDetail(buildTestPost(), fake));
      await tester.pump();

      await tapSpeechButton(tester, 'Bacakan Berita');
      expect(find.text('Hentikan Bacaan'), findsOneWidget);

      fake.completeSpeech();
      await tester.pump();

      expect(fake.stopCalls, 0);
      expect(find.text('Bacakan Berita'), findsOneWidget);
      expect(find.text('Hentikan Bacaan'), findsNothing);
    });

    testWidgets('menampilkan SnackBar saat TTS gagal', (tester) async {
      final fake = FakeTtsService()..failOnSpeak = true;
      await tester.pumpWidget(wrapDetail(buildTestPost(), fake));
      await tester.pump();

      await tapSpeechButton(tester, 'Bacakan Berita');

      expect(find.text('Mesin Text-to-Speech tidak tersedia.'), findsOneWidget);
      expect(find.text('Bacakan Berita'), findsOneWidget);
    });

    testWidgets('bacaan tetap berjalan saat layar mati/aplikasi background', (
      tester,
    ) async {
      final fake = FakeTtsService();
      await tester.pumpWidget(wrapDetail(buildTestPost(), fake));
      await tester.pump();

      await tapSpeechButton(tester, 'Bacakan Berita');
      expect(find.text('Hentikan Bacaan'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();

      expect(fake.stopCalls, 0);
      expect(find.text('Hentikan Bacaan'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      fake.completeSpeech();
      await tester.pump();
      expect(find.text('Bacakan Berita'), findsOneWidget);
    });

    testWidgets('menghentikan dan membuang layanan TTS saat ditutup', (
      tester,
    ) async {
      final fake = FakeTtsService();
      await tester.pumpWidget(wrapDetail(buildTestPost(), fake));
      await tester.pump();

      await tapSpeechButton(tester, 'Bacakan Berita');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      expect(fake.stopCalls, greaterThanOrEqualTo(1));
      expect(fake.disposeCalls, 1);
    });
  });
}
