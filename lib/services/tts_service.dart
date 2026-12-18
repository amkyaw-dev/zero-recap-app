import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';

class TtsVoice {
  final String name;
  final String locale;
  const TtsVoice(this.name, this.locale);
}

class TtsService {
  FlutterTts? _engine;
  List<TtsVoice> _voices = [];

  List<TtsVoice> get voices => _voices;

  FlutterTts get _tts => _engine ??= FlutterTts();

  Future<List<TtsVoice>> loadVoices() async {
    try {
      final raw = await _tts.getVoices;
      final list = <TtsVoice>[];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            final name = '${item['name'] ?? ''}';
            final locale = '${item['locale'] ?? ''}';
            if (name.isNotEmpty) list.add(TtsVoice(name, locale));
          }
        }
      }
      _voices = list;
    } catch (_) {
      _voices = [];
    }
    return _voices;
  }

  Future<void> speak(
    String text, {
    String? voiceName,
    String? locale,
    double rate = 0.5,
    double pitch = 1.0,
  }) async {
    final completer = Completer<void>();
    try {
      final tts = _tts;
      await tts.awaitSpeakCompletion(true);
      if (locale != null && locale.isNotEmpty) {
        try {
          await tts.setLanguage(locale);
        } catch (_) {}
      }
      if (voiceName != null && voiceName.isNotEmpty) {
        for (final v in _voices) {
          if (v.name == voiceName || v.locale == voiceName) {
            try {
              await tts.setVoice({'name': v.name, 'locale': v.locale});
            } catch (_) {}
            break;
          }
        }
      }
      try {
        await tts.setSpeechRate(rate.clamp(0.2, 1.0));
      } catch (_) {}
      try {
        await tts.setPitch(pitch.clamp(0.5, 2.0));
      } catch (_) {}
      tts.setCompletionHandler(() {
        if (!completer.isCompleted) completer.complete();
      });
      tts.setErrorHandler((_) {
        if (!completer.isCompleted) completer.complete();
      });
      tts.setCancelHandler(() {
        if (!completer.isCompleted) completer.complete();
      });
      await tts.speak(text);
      final words =
          text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
      final estimate =
          (words * 460 / rate.clamp(0.5, 2.0)).clamp(4000, 60000).toInt() +
              3000;
      Timer(Duration(milliseconds: estimate), () {
        if (!completer.isCompleted) completer.complete();
      });
      await completer.future;
    } catch (_) {
      if (!completer.isCompleted) completer.complete();
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
