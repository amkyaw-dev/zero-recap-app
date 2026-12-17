import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// Dart side of the Kotlin renderer (`Mp4Renderer.kt`).
class NativeBridge {
  static const MethodChannel _channel = MethodChannel('com.zerorecap/native');

  static bool get isAndroid {
    try {
      return Platform.isAndroid;
    } catch (_) {
      return false;
    }
  }

  /// Transforms an imported movie clip to the target resolution with
  /// Media3 Transformer on-device. Returns the file path.
  static Future<String?> transformClip(
    Map<String, dynamic> args, {
    void Function(double progress)? onProgress,
  }) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'renderProgress') {
        final value = call.arguments;
        if (value is num) onProgress?.call(value.toDouble());
      }
      return null;
    });
    try {
      return await _channel.invokeMethod<String>('transformClip', args);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      throw Exception(e.message ?? e.code);
    } finally {
      _channel.setMethodCallHandler(null);
    }
  }

  /// Extracts the first frame of an imported movie clip with
  /// MediaMetadataRetriever. Returns `{path, durationMs}` or null when the
  /// native side is unavailable (tests) or the clip has no readable frame.
  static Future<Map<String, dynamic>?> extractVideoFrame(
      String videoPath) async {
    try {
      final res =
          await _channel.invokeMethod<Map>('videoFrame', {'path': videoPath});
      if (res == null) return null;
      return Map<String, dynamic>.from(res);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      throw Exception(e.message ?? e.code);
    }
  }

  /// Extracts the audio track of a movie clip into a standalone M4A with
  /// MediaExtractor + MediaMuxer. Returns `{path, sizeBytes, mime}` or null
  /// when the native side is unavailable (tests).
  static Future<Map<String, dynamic>?> extractAudio(String videoPath) async {
    try {
      final res =
          await _channel.invokeMethod<Map>('extractAudio', {'path': videoPath});
      if (res == null) return null;
      return Map<String, dynamic>.from(res);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      throw Exception(e.message ?? e.code);
    }
  }

  /// Decodes the audio track of a media file to 16 kHz mono PCM16 with
  /// MediaExtractor + MediaCodec, for the on-device Nara sar Whisper model.
  /// Returns `{path, sampleRate}` or null when the native side is unavailable.
  static Future<Map<String, dynamic>?> decodePcm16k(String sourcePath) async {
    try {
      final res =
          await _channel.invokeMethod<Map>('pcm16k', {'path': sourcePath});
      if (res == null) return null;
      return Map<String, dynamic>.from(res);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      throw Exception(e.message ?? e.code);
    }
  }

  /// Muxes the narration audio track onto [videoPath] on-device (MediaMuxer;
  /// WAV PCM narration is transcoded to AAC first). Returns the output path.
  static Future<String?> muxAudio({
    required String videoPath,
    required String audioPath,
    void Function(double progress)? onProgress,
  }) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'renderProgress') {
        final value = call.arguments;
        if (value is num) onProgress?.call(value.toDouble());
      }
      return null;
    });
    try {
      return await _channel.invokeMethod<String>('muxAudio', {
        'videoPath': videoPath,
        'audioPath': audioPath,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      throw Exception(e.message ?? e.code);
    } finally {
      _channel.setMethodCallHandler(null);
    }
  }

  /// Renders the scene list to an MP4 on-device. Returns the file path.
  /// Returns null when no native implementation is available (e.g. tests).
  static Future<String?> renderVideo(
    Map<String, dynamic> args, {
    void Function(double progress)? onProgress,
  }) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'renderProgress') {
        final value = call.arguments;
        if (value is num) onProgress?.call(value.toDouble());
      }
      return null;
    });
    try {
      return await _channel.invokeMethod<String>('renderScenes', args);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      throw Exception(e.message ?? e.code);
    } finally {
      _channel.setMethodCallHandler(null);
    }
  }
}
