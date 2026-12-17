import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kernleaf/services/book_inspector.dart';

Uint8List epub({Map<String, String> extra = const {}, bool opf = true}) {
  final files = {
    'META-INF/container.xml':
        '<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>',
    if (opf)
      'OPS/book.opf':
          '<package xmlns="http://www.idpf.org/2007/opf" xmlns:dc="http://purl.org/dc/elements/1.1/"><metadata><dc:title>Tést</dc:title><dc:creator>A</dc:creator><dc:creator>B</dc:creator><meta name="cover" content="c"/></metadata><manifest><item id="c" href="img/c.png" media-type="image/png"/></manifest></package>',
    'OPS/img/c.png': 'PNGDATA',
    ...extra,
  };
  final archive = Archive();
  files.forEach((name, text) => archive.addFile(ArchiveFile.bytes(name, utf8.encode(text))));
  return ZipEncoder().encodeBytes(archive);
}

String encryption(String algorithm) =>
    '<encryption><EncryptedData><EncryptionMethod Algorithm="$algorithm"/></EncryptedData></encryption>';

void main() {
  Matcher problem(String words) => throwsA(isA<ImportProblem>().having((p) => p.message, 'message', contains(words)));

  test('reads the bundled book', () {
    final details = inspectBook(File('assets/books/welcome.epub').readAsBytesSync(), 'welcome.epub');
    expect(details.title, "The Lamplighter's Margin");
    expect(details.author, 'Kernleaf');
  });

  test('reads title, authors and an older-style cover', () {
    final details = inspectBook(epub(), 'x.EPUB');
    expect(details.title, 'Tést');
    expect(details.author, 'A, B');
    expect(utf8.decode(details.cover!), 'PNGDATA');
  });

  test('refuses Amazon and other formats', () {
    for (final name in ['a.mobi', 'a.azw3', 'a.azw', 'a.kfx', 'a.docx', 'noextension']) {
      expect(() => inspectBook(Uint8List(4), name), problem('EPUB and PDF'), reason: name);
    }
  });

  test('recognises copy protection but allows scrambled fonts', () {
    expect(() => inspectBook(epub(extra: {'META-INF/rights.xml': '<r/>'}), 'a.epub'), problem('copy-protected'));
    expect(() => inspectBook(epub(extra: {'META-INF/license.lcpl': '{}'}), 'a.epub'), problem('copy-protected'));
    expect(
      () => inspectBook(epub(extra: {'META-INF/encryption.xml': encryption('http://www.w3.org/2001/04/xmlenc#aes128-cbc')}), 'a.epub'),
      problem('copy-protected'),
    );
    expect(
      inspectBook(epub(extra: {'META-INF/encryption.xml': encryption('http://www.idpf.org/2008/embedding')}), 'a.epub').title,
      'Tést',
    );
  });

  test('explains damaged files', () {
    expect(() => inspectBook(utf8.encode('not a zip'), 'a.epub'), throwsA(isA<ImportProblem>()));
    expect(() => inspectBook(epub(opf: false), 'a.epub'), problem('missing parts'));
    expect(() => inspectBook(utf8.encode('hello'), 'a.pdf'), problem('damaged'));
    expect(inspectBook(utf8.encode('%PDF-1.7 ...'), 'My paper.v2.pdf').title, 'My paper.v2');
  });
}
