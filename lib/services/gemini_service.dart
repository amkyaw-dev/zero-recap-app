import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class GeminiTtsResult {
  final Uint8List wavBytes;
  final String mime;
  GeminiTtsResult(this.wavBytes, this.mime);
}

class GeminiService {
  static const String _base =
      'https://generativelanguage.googleapis.com/v1beta/models';
  static const String _uploadBase =
      'https://generativelanguage.googleapis.com/upload/v1beta/files';

  /// Inline request payloads above this size go through the Files API.
  static const int _inlineLimit = 15 * 1024 * 1024;

  static Future<bool> testKey(String apiKey, String model) async {
    final key = apiKey.trim();
    if (key.isEmpty) return false;
    final url = Uri.parse(
        '$_base/$model:generateContent?key=${Uri.encodeQueryComponent(key)}');
    try {
      final res = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': 'Reply with OK'}
                  ]
                }
              ],
            }),
          )
          .timeout(const Duration(seconds: 25));
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  static Future<GeminiTtsResult> tts({
    required String apiKey,
    required String speaker,
    required String text,
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) throw Exception('missing-key');
    final url = Uri.parse(
        '$_base/gemini-2.5-flash-preview-tts:generateContent?key=${Uri.encodeQueryComponent(key)}');
    final res = await http
        .post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': text}
                ]
              }
            ],
            'generationConfig': {
              'responseModalities': ['AUDIO'],
              'speechConfig': {
                'voiceConfig': {
                  'prebuiltVoiceConfig': {'voiceName': speaker}
                }
              }
            }
          }),
        )
        .timeout(const Duration(seconds: 90));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('tts-${res.statusCode}: ${res.body}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final candidates = (data['candidates'] as List?) ?? [];
    Map? audioPart;
    if (candidates.isNotEmpty) {
      final cand = candidates.first as Map;
      final content = cand['content'];
      final parts = content is Map ? (content['parts'] as List? ?? []) : [];
      for (final p in parts) {
        if (p is Map &&
            p['inlineData'] is Map &&
            (p['inlineData'] as Map)['data'] != null) {
          audioPart = p['inlineData'] as Map;
          break;
        }
      }
    }
    if (audioPart == null) throw Exception('no-audio');
    final mime = (audioPart['mimeType'] as String?) ?? 'audio/L16;rate=24000';
    final rateMatch = RegExp(r'rate=(\d+)').firstMatch(mime);
    final sampleRate =
        rateMatch != null ? int.parse(rateMatch.group(1)!) : 24000;
    final pcm = base64Decode(audioPart['data'] as String);
    return GeminiTtsResult(_pcm16ToWav(pcm, sampleRate, 1), 'audio/wav');
  }

  /// Scene/script drafting for "Nara sar": asks Gemini for a JSON list of
  /// scene beats. Returns null on any failure so callers can fall back to the
  /// built-in scene planner.
  static Future<List<Map<String, dynamic>>?> generateScenes({
    required String apiKey,
    required String model,
    required int minutes,
    required String lang,
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) return null;
    final count = (minutes * 6).clamp(6, 60);
    final langName = lang == 'my' ? 'Burmese (Myanmar)' : 'English';
    final prompt = 'You are Nara sar, a movie recap scriptwriter. '
        'Write $count scene beats for a $minutes minute movie recap in $langName. '
        'Reply with ONLY a JSON array; each item is '
        '{"title": "short scene title", "caption": "one or two sentence narration"}. '
        'No markdown, no commentary.';
    final url = Uri.parse(
        '$_base/$model:generateContent?key=${Uri.encodeQueryComponent(key)}');
    try {
      final res = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt}
                  ]
                }
              ],
            }),
          )
          .timeout(const Duration(seconds: 45));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = (data['candidates'] as List?) ?? [];
      if (candidates.isEmpty) return null;
      final parts =
          ((candidates.first as Map)['content'] as Map?)?['parts'] as List? ??
              [];
      final text = parts
          .whereType<Map>()
          .map((p) => p['text'])
          .whereType<String>()
          .join('\n')
          .trim();
      if (text.isEmpty) return null;
      var body = text;
      final fence = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(body);
      if (fence != null) body = fence.group(1)!.trim();
      final start = body.indexOf('[');
      final end = body.lastIndexOf(']');
      if (start < 0 || end <= start) return null;
      final parsed = jsonDecode(body.substring(start, end + 1));
      if (parsed is! List) return null;
      final scenes = parsed
          .whereType<Map>()
          .map((m) => <String, dynamic>{
                'title': '${m['title'] ?? ''}'.trim(),
                'caption': '${m['caption'] ?? ''}'.trim(),
              })
          .where((m) => (m['title'] as String).isNotEmpty)
          .toList();
      return scenes.isEmpty ? null : scenes;
    } catch (_) {
      return null;
    }
  }

  /// "Nara sar" subtitles: transcribes the speech in a movie audio track into
  /// SRT text. Small files are sent inline, larger ones through the Files API.
  /// Returns null on any failure or when the audio has no speech.
  static Future<String?> transcribeToSrt({
    required String apiKey,
    required String model,
    required String audioPath,
    required String mime,
    String lang = 'en',
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) return null;
    final file = File(audioPath);
    if (!await file.exists()) return null;
    final langName = lang == 'my' ? 'Burmese (Myanmar)' : 'English';
    final prompt = 'You are Nara sar, a movie subtitle maker. Listen to this '
        'audio and write an SRT subtitle file of the spoken dialogue in '
        '$langName. Rules: one sentence per cue, cues 2 to 6 seconds long, at '
        'most two lines of about 42 characters, numbering from 1, timecodes as '
        'HH:MM:SS,mmm --> HH:MM:SS,mmm. No styling, no commentary. If there is '
        'no speech, reply with exactly NO_SPEECH. Output only the SRT.';
    final url = Uri.parse(
        '$_base/$model:generateContent?key=${Uri.encodeQueryComponent(key)}');
    try {
      final size = await file.length();
      final List<Map<String, dynamic>> parts;
      if (size <= _inlineLimit) {
        final b64 = base64Encode(await file.readAsBytes());
        parts = [
          {
            'inline_data': {'mime_type': mime, 'data': b64}
          },
          {'text': prompt}
        ];
      } else {
        final uri = await _uploadFile(key, file, size, mime);
        if (uri == null) return null;
        parts = [
          {
            'file_data': {'mime_type': mime, 'file_uri': uri}
          },
          {'text': prompt}
        ];
      }
      final res = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {'parts': parts}
              ],
            }),
          )
          .timeout(const Duration(seconds: 240));
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = (data['candidates'] as List?) ?? [];
      if (candidates.isEmpty) return null;
      final rParts =
          ((candidates.first as Map)['content'] as Map?)?['parts'] as List? ??
              [];
      var text = rParts
          .whereType<Map>()
          .map((p) => p['text'])
          .whereType<String>()
          .join('\n')
          .trim();
      if (text.isEmpty) return null;
      if (text.contains('NO_SPEECH')) return '';
      final fence = RegExp(r'```(?:srt)?\s*([\s\S]*?)```').firstMatch(text);
      if (fence != null) text = fence.group(1)!.trim();
      final start = text.indexOf(RegExp(r'\d{1,2}:\d{2}:\d{2}[,.]\d{1,3}'));
      if (start < 0) return null;
      return text.substring(start).trim();
    } catch (_) {
      return null;
    }
  }

  /// Resumable Files API upload; returns the `file.uri` to reference in
  /// generateContent.
  static Future<String?> _uploadFile(
      String key, File file, int size, String mime) async {
    final startRes = await http.post(
      Uri.parse('$_uploadBase?key=${Uri.encodeQueryComponent(key)}'),
      headers: {
        'X-Goog-Upload-Protocol': 'resumable',
        'X-Goog-Upload-Command': 'start',
        'X-Goog-Upload-Header-Content-Length': '$size',
        'X-Goog-Upload-Header-Content-Type': mime,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'file': {'display_name': 'zero-recap-audio'}
      }),
    );
    final uploadUrl = startRes.headers['x-goog-upload-url'];
    if (startRes.statusCode >= 300 || uploadUrl == null) return null;
    final client = http.Client();
    try {
      final req = http.StreamedRequest('PUT', Uri.parse(uploadUrl));
      req.headers['X-Goog-Upload-Offset'] = '0';
      req.headers['X-Goog-Upload-Command'] = 'upload, finalize';
      req.contentLength = size;
      final resFuture = client.send(req);
      await for (final chunk in file.openRead()) {
        req.sink.add(chunk);
      }
      await req.sink.close();
      final res = await resFuture.timeout(const Duration(seconds: 300));
      final body = await res.stream.bytesToString();
      if (res.statusCode >= 300) return null;
      final data = jsonDecode(body);
      if (data is Map && data['file'] is Map) {
        return (data['file'] as Map)['uri'] as String?;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  static Uint8List _pcm16ToWav(Uint8List pcm, int sampleRate, int channels) {
    final dataLen = pcm.length;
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
    header.setUint16(22, channels, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * channels * 2, Endian.little);
    header.setUint16(32, channels * 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    writeStr(36, 'data');
    header.setUint32(40, dataLen, Endian.little);
    final out = BytesBuilder();
    out.add(header.buffer.asUint8List());
    out.add(pcm);
    return out.toBytes();
  }
}
