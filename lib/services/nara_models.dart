import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// A downloadable ONNX bundle that runs on the phone.
class NaraModelSpec {
  final String id;
  final String engine; // asr | tts
  final String? voice; // speaker label for TTS voices
  final String title;
  final String detail;
  final String archiveUrl;
  final String? extraUrl;
  final String? extraName;
  final double sizeMb;
  final double extraMb;

  const NaraModelSpec({
    required this.id,
    required this.engine,
    this.voice,
    required this.title,
    required this.detail,
    required this.archiveUrl,
    this.extraUrl,
    this.extraName,
    required this.sizeMb,
    this.extraMb = 0,
  });

  double get totalMb => sizeMb + extraMb;

  String get fileName => archiveUrl.split('/').last;
}

class WhisperPaths {
  final String encoder;
  final String decoder;
  final String tokens;
  const WhisperPaths(this.encoder, this.decoder, this.tokens);
}

class PiperPaths {
  final String model;
  final String tokens;
  final String lexicon;
  const PiperPaths(this.model, this.tokens, this.lexicon);
}

/// Downloads and stores the Nara ONNX models (Whisper for Nara sar
/// transcription, Piper for Nara v1 narration) in the app documents folder.
class NaraModels {
  static const String whisperId = 'nara_sar_whisper_tiny';
  static const String piperId = 'nara_v1_piper_amy';

  static const String _lexiconUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/lexicon-en-us.txt';

  static List<NaraModelSpec> _piperVoices() => [
        const NaraModelSpec(
          id: piperId,
          engine: 'tts',
          voice: 'Amy · US English',
          title: 'Nara v1 · Amy (US)',
          detail: 'Warm English narration voice, on the phone.',
          archiveUrl:
              'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-en_US-amy-low-int8.tar.bz2',
          extraUrl: _lexiconUrl,
          extraName: 'lexicon-en-us.txt',
          sizeMb: 20.1,
          extraMb: 6.0,
        ),
        const NaraModelSpec(
          id: 'nara_v1_piper_lessac',
          engine: 'tts',
          voice: 'Lessac · US English',
          title: 'Nara v1 · Lessac (US)',
          detail: 'Clear documentary narrator voice, on the phone.',
          archiveUrl:
              'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-en_US-lessac-medium-int8.tar.bz2',
          extraUrl: _lexiconUrl,
          extraName: 'lexicon-en-us.txt',
          sizeMb: 20.1,
          extraMb: 6.0,
        ),
        const NaraModelSpec(
          id: 'nara_v1_piper_ryan',
          engine: 'tts',
          voice: 'Ryan · US English',
          title: 'Nara v1 · Ryan (US)',
          detail: 'Deep movie-trailer voice, on the phone.',
          archiveUrl:
              'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-en_US-ryan-medium-int8.tar.bz2',
          extraUrl: _lexiconUrl,
          extraName: 'lexicon-en-us.txt',
          sizeMb: 20.1,
          extraMb: 6.0,
        ),
        const NaraModelSpec(
          id: 'nara_v1_piper_cori',
          engine: 'tts',
          voice: 'Cori · UK English',
          title: 'Nara v1 · Cori (UK)',
          detail: 'British female narration voice, on the phone.',
          archiveUrl:
              'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-en_GB-cori-medium-int8.tar.bz2',
          extraUrl: _lexiconUrl,
          extraName: 'lexicon-en-us.txt',
          sizeMb: 20.1,
          extraMb: 6.0,
        ),
        const NaraModelSpec(
          id: 'nara_v1_piper_alan',
          engine: 'tts',
          voice: 'Alan · UK English',
          title: 'Nara v1 · Alan (UK)',
          detail: 'British male narration voice, on the phone.',
          archiveUrl:
              'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-en_GB-alan-medium-int8.tar.bz2',
          extraUrl: _lexiconUrl,
          extraName: 'lexicon-en-us.txt',
          sizeMb: 20.1,
          extraMb: 6.0,
        ),
      ];

  static final List<NaraModelSpec> catalog = [
    const NaraModelSpec(
      id: whisperId,
      engine: 'asr',
      title: 'Nara sar · Whisper tiny ONNX',
      detail: 'Movie audio → SRT subtitles, on the phone (multilingual).',
      archiveUrl:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-whisper-tiny.tar.bz2',
      sizeMb: 110.8,
    ),
    ..._piperVoices(),
  ];

  static List<NaraModelSpec> get piperCatalog =>
      catalog.where((spec) => spec.engine == 'tts').toList();

  static NaraModelSpec? specFor(String id) {
    for (final spec in catalog) {
      if (spec.id == id) return spec;
    }
    return null;
  }

  final Directory? rootOverride;
  final Map<String, bool> _installed = {};

  NaraModels({this.rootOverride});

  Future<Directory> _root() async {
    final override = rootOverride;
    if (override != null) return override;
    final base = await getApplicationDocumentsDirectory();
    return Directory('${base.path}/NaraModels');
  }

  Future<Directory> _dirFor(String id) async {
    final root = await _root();
    return Directory('${root.path}/$id');
  }

  Future<void> refresh() async {
    for (final spec in catalog) {
      _installed[spec.id] = await _checkInstalled(spec.id);
    }
  }

  bool isInstalled(String id) => _installed[id] == true;

  Future<bool> _checkInstalled(String id) async {
    final dir = await _dirFor(id);
    if (!await dir.exists()) return false;
    if (id == whisperId) return (await whisperPaths()) != null;
    if (id == piperId) return (await piperPaths()) != null;
    return true;
  }

  Future<WhisperPaths?> whisperPaths() async {
    final dir = await _dirFor(whisperId);
    if (!await dir.exists()) return null;
    String? encoder;
    String? decoder;
    String? tokens;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = entity.path.split('/').last;
      if (name.endsWith('encoder.int8.onnx')) encoder = entity.path;
      if (name.endsWith('decoder.int8.onnx')) decoder = entity.path;
      if (name.endsWith('tokens.txt')) tokens = entity.path;
    }
    if (encoder != null && decoder != null && tokens != null) {
      return WhisperPaths(encoder, decoder, tokens);
    }
    return null;
  }

  Future<PiperPaths?> piperPaths([String? id]) async {
    final voiceId = id ?? piperId;
    final dir = await _dirFor(voiceId);
    if (!await dir.exists()) return null;
    String? model;
    String? tokens;
    String? lexicon;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = entity.path.split('/').last;
      if (name.endsWith('.onnx')) model = entity.path;
      if (name == 'tokens.txt') tokens = entity.path;
      if (name.startsWith('lexicon') && name.endsWith('.txt')) {
        lexicon = entity.path;
      }
    }
    if (lexicon == null) {
      final shared = File('${dir.parent.path}/lexicon-en-us.txt');
      if (await shared.exists()) lexicon = shared.path;
    }
    if (model != null && tokens != null && lexicon != null) {
      return PiperPaths(model, tokens, lexicon);
    }
    return null;
  }

  Future<void> delete(String id) async {
    final dir = await _dirFor(id);
    if (await dir.exists()) await dir.delete(recursive: true);
    _installed[id] = false;
  }

  /// Downloads the model bundle and unpacks only the ONNX files the runtime
  /// needs. [onProgress] reports 0..1 as bytes arrive and unpack.
  Future<void> download(NaraModelSpec spec,
      {void Function(double)? onProgress}) async {
    final dir = await _dirFor(spec.id);
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    final tmpDir = Directory('${dir.parent.path}/.tmp_${spec.id}');
    if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
    await tmpDir.create(recursive: true);
    final tgz = File('${tmpDir.path}/${spec.fileName}');
    try {
      final client = http.Client();
      try {
        final res =
            await client.send(http.Request('GET', Uri.parse(spec.archiveUrl)));
        if (res.statusCode != 200) {
          throw Exception('download-${res.statusCode}');
        }
        final total = res.contentLength ?? 0;
        final sink = tgz.openWrite();
        var received = 0;
        try {
          await for (final chunk in res.stream) {
            sink.add(chunk);
            received += chunk.length;
            if (total > 0) {
              onProgress?.call((received / total).clamp(0.0, 1.0) * 0.85);
            }
          }
        } finally {
          await sink.close();
        }
      } finally {
        client.close();
      }
      onProgress?.call(0.86);
      final tarPath = '${tmpDir.path}/model.tar';
      await Isolate.run(
          () => unpackNaraArchive(tgz.path, tarPath, dir.path, spec.id));
      onProgress?.call(0.95);
      final extraUrl = spec.extraUrl;
      final extraName = spec.extraName;
      if (extraUrl != null && extraName != null) {
        final shared = File('${dir.parent.path}/$extraName');
        if (!await shared.exists()) {
          final res = await http.get(Uri.parse(extraUrl));
          if (res.statusCode != 200) {
            throw Exception('download-${res.statusCode}');
          }
          await shared.writeAsBytes(res.bodyBytes, flush: true);
        }
      }
      onProgress?.call(1);
      _installed[spec.id] = await _checkInstalled(spec.id);
      if (_installed[spec.id] != true) throw Exception('incomplete-model');
    } finally {
      try {
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      } catch (_) {}
    }
  }
}

bool _keepEntry(String id, String name) {
  final spec = NaraModels.specFor(id);
  if (spec == null) return false;
  if (spec.engine == 'asr') {
    return name.endsWith('encoder.int8.onnx') ||
        name.endsWith('decoder.int8.onnx') ||
        name.endsWith('tokens.txt');
  }
  if (spec.engine == 'tts') {
    return name.endsWith('.onnx') || name == 'tokens.txt';
  }
  return false;
}

/// Decompresses the `.tar.bz2` bundle and writes the kept files into [outDir].
/// [modelId] picks which entries the runtime needs.
void unpackNaraArchive(
    String tgzPath, String tarPath, String outDir, String modelId) {
  final compressed = InputFileStream(tgzPath);
  final decompressed = OutputFileStream(tarPath);
  try {
    BZip2Decoder().decodeStream(compressed, decompressed);
  } finally {
    compressed.closeSync();
    decompressed.closeSync();
  }
  final input = InputFileStream(tarPath);
  try {
    final archive = TarDecoder().decodeStream(input, verify: false);
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final name = file.name.split('/').last;
      if (!_keepEntry(modelId, name)) continue;
      final bytes = file.readBytes();
      if (bytes == null) continue;
      File('$outDir/$name').writeAsBytesSync(bytes, flush: false);
    }
  } finally {
    input.closeSync();
  }
}
