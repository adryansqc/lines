import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../utils/speech_utils.dart';

/// Kesalahan yang ramah pengguna saat fitur Text-to-Speech gagal.
class TtsException implements Exception {
  const TtsException(this.message);

  final String message;

  @override
  String toString() => 'TtsException: $message';
}

/// Pembungkus Text-to-Speech yang dapat diinjeksi (mis. fake saat pengujian).
abstract class TtsService {
  factory TtsService() = FlutterTtsService;

  /// Apakah mesin TTS sedang membacakan teks.
  bool get isSpeaking;

  /// Membacakan [text] sampai selesai, dihentikan, atau gagal.
  ///
  /// Melempar [TtsException] bila mesin TTS tidak tersedia atau gagal.
  Future<void> speak(String text);

  /// Menghentikan bacaan yang sedang berjalan.
  Future<void> stop();

  /// Menghentikan bacaan dan melepaskan sumber daya mesin TTS.
  Future<void> dispose();
}

/// Implementasi [TtsService] memakai plugin `flutter_tts`.
class FlutterTtsService implements TtsService {
  FlutterTtsService({FlutterTts? engine}) : _engine = engine ?? FlutterTts();

  static const String _language = 'id-ID';

  /// Batas aman di bawah batas Android (~4000 karakter).
  static const int _maxSpeechLength = 3500;

  final FlutterTts _engine;
  bool _isSpeaking = false;
  bool _initialized = false;
  bool _disposed = false;
  bool _awaitSpeakSupported = false;
  int _runId = 0;
  Completer<void>? _finishCompleter;
  Completer<void>? _errorCompleter;

  @override
  bool get isSpeaking => _isSpeaking;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    if (_disposed) {
      throw const TtsException('Layanan suara sudah ditutup.');
    }
    try {
      final available = await _engine.isLanguageAvailable(_language);
      if (!_isAvailable(available)) {
        throw const TtsException(
          'Bahasa Indonesia belum tersedia di mesin Text-to-Speech perangkat ini.',
        );
      }
      await _engine.setLanguage(_language);
      await _engine.setSpeechRate(0.5);
      await _engine.setPitch(1.0);
      await _engine.setVolume(1.0);
      try {
        await _engine.awaitSpeakCompletion(true);
        _awaitSpeakSupported = true;
      } catch (_) {
        _awaitSpeakSupported = false;
      }
      _engine.setCompletionHandler(_completeFinish);
      _engine.setCancelHandler(_completeFinish);
      _engine.setErrorHandler(_handleError);
      _initialized = true;
    } on TtsException {
      rethrow;
    } on MissingPluginException {
      throw const TtsException('Fitur suara tidak tersedia di perangkat ini.');
    } on PlatformException catch (error) {
      throw TtsException(
        'Mesin Text-to-Speech tidak dapat digunakan'
        '${error.message != null ? ': ${error.message}' : '.'}',
      );
    } catch (_) {
      throw const TtsException(
        'Mesin Text-to-Speech tidak ditemukan di perangkat ini.',
      );
    }
  }

  static bool _isAvailable(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.toLowerCase();
      return normalized == 'true' || normalized == '1';
    }
    return false;
  }

  void _completeFinish() {
    final completer = _finishCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  void _handleError(dynamic message) {
    final completer = _errorCompleter;
    if (completer != null && !completer.isCompleted) {
      final detail = message?.toString().trim() ?? '';
      completer.completeError(
        TtsException(
          detail.isEmpty
              ? 'Gagal membacakan berita. Coba lagi.'
              : 'Gagal membacakan berita: $detail',
        ),
      );
    }
  }

  Future<void> _speakChunk(String chunk) async {
    final finish = Completer<void>();
    final error = Completer<void>();
    _finishCompleter = finish;
    _errorCompleter = error;

    try {
      unawaited(
        _engine
            .speak(chunk)
            .then(
              (result) {
                if (_awaitSpeakSupported || result == 0 || result == false) {
                  _completeFinish();
                }
              },
              onError: (Object errorObject, StackTrace stackTrace) {
                if (!error.isCompleted) {
                  error.completeError(
                    TtsException(
                      errorObject is PlatformException
                          ? 'Mesin Text-to-Speech gagal membacakan berita.'
                          : 'Gagal membacakan berita. Coba lagi.',
                    ),
                    stackTrace,
                  );
                }
              },
            ),
      );
      await Future.any<void>([finish.future, error.future]);
    } finally {
      if (identical(_finishCompleter, finish)) _finishCompleter = null;
      if (identical(_errorCompleter, error)) _errorCompleter = null;
    }
  }

  @override
  Future<void> speak(String text) async {
    await _ensureInitialized();
    final clean = text.trim();
    if (clean.isEmpty) {
      throw const TtsException('Teks berita belum tersedia untuk dibacakan.');
    }
    if (_isSpeaking) {
      await stop();
    }

    final chunks = splitTextForSpeech(clean, maxLength: _maxSpeechLength);
    if (chunks.isEmpty) {
      throw const TtsException('Teks berita belum tersedia untuk dibacakan.');
    }

    final runId = ++_runId;
    _isSpeaking = true;
    try {
      for (final chunk in chunks) {
        if (_disposed || runId != _runId) break;
        await _speakChunk(chunk);
      }
    } on TtsException {
      rethrow;
    } on MissingPluginException {
      throw const TtsException('Fitur suara tidak tersedia di perangkat ini.');
    } on PlatformException catch (error) {
      throw TtsException(
        'Mesin Text-to-Speech gagal membacakan berita'
        '${error.message != null ? ': ${error.message}' : '.'}',
      );
    } finally {
      if (runId == _runId) {
        _isSpeaking = false;
        _finishCompleter = null;
        _errorCompleter = null;
      }
    }
  }

  @override
  Future<void> stop() async {
    _runId++;
    _isSpeaking = false;
    _completeFinish();
    try {
      await _engine.stop();
    } catch (_) {
      // Abaikan: stop tidak boleh membuat aplikasi crash.
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await stop();
    _engine.setCompletionHandler(() {});
    _engine.setCancelHandler(() {});
    _engine.setErrorHandler((_) {});
  }
}
