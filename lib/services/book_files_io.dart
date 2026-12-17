import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Book files live in the app's private documents folder.
class BookFiles {
  late final Directory _books;

  Future<void> init() async {
    final docs = await getApplicationDocumentsDirectory();
    _books = await Directory('${docs.path}/books').create(recursive: true);
  }

  bool get canImport => true;

  Future<void> write(String name, Uint8List bytes) => File('${_books.path}/$name').writeAsBytes(bytes, flush: true);

  Uint8List? readCover(String id) {
    final file = File('${_books.path}/$id.cover');
    return file.existsSync() ? file.readAsBytesSync() : null;
  }

  Future<void> delete(String name) async {
    final file = File('${_books.path}/$name');
    if (file.existsSync()) await file.delete();
  }

  String url(String name) => Uri.file('${_books.path}/$name').toString();
}
