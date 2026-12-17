import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../models.dart';
import 'nara_models.dart';

/// On-device Nara models. Nara sar = Whisper ONNX (movie audio → SRT) and
/// Nara v1 = Piper VITS ONNX (narration WAV), both run locally with
/// sherpa-onnx once the model bundle has been downloaded.
class NaraOnnx {
  static bool _bound = false;

  static Future<void> _ensure() async {
    if (_bound) return;
    await sherpa.initBindingsAsync();
    _bound = true;
  }

  static const int _chunkSeconds = 28;
  static const int _sampleRate = 16000;

  /// Transcribes a 16 kHz mono PCM16 file into SRT text. The file is read in
  /// 28 second windows so long movies stay in a small memory budget.
  static Future<String?> transcribePcm({
    required String pcmPath,
    required WhisperPaths paths,
    required String lang,
    void Function(double)? onProgress,
  }) async {
    await _ensure();
    final file = File(pcmPath);
    if (!await file.exists()) return null;
    final totalBytes = await file.length();
    if (totalBytes < 2) return '';

    final config = sherpa.OfflineRecognizerConfig(
      model: sherpa.OfflineModelConfig(
        whisper: sherpa.OfflineWhisperModelConfig(
          encoder: paths.encoder,
          decoder: paths.decoder,
          language: lang == 'my' ? 'my' : 'en',
          task: 'transcribe',
          enableTokenTimestamps: true,
        ),
        tokens: paths.tokens,
        numThreads: 2,
        debug: false,
        provider: 'cpu',
      ),
    );
    final recognizer = await sherpa.OfflineRecognizer.createAsync(config);
    final cues = <Cue>[];
    final raf = await file.open();
    try {
      var consumed = 0;
      var sampleOffset = 0;
      while (consumed < totalBytes) {
        final bytes = await raf.read(_chunkSeconds * _sampleRate * 2);
        if (bytes.isEmpty) break;
        final count = bytes.length ~/ 2;
        final bd = ByteData.sublistView(Uint8List.fromList(bytes));
        final samples = Float32List(count);
        for (var i = 0; i < count; i++) {
          samples[i] = bd.getInt16(i * 2, Endian.little) / 32768.0;
        }
        final stream = recognizer.createStream();
        stream.acceptWaveform(samples: samples, sampleRate: _sampleRate);
        recognizer.decode(stream);
        final result = recognizer.getResult(stream);
        stream.free();
        _collectCues(
          result.tokens,
          result.timestamps,
          result.text,
          sampleOffset / _sampleRate,
          count / _sampleRate,
          cues,
        );
        sampleOffset += count;
        consumed += bytes.length;
        onProgress?.call((consumed / totalBytes).clamp(0.0, 1.0));
      }
    } finally {
      await raf.close();
      recognizer.free();
    }
    if (cues.isEmpty) return '';
    return cuesToSrt(cues);
  }

  static void _collectCues(
    List<String> tokens,
    List<double> timestamps,
    String text,
    double offset,
    double chunkDuration,
    List<Cue> out,
  ) {
    final words = <_Word>[];
    if (tokens.isNotEmpty && timestamps.length == tokens.length) {
      for (var i = 0; i < tokens.length; i++) {
        final raw = tokens[i];
        if (raw.trim().isEmpty) continue;
        final startsWord = raw.startsWith(' ') || words.isEmpty;
        if (startsWord) {
          words.add(_Word(raw.trim(), timestamps[i], timestamps[i]));
        } else {
          final w = words.last;
          w.text = '${w.text}$raw';
          w.end = timestamps[i];
        }
      }
    }
    if (words.isEmpty) {
      final sentences = _splitSentences(text.trim());
      if (sentences.isEmpty) return;
      final totalChars = sentences.fold<int>(0, (sum, s) => sum + s.length + 4);
      var t = offset;
      for (final sentence in sentences) {
        final dur =
            chunkDuration * ((sentence.length + 4) / totalChars).clamp(0.05, 1);
        out.add(Cue(
          start: _round(t),
          end: _round((t + dur).clamp(t + 0.4, offset + chunkDuration)),
          text: sentence,
        ));
        t += dur;
      }
      return;
    }

    final chunkEnd = offset + chunkDuration;
    var cueWords = <_Word>[];
    var cueStart = words.first.start;
    void flush() {
      if (cueWords.isEmpty) return;
      final content = _joinWords(cueWords);
      final start = offset + cueStart;
      final end = offset + cueWords.last.end + 0.35;
      if (content.isNotEmpty) {
        out.add(Cue(
          start: _round(start),
          end: _round(end.clamp(start + 0.4, chunkEnd)),
          text: content,
        ));
      }
      cueWords = [];
    }

    for (final word in words) {
      if (cueWords.isNotEmpty) {
        final prev = cueWords.last;
        final textLen = _joinWords(cueWords).length;
        final gap = word.start - prev.end;
        final span = word.end - cueStart;
        final endsSentence = RegExp(r'[.!?။]$').hasMatch(prev.text.trim());
        if (gap > 0.9 ||
            span > 5.5 ||
            textLen > 78 ||
            (endsSentence && textLen > 14)) {
          flush();
          cueStart = word.start;
        }
      } else {
        cueStart = word.start;
      }
      cueWords.add(word);
    }
    flush();
  }

  static String _joinWords(List<_Word> words) {
    final buffer = StringBuffer();
    for (final w in words) {
      if (buffer.isNotEmpty) buffer.write(' ');
      buffer.write(w.text);
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static List<String> _splitSentences(String text) {
    if (text.isEmpty) return const [];
    final parts = text
        .split(RegExp(r'(?<=[.!?။])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return [text];
    return parts;
  }

  static double _round(double v) => (v * 100).round() / 100;

  /// Synthesises narration with the on-device Piper voice and writes a WAV.
  /// Returns null when the model produces no audio.
  static Future<String?> synthesizeToWav({
    required String text,
    required PiperPaths paths,
    String? outputPath,
    int sid = 0,
    double speed = 1.0,
    void Function(double)? onProgress,
  }) async {
    await _ensure();
    final clean = text.trim();
    if (clean.isEmpty) return null;
    final config = sherpa.OfflineTtsConfig(
      model: sherpa.OfflineTtsModelConfig(
        vits: sherpa.OfflineTtsVitsModelConfig(
          model: paths.model,
          tokens: paths.tokens,
          lexicon: paths.lexicon,
        ),
        numThreads: 2,
        debug: false,
        provider: 'cpu',
      ),
      maxNumSentences: 1,
    );
    final tts = sherpa.OfflineTts(config);
    try {
      final audio = tts.generate(text: clean, sid: sid, speed: speed);
      if (audio.samples.isEmpty || audio.sampleRate <= 0) return null;
      final path = outputPath ?? await _tempWavPath();
      await _writeWav(path, audio.samples, audio.sampleRate);
      onProgress?.call(1);
      return path;
    } finally {
      tts.free();
    }
  }

  static Future<String> _tempWavPath() async {
    try {
      final dir = await getTemporaryDirectory();
      return '${dir.path}/zero-recap-nara-${DateTime.now().millisecondsSinceEpoch}.wav';
    } catch (_) {
      return '${Directory.systemTemp.path}/zero-recap-nara-${DateTime.now().millisecondsSinceEpoch}.wav';
    }
  }

  static Future<void> _writeWav(
      String path, Float32List samples, int sampleRate) async {
    final dataLen = samples.length * 2;
    final header = ByteData(44);
    void writeStr(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        header.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    writeStr(0, 'RIFF');
    header.setUint32(4, 36 + dataLen, Endian.little);
    writeStr(8, 'WAVE');
    writeStr(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    writeStr(36, 'data');
    header.setUint32(40, dataLen, Endian.little);

    final pcm = ByteData(dataLen);
    for (var i = 0; i < samples.length; i++) {
      final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
      pcm.setInt16(i * 2, v, Endian.little);
    }
    final builder = BytesBuilder(copy: false);
    builder.add(header.buffer.asUint8List());
    builder.add(pcm.buffer.asUint8List());
    await File(path).writeAsBytes(builder.toBytes(), flush: true);
  }

  /// True when the text can be spoken by the English Piper voice.
  static bool canSpeakLocally(String text) =>
      RegExp(r'[\u1000-\u109F]').hasMatch(text) == false;
}

class _Word {
  String text;
  final double start;
  double end;
  _Word(this.text, this.start, this.end);
}
