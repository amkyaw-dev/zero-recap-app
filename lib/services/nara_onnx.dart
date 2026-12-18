// ignore_for_file: implementation_imports

import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:onnxruntime/onnxruntime.dart';
import 'package:onnxruntime/src/bindings/onnxruntime_bindings_generated.dart'
    as bg;
import 'package:path_provider/path_provider.dart';

import '../models.dart';
import 'nara_frontend.dart';
import 'nara_models.dart';

bool _ortReady = false;

void _ensureOrt() {
  if (_ortReady) return;
  OrtEnv.instance.init();
  _ortReady = true;
}

int _elementCount(OrtValue value) {
  final api = OrtEnv.instance.ortApiPtr;
  final infoPtrPtr = calloc<ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>>();
  try {
    final status = api.ref.GetTensorTypeAndShape.asFunction<
            bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtValue>,
                ffi.Pointer<ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>>)>()(
        ffi.Pointer.fromAddress(value.address), infoPtrPtr);
    OrtStatus.checkOrtStatus(status);
    final infoPtr = infoPtrPtr.value;
    final countPtr = calloc<ffi.Size>();
    try {
      final st = api.ref.GetTensorShapeElementCount.asFunction<
          bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>,
              ffi.Pointer<ffi.Size>)>()(infoPtr, countPtr);
      OrtStatus.checkOrtStatus(st);
      final n = countPtr.value;
      api.ref.ReleaseTensorTypeAndShapeInfo.asFunction<
          void Function(ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>)>()(infoPtr);
      return n;
    } finally {
      calloc.free(countPtr);
    }
  } finally {
    calloc.free(infoPtrPtr);
  }
}

List<int> _shapeOf(OrtValue value) {
  final api = OrtEnv.instance.ortApiPtr;
  final infoPtrPtr = calloc<ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>>();
  try {
    final status = api.ref.GetTensorTypeAndShape.asFunction<
            bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtValue>,
                ffi.Pointer<ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>>)>()(
        ffi.Pointer.fromAddress(value.address), infoPtrPtr);
    OrtStatus.checkOrtStatus(status);
    final infoPtr = infoPtrPtr.value;
    final countPtr = calloc<ffi.Size>();
    try {
      final st = api.ref.GetDimensionsCount.asFunction<
          bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>,
              ffi.Pointer<ffi.Size>)>()(infoPtr, countPtr);
      OrtStatus.checkOrtStatus(st);
      final n = countPtr.value;
      final dimsPtr = calloc<ffi.Int64>(n);
      try {
        final st2 = api.ref.GetDimensions.asFunction<
            bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtTensorTypeAndShapeInfo>,
                ffi.Pointer<ffi.Int64>, int)>()(infoPtr, dimsPtr, n);
        OrtStatus.checkOrtStatus(st2);
        return [for (var i = 0; i < n; i++) dimsPtr[i]];
      } finally {
        calloc.free(dimsPtr);
      }
    } finally {
      calloc.free(countPtr);
    }
  } finally {
    calloc.free(infoPtrPtr);
  }
}

/// Copies a float tensor's raw values straight out of ONNX Runtime memory.
Float32List _floatTensor(OrtValue value) {
  final total = _elementCount(value);
  final dataPtrPtr = calloc<ffi.Pointer<ffi.Float>>();
  try {
    final status = OrtEnv.instance.ortApiPtr.ref.GetTensorMutableData
            .asFunction<
                bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtValue>,
                    ffi.Pointer<ffi.Pointer<ffi.Void>>)>()(
        ffi.Pointer.fromAddress(value.address), dataPtrPtr.cast());
    OrtStatus.checkOrtStatus(status);
    return Float32List.fromList(dataPtrPtr.value.asTypedList(total));
  } finally {
    calloc.free(dataPtrPtr);
  }
}

/// Copies an int64 tensor's raw values straight out of ONNX Runtime memory.
Int64List _int64Tensor(OrtValue value) {
  final total = _elementCount(value);
  final dataPtrPtr = calloc<ffi.Pointer<ffi.Int64>>();
  try {
    final status = OrtEnv.instance.ortApiPtr.ref.GetTensorMutableData
            .asFunction<
                bg.OrtStatusPtr Function(ffi.Pointer<bg.OrtValue>,
                    ffi.Pointer<ffi.Pointer<ffi.Void>>)>()(
        ffi.Pointer.fromAddress(value.address), dataPtrPtr.cast());
    OrtStatus.checkOrtStatus(status);
    return Int64List.fromList(dataPtrPtr.value.asTypedList(total));
  } finally {
    calloc.free(dataPtrPtr);
  }
}

/// `np.repeat(tensor, repeats, axis=2)` for a [rows] x [cols] tensor stored
/// row-major. Each column k is emitted `repeats[k]` times.
Float32List _repeatCols(
    Float32List src, int rows, int cols, Int64List repeats) {
  var total = 0;
  for (var k = 0; k < cols; k++) {
    total += repeats[k].toInt();
  }
  final out = Float32List(rows * total);
  var offset = 0;
  for (var k = 0; k < cols; k++) {
    final count = repeats[k].toInt();
    if (count <= 0) continue;
    for (var r = 0; r < rows; r++) {
      final value = src[r * cols + k];
      var base = r * total + offset;
      for (var i = 0; i < count; i++) {
        out[base + i] = value;
      }
    }
    offset += count;
  }
  return out;
}

/// On-device Nara models. Nara sar = Nara SAR (movie audio -> SRT) and
/// Nara v1 = Nara Mini v1 (narration WAV), both run locally with ONNX Runtime
/// once the model bundles have been downloaded from Hugging Face.
class NaraOnnx {
  static bool _envReady = false;
  static String? _cachedTtsVoice;
  static OrtSession? _encoder;
  static OrtSession? _decoder;
  static Map<String, int>? _vocab;
  static List<Float32List> _styles = [];
  static List<int> _centers = [];

  static void _ensure() {
    if (_envReady) return;
    _ensureOrt();
    _envReady = true;
  }

  /// Loads (and caches) the encoder/decoder sessions for [paths].
  static Future<void> _warmTts(NaraVoicePaths paths) async {
    if (_cachedTtsVoice == paths.identity) return;
    await _releaseTts();
    _ensure();
    final options = OrtSessionOptions()
      ..setIntraOpNumThreads(2)
      ..setSessionGraphOptimizationLevel(GraphOptimizationLevel.ortEnableAll);
    _encoder = OrtSession.fromFile(File(paths.encoder), options);
    _decoder = OrtSession.fromFile(File(paths.decoder), options);
    final meta = jsonDecode(await File(paths.voiceJson).readAsString())
        as Map<String, dynamic>;
    final vocabMap = meta['vocab'] as Map<String, dynamic>;
    _vocab = {};
    vocabMap.forEach((k, v) => _vocab![k] = (v as num).toInt());
    _styles = [];
    for (final row in meta['styles'] as List<dynamic>) {
      _styles.add(Float32List.fromList(
          (row as List<dynamic>).map((e) => (e as num).toDouble()).toList()));
    }
    _centers = ((meta['centers'] as List<dynamic>)
        .map((e) => (e as num).toInt())).toList();
    _cachedTtsVoice = paths.identity;
  }

  static Future<void> _releaseTts() async {
    try {
      _encoder?.release();
      _decoder?.release();
    } catch (_) {}
    _encoder = null;
    _decoder = null;
    _vocab = null;
    _styles = [];
    _centers = [];
    _cachedTtsVoice = null;
  }

  /// The Nara v1 voice speaks Burmese and English, so local speech is always
  /// available once its model is installed.
  static bool canSpeakLocally(String text) => true;

  /// Synthesises narration with the on-device Nara Mini v1 voice and writes a
  /// 24 kHz mono WAV. Returns the WAV path, or null when no audio was made.
  static Future<String?> synthesizeToWav({
    required String text,
    required NaraVoicePaths paths,
    String? outputPath,
    void Function(double)? onProgress,
  }) async {
    await NaraFrontend.ensureLoaded();
    await _warmTts(paths);
    final clean = text.trim();
    if (clean.isEmpty) return null;
    final vocab = _vocab!;
    final pieces = NaraFrontend.splitSpeech(clean);
    final audioChunks = <Float32List>[];
    for (var i = 0; i < pieces.length; i++) {
      final piece = pieces[i];
      final chars = NaraFrontend.prepare(piece);
      final tokens = NaraFrontend.tokensFor(chars, vocab);
      if (tokens.isEmpty) continue;
      if (tokens.length > 508) {
        final half = tokens.length ~/ 2;
        final a = await _synthTokens(tokens.sublist(0, half));
        final b = await _synthTokens(tokens.sublist(half));
        audioChunks.addAll(a);
        audioChunks.addAll(b);
      } else {
        final audio = await _synthTokens(tokens);
        audioChunks.addAll(audio);
      }
      onProgress?.call(((i + 1) / pieces.length).clamp(0.0, 1.0));
    }
    if (audioChunks.isEmpty) return null;
    var totalLen = 0;
    for (final chunk in audioChunks) {
      totalLen += chunk.length;
    }
    totalLen += (audioChunks.length - 1) * 4800;
    final samples = Float32List(totalLen);
    var offset = 0;
    for (var i = 0; i < audioChunks.length; i++) {
      if (i > 0) offset += 4800;
      samples.setAll(offset, audioChunks[i]);
      offset += audioChunks[i].length;
    }
    final path = outputPath ?? await _tempWavPath();
    await _writeWav(path, samples, 24000);
    onProgress?.call(1);
    return path;
  }

  static Future<List<Float32List>> _synthTokens(List<int> tokens) async {
    var minCenter = 1 << 30;
    var styleIndex = 0;
    for (var i = 0; i < _centers.length; i++) {
      final d = (_centers[i] - tokens.length).abs();
      if (d < minCenter) {
        minCenter = d;
        styleIndex = i;
      }
    }
    final style = _styles[styleIndex];
    final tokenRow = Int64List.fromList([0, ...tokens, 0]);

    final encoderInputs = {
      'tokens': OrtValueTensor.createTensorWithDataList(
          tokenRow, [1, tokenRow.length]),
      'style':
          OrtValueTensor.createTensorWithDataList(style, [1, style.length]),
    };
    final encoderOuts = await _run(
      _encoder!,
      encoderInputs,
      const ['durations', 'prosody', 'text'],
    );
    Float32List? prosody;
    Float32List? text;
    Int64List? durations;
    try {
      final durationsValue = encoderOuts[0];
      final prosodyValue = encoderOuts[1];
      final textValue = encoderOuts[2];
      if (durationsValue == null || prosodyValue == null || textValue == null) {
        return const [];
      }
      durations = _int64Tensor(durationsValue);
      final prosodyShape = _shapeOf(prosodyValue);
      final textShape = _shapeOf(textValue);
      final cols = durations.length;
      var sum = 0;
      for (var k = 0; k < cols; k++) {
        sum += durations[k].toInt();
        if (durations[k] < 1 || sum > 20000) return const [];
      }
      final prosodyRows = prosodyShape.length > 2 ? prosodyShape[1] : 0;
      final textRows = textShape.length > 2 ? textShape[1] : 0;
      final rawProsody = _floatTensor(prosodyValue);
      final rawText = _floatTensor(textValue);
      prosody = _repeatCols(rawProsody, prosodyRows, cols, durations);
      text = _repeatCols(rawText, textRows, cols, durations);
    } finally {
      for (final o in encoderOuts) {
        o?.release();
      }
      for (final v in encoderInputs.values) {
        v.release();
      }
    }
    final decoderInputs = {
      'prosody': OrtValueTensor.createTensorWithDataList(
          prosody, [1, 640, prosody.length ~/ 640]),
      'text': OrtValueTensor.createTensorWithDataList(
          text, [1, 512, text.length ~/ 512]),
      'style':
          OrtValueTensor.createTensorWithDataList(style, [1, style.length]),
    };
    final decoderOuts = await _run(
      _decoder!,
      decoderInputs,
      const ['audio'],
    );
    try {
      final audioValue = decoderOuts[0];
      if (audioValue == null) return const [];
      final audio = _floatTensor(audioValue);
      if (audio.length < 2400) return const [];
      for (final s in audio) {
        if (!s.isFinite) return const [];
      }
      return [audio];
    } finally {
      for (final o in decoderOuts) {
        o?.release();
      }
      for (final v in decoderInputs.values) {
        v.release();
      }
    }
  }

  static Future<List<OrtValue?>> _run(
    OrtSession session,
    Map<String, OrtValue> inputs,
    List<String>? outputNames,
  ) async {
    final runOptions = OrtRunOptions();
    try {
      return await session.runAsync(runOptions, inputs, outputNames) ??
          const [];
    } finally {
      runOptions.release();
    }
  }

  // -------------------------------------------------------- Nara SAR path

  /// Transcribes a 16 kHz mono PCM16 file into SRT text with the Nara SAR
  /// model: CTC prefix beam search + bilingual 6-gram LM + Burmese syllable
  /// constraints, running completely on device.
  static Future<String?> transcribePcm({
    required String pcmPath,
    required NaraSarPaths paths,
    required String lang,
    void Function(double)? onProgress,
  }) async {
    _ensure();
    final options = OrtSessionOptions()
      ..setIntraOpNumThreads(2)
      ..setSessionGraphOptimizationLevel(GraphOptimizationLevel.ortEnableAll);
    final acoustic = OrtSession.fromFile(File(paths.acoustic), options);
    final decoder = _NaraSarDecoder(paths);
    try {
      final samples = await _readPcm16Mono(pcmPath);
      if (samples.isEmpty) return '';
      final cues = <_SarCue>[];
      for (final (start, end) in _sarChunks(samples)) {
        final chunk = Float32List.sublistView(samples, start, end);
        final normalized = _normalizeChunk(chunk);
        if (normalized != null) {
          final audioValue = OrtValueTensor.createTensorWithDataList(
              normalized, [1, normalized.length]);
          final outputs = await _run(acoustic, {'audio': audioValue}, null);
          try {
            final logits = outputs[0];
            if (logits != null) {
              final logitsList = _floatTensor(logits);
              final shape = _shapeOf(logits);
              final frames = shape.length > 1 ? shape[1] : 0;
              final text = decoder.decode(logitsList, frames);
              if (text.isNotEmpty) {
                cues.add(_SarCue(
                    start: start / 16000, end: end / 16000, text: text));
              }
            }
          } finally {
            for (final o in outputs) {
              o?.release();
            }
            audioValue.release();
          }
        }
        onProgress?.call((end / samples.length).clamp(0.0, 1.0));
      }
      if (cues.isEmpty) return '';
      return _sarCuesToSrt(cues);
    } finally {
      decoder.dispose();
      acoustic.release();
    }
  }

  static Future<Float32List> _readPcm16Mono(String path) async {
    final bytes = await File(path).readAsBytes();
    final count = bytes.length ~/ 2;
    final bd = ByteData.sublistView(bytes);
    final out = Float32List(count);
    for (var i = 0; i < count; i++) {
      out[i] = bd.getInt16(i * 2, Endian.little) / 32768.0;
    }
    return out;
  }

  static Float32List? _normalizeChunk(Float32List chunk) {
    var nonZero = false;
    for (final s in chunk) {
      if (s.abs() > 1e-5) {
        nonZero = true;
        break;
      }
    }
    if (!nonZero) return null;
    final len = chunk.length;
    var mean = 0.0;
    for (var i = 0; i < len; i++) {
      mean += chunk[i];
    }
    mean /= len;
    var sq = 0.0;
    for (var i = 0; i < len; i++) {
      final v = chunk[i] - mean;
      sq += v * v;
    }
    final scale = math.sqrt(sq / len + 1e-5);
    final out = Float32List(len);
    for (var i = 0; i < len; i++) {
      out[i] = ((chunk[i] - mean) / scale).toDouble();
    }
    return out;
  }

  /// Port of `chunks()` from the Nara SAR runner: 10 second windows split at
  /// quiet points, merging a short trailing fragment into the last window.
  static List<(int, int)> _sarChunks(Float32List samples) {
    final out = <(int, int)>[];
    var start = 0;
    final n = samples.length;
    while (start < n) {
      var end = math.min(start + 160000, n);
      if (end < n) {
        final limit = end;
        var quietest = double.infinity;
        var bestEnd = end;
        for (var at = limit - 32000; at <= limit - 3200; at += 320) {
          if (at < 0 || at + 3200 > n) continue;
          var energy = 0.0;
          for (var k = at; k < at + 3200; k++) {
            energy += samples[k] * samples[k];
          }
          if (energy < quietest) {
            quietest = energy;
            bestEnd = math.max(start + 128000, at + 1600);
          }
        }
        end = bestEnd;
      }
      if (n - end < 4000) end = n;
      out.add((start, end));
      start = end;
    }
    return out;
  }

  static String _sarCuesToSrt(List<_SarCue> cues) {
    final parsed = <Cue>[];
    for (final cue in cues) {
      final sentences = _splitSentences(cue.text);
      if (sentences.isEmpty) continue;
      final totalChars = sentences.fold<int>(0, (sum, s) => sum + s.length + 4);
      final chunkDuration = cue.end - cue.start;
      var t = cue.start;
      for (final sentence in sentences) {
        final dur =
            chunkDuration * ((sentence.length + 4) / totalChars).clamp(0.05, 1);
        final end = (t + dur).clamp(t + 0.4, cue.end);
        parsed.add(Cue(
          start: _round(t),
          end: _round(end),
          text: sentence,
        ));
        t = end;
      }
    }
    return cuesToSrt(parsed);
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
}

class _SarCue {
  final double start;
  final double end;
  final String text;
  _SarCue({required this.start, required this.end, required this.text});
}

/// Parsed `sar.json` for the Nara SAR model.
class _NaraSar {
  final Map<int, String> id2char;
  final int sampleRate;
  final int blankId;
  final int vocabSize;
  final int beam;
  final int topk;
  final double alpha;
  final String checkpoint;

  _NaraSar({
    required this.id2char,
    required this.sampleRate,
    required this.blankId,
    required this.vocabSize,
    required this.beam,
    required this.topk,
    required this.alpha,
    required this.checkpoint,
  });

  factory _NaraSar.loadJson(String path) {
    final json =
        jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
    final id2char = <int, String>{};
    (json['id2char'] as Map<String, dynamic>).forEach((k, v) {
      id2char[int.parse(k)] = v as String;
    });
    return _NaraSar(
      id2char: id2char,
      sampleRate: (json['sampleRate'] as num).toInt(),
      blankId: (json['blankId'] as num).toInt(),
      vocabSize: (json['vocabSize'] as num).toInt(),
      beam: (json['beam'] as num?)?.toInt() ?? 16,
      topk: (json['topk'] as num?)?.toInt() ?? 10,
      alpha: (json['alpha'] as num?)?.toDouble() ?? 0.6,
      checkpoint: (json['checkpoint'] as String?) ?? '',
    );
  }
}

/// The portable NARALM01 bilingual 6-gram language model that ships with the
/// Nara SAR release (5 character history, ARPA values packed in blocks).
class _NaraLm {
  final ByteData _view;
  late final int _start;
  late final int _keyWidth;
  late final Map<String, int> _vocab;
  late final int _unknown;
  late final int _bos;
  late final List<({int offset, int count})> _blocks;
  final Map<String, List<double>> _lookupCache = {};
  final Map<String, (double, List<int>)> _advanceCache = {};
  static const int _cacheLimit = 80000;

  _NaraLm(Uint8List data) : _view = ByteData.sublistView(data) {
    if (data.length < 12 ||
        String.fromCharCodes(data.sublist(0, 8)) != 'NARALM01') {
      throw StateError('Invalid Nara SAR language model');
    }
    final headerLength = _view.getUint32(8, Endian.little);
    final header = jsonDecode(utf8.decode(data.sublist(12, 12 + headerLength)))
        as Map<String, dynamic>;
    _start = 12 + headerLength;
    _keyWidth = (header['keyWidth'] as num).toInt();
    final words =
        (header['vocab'] as List<dynamic>).map((e) => e as String).toList();
    _vocab = {};
    for (var i = 0; i < words.length; i++) {
      _vocab[words[i]] = i;
    }
    _unknown = _vocab['<unk>'] ?? 0;
    _bos = _vocab['<s>'] ?? 0;
    _blocks = (header['blocks'] as List<dynamic>)
        .map((b) => (
              offset: ((b as Map<String, dynamic>)['offset'] as num).toInt(),
              count: (b['count'] as num).toInt(),
            ))
        .toList();
  }

  List<int> bos() => [_bos];

  List<double>? _lookup(List<int> ids) {
    if (ids.isEmpty) return null;
    final order = ids.length;
    if (order > _blocks.length) return null;
    final block = _blocks[order - 1];
    final keyLen = order * _keyWidth;
    final recordSize = keyLen + 8;
    final first = _start + block.offset;
    var low = 0;
    var high = block.count;
    while (low < high) {
      final middle = (low + high) >> 1;
      final at = first + middle * recordSize;
      final cmp = _compareKey(at, ids);
      if (cmp < 0) {
        high = middle;
      } else if (cmp > 0) {
        low = middle + 1;
      } else {
        return [
          _view.getFloat32(at + keyLen, Endian.little),
          _view.getFloat32(at + keyLen + 4, Endian.little)
        ];
      }
    }
    return null;
  }

  int _compareKey(int at, List<int> ids) {
    for (var i = 0; i < ids.length; i++) {
      final bytes = ids[i].toRadixString(16).padLeft(_keyWidth * 2, '0');
      for (var j = 0; j < _keyWidth; j++) {
        final digit = int.parse(bytes.substring(j * 2, j * 2 + 2), radix: 16);
        final other = _view.getUint8(at + i * _keyWidth + j);
        if (digit < other) return -1;
        if (digit > other) return 1;
      }
    }
    return 0;
  }

  String _idsKey(List<int> ids) => ids.join(',');

  (double, List<int>) advance(List<int> state, String char) {
    final word = char == ' ' ? '▁' : char;
    final index = _vocab[word] ?? _unknown;
    var history = List<int>.from(state);
    var backoff = 0.0;
    while (true) {
      final cacheKey = '${_idsKey(history)}|$index';
      final cached = _advanceCache[cacheKey];
      if (cached != null) {
        return (backoff + cached.$1, cached.$2);
      }
      final found = _lookup([...history, index]);
      if (found != null) {
        var nextState = [...state, index];
        if (nextState.length > 5) {
          nextState = nextState.sublist(nextState.length - 5);
        }
        final result = (backoff + found[0], nextState);
        _cacheAdvance(cacheKey, result);
        return result;
      }
      if (history.isEmpty) {
        throw StateError('Missing Nara SAR language-model unigram');
      }
      final context = _lookup(history);
      if (context != null) {
        backoff += context[1];
      }
      history = history.sublist(1);
    }
  }

  void _cacheAdvance(String key, (double, List<int>) value) {
    if (_advanceCache.length > _cacheLimit) _advanceCache.clear();
    _advanceCache[key] = value;
  }
}

/// Burmese syllable structure gate used by the Nara SAR final decoder.
class _NaraSyllableGate {
  static const String _cons = '\u1000-\u1021';
  static const String _indep = '\u1023-\u102A';
  static const String _symbol = '၌၍၎၏';
  static const String _extraCons = '\u103F\u1050-\u1059';
  static const String _medials = 'ျြွှ';
  static const String _tones = '့း';
  static const String _marks = 'ါာိီုူေဲံ့းျြွှ်္';
  static const String _onset = '$_cons$_indep$_symbol$_extraCons';
  static const String _asat = '်';
  static const int _maxSyl = 10;

  static final RegExp _double = RegExp('([$_marks])\\1');
  static final RegExp _pileup = RegExp('[ုူ]{2,}|[ိီ]{2,}|[ာါ]{2,}|[ေဲ]{2,}');
  static final RegExp _asatPattern =
      RegExp('(?:[$_cons$_extraCons$_indep][$_medials]*|[ာါ])[$_tones]?$_asat');
  static final RegExp _medialOrder = RegExp('ျ?ြ?ွ?ှ?\$');
  static final RegExp _noNucleus =
      RegExp('^[$_onset][$_medials]*$_asat[$_tones]?\$');
  static final RegExp _afterAsat = RegExp('$_asat[$_onset]');
  static final RegExp _policed = RegExp('[$_onsetါ-ှ]');
  static final RegExp _onsetRe = RegExp('[$_onset]');
  static const Set<String> _wordReset = {
    ' ',
    '\t',
    '\n',
    '\r',
    '\u00a0',
    '\u200b',
    '။',
    '၊'
  };

  Set<(String, bool)> startState() => {('', true)};

  bool _marksOk(String s) {
    if (_double.hasMatch(s) || _pileup.hasMatch(s) || _afterAsat.hasMatch(s)) {
      return false;
    }
    if (s.split('်').length - 1 > 2) return false;
    final med = StringBuffer();
    for (final c in s.split('')) {
      if (_medials.contains(c)) med.write(c);
    }
    if (!_medialOrder.hasMatch(med.toString())) return false;
    return true;
  }

  bool _asatOk(String s) {
    var index = -1;
    while (true) {
      index = s.indexOf(_asat, index + 1);
      if (index < 0) break;
      if (!_asatPattern.hasMatch(s.substring(0, index + 1))) return false;
    }
    return true;
  }

  bool syllableOk(String s, bool wordInitial) {
    if (s.isEmpty || s.length > _maxSyl) return false;
    if (!_onsetRe.hasMatch(s[0])) return false;
    if (s.endsWith('္')) return false;
    if (!_marksOk(s) || !_asatOk(s)) return false;
    if (wordInitial && _noNucleus.hasMatch(s)) return false;
    return true;
  }

  Set<(String, bool)>? step(Set<(String, bool)> states, String ch) {
    if (!_policed.hasMatch(ch)) {
      final canBreak = states.any((b) => b.$1 == '' || _done(b.$1, b.$2));
      if (!canBreak) return null;
      return {('', _wordReset.contains(ch))};
    }
    final next = <(String, bool)>{};
    for (final (buffer, wordInitial) in states) {
      final grown = buffer + ch;
      if (_feasible(grown, wordInitial)) next.add((grown, wordInitial));
      final newWord = buffer == '' ? wordInitial : false;
      if ((buffer.isEmpty || _done(buffer, wordInitial)) &&
          _feasible(ch, newWord)) {
        next.add((ch, newWord));
      }
    }
    return next.isEmpty ? null : next;
  }

  bool canFinish(Set<(String, bool)> states) {
    return states.any((b) => b.$1 == '' || _done(b.$1, b.$2));
  }

  bool _feasible(String s, bool wordInitial) {
    if (s.length > _maxSyl || !_marksOk(s) || !_asatOk(s)) return false;
    if (!_onsetRe.hasMatch(s[0])) return false;
    return true;
  }

  bool _done(String s, bool wordInitial) {
    return syllableOk(s, wordInitial);
  }
}

class _BeamEntry {
  double pb;
  double pnb;
  double lmScore;
  List<int> lmState;
  Set<(String, bool)> csState;

  _BeamEntry({
    required this.pb,
    required this.pnb,
    required this.lmScore,
    required this.lmState,
    required this.csState,
  });
}

/// Port of the Nara SAR final decoder (`sar_decoder.py`): CTC prefix beam
/// search with the bilingual 6-gram LM and Burmese syllable constraints.
class _NaraSarDecoder {
  final _NaraSar _sar;
  final _NaraLm _lm;
  final _NaraSyllableGate _gate = _NaraSyllableGate();

  _NaraSarDecoder(NaraSarPaths paths)
      : _sar = _NaraSar.loadJson(paths.sarJson),
        _lm = _NaraLm(File(paths.lm).readAsBytesSync().sublist(0)) {
    _verify();
  }

  void _verify() {
    if (_sar.sampleRate != 16000 ||
        _sar.blankId != 0 ||
        _sar.checkpoint != 'run3-step_6000') {
      throw StateError('This decoder requires the matching Nara SAR model');
    }
  }

  double _logsum(double a, double b) {
    if (a == double.negativeInfinity) return b;
    if (b == double.negativeInfinity) return a;
    final high = a > b ? a : b;
    return high + math.log(math.exp(a - high) + math.exp(b - high));
  }

  String decode(Float32List logits, int frames) {
    const negInf = double.negativeInfinity;
    var beams = <String, _BeamEntry>{
      '': _BeamEntry(
          pb: 0.0,
          pnb: negInf,
          lmScore: 0.0,
          lmState: _lm.bos(),
          csState: _gate.startState()),
    };
    final vocabSize = _sar.vocabSize;
    final topk = _sar.topk;
    final beam = _sar.beam;
    final alpha = _sar.alpha;
    for (var t = 0; t < frames; t++) {
      final base = t * vocabSize;
      final sorted = List<int>.generate(vocabSize, (i) => i)
        ..sort((a, b) {
          final cmp = logits[base + b].compareTo(logits[base + a]);
          return cmp != 0 ? cmp : a.compareTo(b);
        });
      final candidates = sorted.take(topk).toList();
      final shift = logits[base + candidates[0]];
      final following = <String, _BeamEntry>{};
      _BeamEntry entryFor(String prefix) => following.putIfAbsent(
          prefix,
          () => _BeamEntry(
              pb: negInf,
              pnb: negInf,
              lmScore: 0.0,
              lmState: const [],
              csState: const {}));
      for (final entry in beams.entries.toList()) {
        final prefix = entry.key;
        final e = entry.value;
        final total = _logsum(e.pb, e.pnb);
        final last = prefix.isEmpty ? null : prefix[prefix.length - 1];
        for (final index in candidates) {
          final lp = logits[base + index] - shift;
          if (index == _sar.blankId) {
            final item = entryFor(prefix);
            item.pb = _logsum(item.pb, total + lp);
            item.lmScore = e.lmScore;
            item.lmState = e.lmState;
            item.csState = e.csState;
            continue;
          }
          final char = _sar.id2char[index];
          if (char == null) continue;
          final nextCs = _gate.step(e.csState, char);
          if (nextCs == null) continue;
          final adv = _lm.advance(e.lmState, char);
          final nextPrefix = '$prefix$char';
          if (char == last) {
            final item = entryFor(prefix);
            item.pnb = _logsum(item.pnb, e.pnb + lp);
            item.lmScore = e.lmScore;
            item.lmState = e.lmState;
            item.csState = e.csState;
            final nextItem = entryFor(nextPrefix);
            nextItem.pnb = _logsum(nextItem.pnb, e.pb + lp);
            nextItem.lmScore = e.lmScore + adv.$1;
            nextItem.lmState = adv.$2;
            nextItem.csState = nextCs;
          } else {
            final nextItem = entryFor(nextPrefix);
            nextItem.pnb = _logsum(nextItem.pnb, total + lp);
            nextItem.lmScore = e.lmScore + adv.$1;
            nextItem.lmState = adv.$2;
            nextItem.csState = nextCs;
          }
        }
      }
      if (following.isEmpty) {
        throw StateError('Nara SAR final decoder has no legal beam');
      }
      final ranked = following.entries.toList()
        ..sort((a, b) {
          final sa = _logsum(a.value.pb, a.value.pnb) + alpha * a.value.lmScore;
          final sb = _logsum(b.value.pb, b.value.pnb) + alpha * b.value.lmScore;
          return sb.compareTo(sa);
        });
      beams = {
        for (final e in ranked.take(beam)) e.key: e.value,
      };
    }
    final legal =
        beams.entries.where((e) => _gate.canFinish(e.value.csState)).toList();
    final pool = legal.isNotEmpty ? legal : beams.entries.toList();
    double scoreOf(_BeamEntry v) => _logsum(v.pb, v.pnb) + alpha * v.lmScore;
    String best = pool.first.key;
    var bestScore = scoreOf(pool.first.value);
    for (final e in pool.skip(1)) {
      final s = scoreOf(e.value);
      if (s > bestScore) {
        bestScore = s;
        best = e.key;
      }
    }
    return best;
  }

  void dispose() {
    _lm._lookupCache.clear();
    _lm._advanceCache.clear();
  }
}
