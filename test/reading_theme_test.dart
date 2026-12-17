import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kernleaf/models/reading_theme.dart';

void main() {
  test('every preset survives sharing and is readable', () {
    for (final preset in presetThemes) {
      final copy = ReadingTheme.fromShareText(preset.toShareText(), id: 'x');
      expect(copy.looksLike(preset), isTrue, reason: preset.name);
      expect(copy.name, preset.name);
      expect(preset.isHardToRead, isFalse, reason: '${preset.name} ${preset.contrast}');
    }
  });

  test('shared text is treated as untrusted', () {
    for (final bad in ['', 'hello', '[]', '{}', '{"kernleafTheme":"1"}', '{"kernleafTheme":99}']) {
      expect(() => ReadingTheme.fromShareText(bad, id: 'x'), throwsFormatException, reason: bad);
    }
    final odd = ReadingTheme.fromShareText(
      '{"kernleafTheme":1,"fontSize":9999,"lineHeight":-4,"dim":1,"fontFamily":"x;}body{","background":"red","name":"${'n' * 99}"}',
      id: 'x',
    );
    expect(odd.fontSize, 3.0);
    expect(odd.lineHeight, 1.0);
    expect(odd.dim, 0.7); // Never fully black.
    expect(odd.fontFamily, isNull);
    expect(odd.background, const Color(0xFFFFFFFF));
    expect(odd.name.length, 40);
  });

  test('contrast matches the WCAG reference values', () {
    const black = Color(0xFF000000), white = Color(0xFFFFFFFF), grey = Color(0xFF777777);
    const base = ReadingTheme(id: '', name: '');
    expect(base.copyWith(background: white, text: black).contrast, closeTo(21, 0.01));
    expect(base.copyWith(background: white, text: grey).contrast, closeTo(4.48, 0.01));
    expect(base.copyWith(background: white, text: grey).isHardToRead, isTrue);
  });

  test('original style leaves the publisher typography alone', () {
    final sent = presetThemes[1].copyWith(original: true).toEpub().toJson();
    expect(sent['publisherStyles'], isTrue);
    for (final key in ['fontFamily', 'letterSpacing', 'lineHeight', 'textAlign']) {
      expect(sent.containsKey(key), isFalse, reason: key);
    }
  });

  test('only clearing a setting needs a fresh view', () {
    const mine = ReadingTheme(id: '', name: '', fontFamily: 'Lora');
    expect(mine.needsFreshView(mine.copyWith(fontSize: 2)), isFalse);
    expect(mine.needsFreshView(mine.copyWith(fontFamily: () => 'Inter')), isFalse);
    expect(mine.needsFreshView(mine.copyWith(fontFamily: () => null)), isTrue);
    expect(mine.needsFreshView(mine.copyWith(original: true)), isTrue);
  });
}
