import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_readium/flutter_readium.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kernleaf/main.dart';
import 'package:kernleaf/models/book.dart';
import 'package:kernleaf/services/library.dart';

/// Runs on a simulator or phone, against the real reading engine.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // pumpAndSettle never returns while a native view is on screen.
  Future<void> wait(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds * 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  Future<void> waitForPlace(WidgetTester tester, Book book) async {
    for (var i = 0; i < 45 && book.place == null; i++) {
      await wait(tester, 1);
    }
    expect(book.place, isNotNull, reason: 'The reader never reported a position in ${book.title}');
  }

  testWidgets('opens an EPUB, changes its look, jumps and returns', (tester) async {
    final library = await Library.open();
    await tester.pumpWidget(KernleafApp(library: library));
    await wait(tester, 2);

    final book = library.books.firstWhere((b) => !b.isPdf);
    expect(book.title, "The Lamplighter's Margin");
    await tester.tap(find.text(book.title).first);
    await waitForPlace(tester, book);
    await wait(tester, 4);
    final start = book.place!.href;

    Future<void> showControls() async {
      // The native reading engine handles page taps, and taps made by a Flutter
      // test never reach it. Tapping the page is checked by hand on a phone.
      tester.widget<ReadiumReaderWidget>(find.byType(ReadiumReaderWidget)).shouldShowControls!.value = true;
      await wait(tester, 1);
      expect(find.byTooltip('Change the look'), findsOneWidget);
    }

    await showControls();
    await tester.tap(find.byTooltip('Change the look'));
    await wait(tester, 2);
    for (final look in ['Lamplight', 'Open', 'Original', 'Paperback']) {
      await tester.tap(find.text(look).last);
      await wait(tester, 10); // Long enough for a screenshot of each look.
      expect(library.themeFor(book).name, look);
    }
    await tester.tap(find.byTooltip('Close'));
    await wait(tester, 2);

    await showControls();
    await tester.tap(find.byTooltip('Bookmark this page'));
    await wait(tester, 1);
    expect(book.bookmarks, hasLength(1));

    await tester.tap(find.byTooltip('Contents and bookmarks'));
    await wait(tester, 2);
    await tester.tap(find.text('What Was Written in the Space'));
    await wait(tester, 5);
    expect(book.place!.href, isNot(start));

    await tester.tap(find.textContaining('Back to where you were'));
    await wait(tester, 5);
    expect(book.place!.href, start);
  });

  testWidgets('imports and opens a PDF', (tester) async {
    final library = await Library.open();
    final book = await library.import('Test pages.pdf', _pdf(4));
    await tester.pumpWidget(KernleafApp(library: library));
    await wait(tester, 2);
    await tester.tap(find.text('Test pages').first);
    await waitForPlace(tester, book);
    await wait(tester, 5);
    expect(find.textContaining('would not open'), findsNothing);
  });
}

/// A small valid PDF, so no third-party file is needed.
Uint8List _pdf(int pages) {
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Count $pages /Kids [${[for (var i = 0; i < pages; i++) '${4 + i * 2} 0 R'].join(' ')}] >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  for (var i = 0; i < pages; i++) {
    final text = 'BT /F1 36 Tf 72 700 Td (Kernleaf PDF page ${i + 1}) Tj ET';
    objects
      ..add('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R >> >> /Contents ${5 + i * 2} 0 R >>')
      ..add('<< /Length ${text.length} >>\nstream\n$text\nendstream');
  }
  final out = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(out.length);
    out.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
  }
  final xref = out.length;
  out.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    out.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  out.write('trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n');
  return latin1.encode(out.toString());
}
