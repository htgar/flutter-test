import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  late Directory _documentsDir;
  late Directory _audioDir;
  late Directory _thumbnailsDir;

  Future<void> init() async {
    final appDir = await getApplicationDocumentsDirectory();
    _documentsDir = Directory(p.join(appDir.path, 'documents'));
    _audioDir = Directory(p.join(appDir.path, 'audio'));
    _thumbnailsDir = Directory(p.join(appDir.path, 'thumbnails'));

    await _documentsDir.create(recursive: true);
    await _audioDir.create(recursive: true);
    await _thumbnailsDir.create(recursive: true);
  }

  Future<String> saveDocument(File file, String uuid) async {
    final ext = p.extension(file.path);
    final newPath = p.join(_documentsDir.path, '$uuid$ext');
    await file.copy(newPath);
    return newPath;
  }

  Future<String> saveAudio(File file, String uuid) async {
    final ext = p.extension(file.path);
    final newPath = p.join(_audioDir.path, '$uuid$ext');
    await file.copy(newPath);
    return newPath;
  }

  Future<void> deleteDocument(String filePath) async {
    final file = File(filePath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  File getDocument(String path) => File(path);
  File getAudio(String path) => File(path);

  String get documentsPath => _documentsDir.path;
  String get audioPath => _audioDir.path;
}
