import 'dart:io';

import 'package:file_picker/file_picker.dart';

class PickedMedia {
  final String path;
  final String name;
  PickedMedia(this.path, this.name);
}

class FileService {
  static Future<PickedMedia?> _pick({
    required FileType type,
    List<String>? allowed,
  }) async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: type,
        allowedExtensions: allowed,
        allowMultiple: false,
        withData: false,
      );
      if (res == null || res.files.isEmpty) return null;
      final file = res.files.first;
      final path = file.path;
      if (path == null || path.isEmpty) return null;
      return PickedMedia(path, file.name);
    } catch (_) {
      return null;
    }
  }

  static Future<PickedMedia?> pickVideo() => _pick(type: FileType.video);

  static Future<PickedMedia?> pickImage() => _pick(type: FileType.image);

  static Future<PickedMedia?> pickAudio() => _pick(type: FileType.audio);

  static Future<PickedMedia?> pickSubtitle() =>
      _pick(type: FileType.custom, allowed: ['srt', 'txt', 'vtt']);

  static Future<PickedMedia?> pickHtml() =>
      _pick(type: FileType.custom, allowed: ['html', 'htm', 'txt']);

  static Future<String?> readText(String path) async {
    try {
      return await File(path).readAsString();
    } catch (_) {
      return null;
    }
  }
}
