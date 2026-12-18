import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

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

  /// Copies a picked file into the app's own storage so the live box and
  /// renderer keep working after the picker cache is cleared.
  static Future<String> persist(PickedMedia picked) async {
    try {
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}/ZeroRecap/media');
      if (!await dir.exists()) await dir.create(recursive: true);
      final safe = picked.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final dest =
          File('${dir.path}/${DateTime.now().millisecondsSinceEpoch}_$safe');
      await File(picked.path).copy(dest.path);
      return dest.path;
    } catch (_) {
      return picked.path;
    }
  }

  static Future<String?> readText(String path) async {
    try {
      return await File(path).readAsString();
    } catch (_) {
      return null;
    }
  }
}
