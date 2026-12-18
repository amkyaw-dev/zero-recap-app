import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// A single file inside a downloadable Nara ONNX bundle.
class NaraModelFile {
  final String url;
  final String fileName;
  final double sizeMb;

  const NaraModelFile({
    required this.url,
    required this.fileName,
    required this.sizeMb,
  });
}

/// A downloadable ONNX bundle that runs on the phone.
class NaraModelSpec {
  final String id;
  final String engine; // asr | tts
  final String? voice; // display label for TTS voices
  final String title;
  final String detail;
  final List<NaraModelFile> files;

  const NaraModelSpec({
    required this.id,
    required this.engine,
    this.voice,
    required this.title,
    required this.detail,
    required this.files,
  });

  double get totalMb => files.fold<double>(0, (sum, f) => sum + f.sizeMb);
}

/// Paths of the three files that make up one Nara Mini v1 voice.
class NaraVoicePaths {
  final String identity;
  final String encoder;
  final String decoder;
  final String voiceJson;

  const NaraVoicePaths({
    required this.identity,
    required this.encoder,
    required this.decoder,
    required this.voiceJson,
  });
}

/// Paths of the three files that make up the Nara SAR model.
class NaraSarPaths {
  final String sarJson;
  final String lm;
  final String acoustic;

  const NaraSarPaths({
    required this.sarJson,
    required this.lm,
    required this.acoustic,
  });
}

/// Downloads and stores the Nara models (Nara SAR for transcription, Nara
/// Mini v1 for narration) in the app documents folder. All models come from
/// the official Hugging Face releases under Apache-2.0.
class NaraModels {
  static const String sarId = 'nara_sar';
  static const String voiceShoon = 'nara_v1_shoon';
  static const String voiceThazin = 'nara_v1_thazin';
  static const String voiceKobanyar = 'nara_v1_kobanyar';
  static const String voiceHtetmyat = 'nara_v1_htetmyat';

  static const String _hf = 'https://huggingface.co';

  static NaraModelFile _hfFile(
          String repo, String path, String name, double mb) =>
      NaraModelFile(
          url: '$_hf/$repo/resolve/main/$path', fileName: name, sizeMb: mb);

  static List<NaraModelSpec> _ttsVoices() {
    const repo = 'YeeNyunn/nara-mini-v1';
    List<NaraModelFile> voiceFiles(String voice) => [
          _hfFile(repo, 'onnx/$voice/encoder.onnx', 'encoder.onnx', 78.3),
          _hfFile(repo, 'onnx/$voice/decoder.onnx', 'decoder.onnx', 111.7),
          _hfFile(repo, 'onnx/$voice/voice.json', 'voice.json', 0.04),
        ];
    return [
      NaraModelSpec(
        id: voiceShoon,
        engine: 'tts',
        voice: 'Shoon · ရွှန်း',
        title: 'Nara v1 · Shoon (ရွှန်း)',
        detail: 'Nara Mini v1 Burmese/English voice, on the phone.',
        files: voiceFiles('shoon'),
      ),
      NaraModelSpec(
        id: voiceThazin,
        engine: 'tts',
        voice: 'Thazin · သဇင်',
        title: 'Nara v1 · Thazin (သဇင်)',
        detail: 'Nara Mini v1 Burmese/English voice, on the phone.',
        files: voiceFiles('thazin'),
      ),
      NaraModelSpec(
        id: voiceKobanyar,
        engine: 'tts',
        voice: 'Ko Banyar · ကိုဗညား',
        title: 'Nara v1 · Ko Banyar (ကိုဗညား)',
        detail: 'Nara Mini v1 Burmese/English voice, on the phone.',
        files: voiceFiles('ko-banyar'),
      ),
      NaraModelSpec(
        id: voiceHtetmyat,
        engine: 'tts',
        voice: 'Htet Myat · ထက်မြတ်',
        title: 'Nara v1 · Htet Myat (ထက်မြတ်)',
        detail: 'Nara Mini v1 Burmese/English voice, on the phone.',
        files: voiceFiles('htet-myat'),
      ),
    ];
  }

  static final List<NaraModelSpec> catalog = [
    NaraModelSpec(
      id: sarId,
      engine: 'asr',
      title: 'Nara sar · Burmese + English ASR',
      detail:
          'Movie audio → SRT subtitles on the phone. Nara SAR (omniASR CTC fine-tune), offline.',
      files: [
        _hfFile('YeeNyunn/nara-sar', 'sar.json', 'sar.json', 0.18),
        _hfFile('YeeNyunn/nara-sar', 'language.lm', 'language.lm', 83.7),
        _hfFile(
            'YeeNyunn/nara-sar', 'onnx/acoustic.onnx', 'acoustic.onnx', 365.9),
      ],
    ),
    ..._ttsVoices(),
  ];

  static List<NaraModelSpec> get ttsCatalog =>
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
    final spec = specFor(id);
    if (spec == null) return false;
    for (final file in spec.files) {
      final f = File('${dir.path}/${file.fileName}');
      if (!await f.exists() || await f.length() < 100) return false;
    }
    return true;
  }

  Future<NaraVoicePaths?> voicePaths([String? id]) async {
    final voiceId = id ?? voiceShoon;
    final dir = await _dirFor(voiceId);
    if (!await dir.exists()) return null;
    final encoder = File('${dir.path}/encoder.onnx');
    final decoder = File('${dir.path}/decoder.onnx');
    final voiceJson = File('${dir.path}/voice.json');
    if (!await encoder.exists() ||
        !await decoder.exists() ||
        !await voiceJson.exists()) {
      return null;
    }
    return NaraVoicePaths(
      identity: voiceId,
      encoder: encoder.path,
      decoder: decoder.path,
      voiceJson: voiceJson.path,
    );
  }

  Future<NaraSarPaths?> sarPaths() async {
    final dir = await _dirFor(sarId);
    if (!await dir.exists()) return null;
    final sarJson = File('${dir.path}/sar.json');
    final lm = File('${dir.path}/language.lm');
    final acoustic = File('${dir.path}/acoustic.onnx');
    if (!await sarJson.exists() ||
        !await lm.exists() ||
        !await acoustic.exists()) {
      return null;
    }
    return NaraSarPaths(
      sarJson: sarJson.path,
      lm: lm.path,
      acoustic: acoustic.path,
    );
  }

  Future<void> delete(String id) async {
    final dir = await _dirFor(id);
    if (await dir.exists()) await dir.delete(recursive: true);
    _installed[id] = false;
  }

  /// Downloads every file of [spec] with HTTP-range resume and reports
  /// progress as 0..1 in [onProgress].
  Future<void> download(NaraModelSpec spec,
      {void Function(double)? onProgress}) async {
    final dir = await _dirFor(spec.id);
    if (await dir.exists()) await dir.delete(recursive: true);
    await dir.create(recursive: true);
    var downloaded = 0.0;
    for (final file in spec.files) {
      await _downloadTo(file, File('${dir.path}/${file.fileName}'),
          onProgress: (p) {
        onProgress?.call(
            ((downloaded + p * file.sizeMb) / spec.totalMb).clamp(0.0, 1.0));
      });
      downloaded += file.sizeMb;
    }
    onProgress?.call(1);
    _installed[spec.id] = await _checkInstalled(spec.id);
    if (_installed[spec.id] != true) throw Exception('incomplete-model');
  }

  Future<void> _downloadTo(NaraModelFile file, File target,
      {void Function(double)? onProgress}) async {
    final existing = await target.exists() ? await target.length() : 0;
    final client = http.Client();
    try {
      final headers = <String, String>{};
      var resume = false;
      if (existing > 0) {
        headers['Range'] = 'bytes=$existing-';
        resume = true;
      }
      final req = http.Request('GET', Uri.parse(file.url));
      req.headers.addAll(headers);
      final res = await client.send(req);
      if (res.statusCode == 416 && existing > 0) {
        onProgress?.call(1);
        return;
      }
      if (res.statusCode == 206 && resume && existing > 0) {
        final sink = target.openWrite(mode: FileMode.append);
        var received = 0;
        try {
          await for (final chunk in res.stream) {
            sink.add(chunk);
            received += chunk.length;
            final total = existing + (res.contentLength ?? 0);
            if (total > 0) {
              onProgress?.call(
                  ((existing + received) / total).clamp(0.0, 1.0));
            }
          }
        } finally {
          await sink.close();
        }
        return;
      }
      if (res.statusCode != 200) {
        throw Exception('download-${res.statusCode}');
      }
      if (existing > 0 && await target.exists()) {
        await target.delete();
      }
      final total = res.contentLength ?? 0;
      final sink = target.openWrite();
      var received = 0;
      try {
        await for (final chunk in res.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            onProgress?.call((received / total).clamp(0.0, 1.0));
          }
        }
      } finally {
        await sink.close();
      }
    } finally {
      client.close();
    }
  }
}