import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// Saves and opens backup files with the phone's own file picker.
class BackupFiles {
  /// Returns false if the user cancelled.
  Future<bool> save(String name, Uint8List bytes) async {
    final path = await FilePicker.saveFile(
      fileName: name,
      type: FileType.custom,
      allowedExtensions: ['json'],
      bytes: bytes,
    );
    // The web version downloads the file and never returns a path.
    return path != null || kIsWeb;
  }

  /// The contents of the chosen file, or null if the user cancelled.
  Future<Uint8List?> open() async {
    // Any type: file managers don't agree on what type a .json file is.
    final result = await FilePicker.pickFiles(withData: true);
    // The picker keeps a readable copy in the app's cache.
    if (!kIsWeb) await FilePicker.clearTemporaryFiles();
    return result?.files.single.bytes;
  }
}
