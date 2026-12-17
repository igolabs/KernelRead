import 'dart:typed_data';

/// The browser build is for development. It only opens the bundled sample,
/// because the browser reading engine needs an unpacked book.
class BookFiles {
  Future<void> init() async {}
  bool get canImport => false;
  Future<void> write(String name, Uint8List bytes) async {}
  Uint8List? readCover(String id) => null;
  Future<void> delete(String name) async {}
  String url(String name) => Uri.base.resolve('sample/manifest.json').toString();
}
