import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// A reason the file cannot be added, in words meant for the reader.
class ImportProblem implements Exception {
  const ImportProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

class BookDetails {
  const BookDetails({required this.title, required this.author, this.cover});
  final String title, author;
  final Uint8List? cover;
}

/// Amazon's formats are left out on purpose.
const supportedExtensions = ['epub', 'pdf'];

/// Scrambling a font is part of the EPUB standard and is not copy protection.
const _fontObfuscation = {'http://www.idpf.org/2008/embedding', 'http://ns.adobe.com/pdf/enc#RC'};

/// Checks a file and reads its title, author and cover.
///
/// Never attempts to unlock a protected book; it only recognises one.
BookDetails inspectBook(Uint8List bytes, String fileName) {
  final dot = fileName.lastIndexOf('.');
  final extension = dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
  final baseName = dot < 0 ? fileName : fileName.substring(0, dot);
  if (!supportedExtensions.contains(extension)) {
    throw const ImportProblem('Kernleaf opens EPUB and PDF files. This file is a different type.');
  }
  if (extension == 'pdf') {
    // The header is allowed to sit anywhere in the first kilobyte.
    final head = latin1.decode(bytes.sublist(0, bytes.length < 1024 ? bytes.length : 1024));
    if (!head.contains('%PDF-')) throw const ImportProblem('This PDF is damaged or is not really a PDF.');
    return BookDetails(title: baseName, author: '');
  }

  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const ImportProblem('This EPUB is damaged and cannot be opened.');
  }
  _refuseIfProtected(archive);

  try {
    final container = _xml(archive, 'META-INF/container.xml')!;
    final opfPath = Uri.decodeFull(_all(container, 'rootfile').first.getAttribute('full-path')!);
    final opf = _xml(archive, opfPath)!;
    String? first(String tag) => _all(opf, tag).map((e) => e.innerText.trim()).where((t) => t.isNotEmpty).firstOrNull;
    return BookDetails(
      title: first('title') ?? baseName,
      author: _all(opf, 'creator').map((e) => e.innerText.trim()).where((t) => t.isNotEmpty).join(', '),
      cover: _cover(archive, opf, opfPath),
    );
  } catch (_) {
    throw const ImportProblem('This EPUB is missing parts it needs, so it cannot be opened.');
  }
}

void _refuseIfProtected(Archive archive) {
  const problem = ImportProblem(
    'This book is copy-protected, so it only opens in the app or shop it came from.',
  );
  if (archive.findFile('META-INF/rights.xml') != null || archive.findFile('META-INF/license.lcpl') != null) {
    throw problem;
  }
  final XmlDocument? encryption;
  try {
    encryption = _xml(archive, 'META-INF/encryption.xml');
  } catch (_) {
    throw problem;
  }
  if (encryption == null) return;
  final methods = _all(encryption, 'EncryptionMethod').map((e) => e.getAttribute('Algorithm'));
  if (methods.any((m) => !_fontObfuscation.contains(m))) throw problem;
}

Uint8List? _cover(Archive archive, XmlDocument opf, String opfPath) {
  final items = _all(opf, 'item').toList();
  var item = items.where((e) => (e.getAttribute('properties') ?? '').split(' ').contains('cover-image')).firstOrNull;
  if (item == null) {
    final id = _all(opf, 'meta').where((e) => e.getAttribute('name') == 'cover').firstOrNull?.getAttribute('content');
    item = items.where((e) => e.getAttribute('id') == id).firstOrNull;
  }
  final href = item?.getAttribute('href');
  if (href == null || !const {'image/jpeg', 'image/png', 'image/webp'}.contains(item!.getAttribute('media-type'))) {
    return null;
  }
  final path = Uri.parse(opfPath).resolve(href).path;
  return archive.findFile(Uri.decodeFull(path))?.readBytes();
}

XmlDocument? _xml(Archive archive, String path) {
  final bytes = archive.findFile(path)?.readBytes();
  return bytes == null ? null : XmlDocument.parse(utf8.decode(bytes, allowMalformed: true));
}

Iterable<XmlElement> _all(XmlDocument doc, String localName) =>
    doc.descendantElements.where((e) => e.name.local == localName);
