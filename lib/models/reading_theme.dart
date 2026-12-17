import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_readium/flutter_readium.dart';

enum PageColumns { auto, one, two }

enum ImageTreatment { none, darken, invert }

/// Everything that decides how a book looks.
///
/// Immutable, and saved as versioned JSON so that themes can be shared as text.
/// [fromJson] accepts untrusted input: every number is clamped to the range the
/// controls allow.
@immutable
class ReadingTheme {
  const ReadingTheme({
    required this.id,
    required this.name,
    this.original = false,
    this.fontFamily,
    this.fontSize = 1.0,
    this.fontWeight = 1.0,
    this.letterSpacing = 0.0,
    this.wordSpacing = 0.0,
    this.lineHeight = 1.5,
    this.paragraphSpacing = 0.0,
    this.paragraphIndent = 1.2,
    this.pageMargins = 1.0,
    this.justify = false,
    this.hyphens = false,
    this.columns = PageColumns.auto,
    this.scroll = false,
    this.background = const Color(0xFFFFFFFF),
    this.text = const Color(0xFF1B1B1B),
    this.images = ImageTreatment.none,
    this.warmth = 0.0,
    this.dim = 0.0,
    this.grain = 0.0,
    this.ruler = false,
  });

  static const formatVersion = 1;

  final String id;
  final String name;

  /// Keep the publisher's own typography. Spacing and font choices are then
  /// ignored by the reading engine, so the panel disables them.
  final bool original;

  /// `null` means the font the book asks for.
  final String? fontFamily;
  final double fontSize;

  /// 1.0 is regular.
  final double fontWeight;
  final double letterSpacing;
  final double wordSpacing;
  final double lineHeight;
  final double paragraphSpacing;
  final double paragraphIndent;
  final double pageMargins;
  final bool justify;
  final bool hyphens;
  final PageColumns columns;
  final bool scroll;
  final Color background;
  final Color text;
  final ImageTreatment images;

  // Drawn over the page by the app, so these also work for PDFs.
  final double warmth;
  final double dim;
  final double grain;
  final bool ruler;

  static const ranges = <String, (double, double)>{
    'fontSize': (0.6, 3.0),
    'fontWeight': (0.5, 2.0),
    'letterSpacing': (0.0, 0.5),
    'wordSpacing': (0.0, 1.0),
    'lineHeight': (1.0, 2.6),
    'paragraphSpacing': (0.0, 2.0),
    'paragraphIndent': (0.0, 3.0),
    'pageMargins': (0.5, 3.0),
    'warmth': (0.0, 1.0),
    'dim': (0.0, 0.7),
    'grain': (0.0, 1.0),
  };

  bool get isDark => background.computeLuminance() < 0.2;

  /// WCAG contrast ratio between the text and the page, from 1 to 21.
  double get contrast {
    final a = background.computeLuminance(), b = text.computeLuminance();
    return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
  }

  /// 4.5 is the WCAG AA minimum for body text.
  bool get isHardToRead => contrast < 4.5;

  EPUBPreferences toEpub() => EPUBPreferences(
    publisherStyles: original,
    fontFamily: original ? null : fontFamily,
    fontSize: fontSize,
    // The browser engine wants a CSS weight; the phone engines want a ratio.
    fontWeight: original ? null : (kIsWeb ? fontWeight * 400 : fontWeight),
    letterSpacing: original ? null : letterSpacing,
    wordSpacing: original ? null : wordSpacing,
    lineHeight: original ? null : lineHeight,
    paragraphSpacing: original ? null : paragraphSpacing,
    paragraphIndent: original ? null : paragraphIndent,
    textAlign: original ? null : (justify ? TextAlign.justify : TextAlign.start),
    hyphens: original ? null : hyphens,
    // A multiplier on phones, but pixels in the browser engine.
    pageMargins: kIsWeb ? pageMargins * 24 : pageMargins,
    columnCount: switch (columns) {
      PageColumns.auto => EpubColumnCount.auto,
      PageColumns.one => EpubColumnCount.one,
      PageColumns.two => EpubColumnCount.two,
    },
    scroll: scroll,
    backgroundColor: background,
    textColor: text,
    imageFilter: switch (images) {
      ImageTreatment.none => null,
      ImageTreatment.darken => EpubImageFilter.darken,
      ImageTreatment.invert => EpubImageFilter.invert,
    },
  );

  /// The engine merges new settings into the old ones, so a setting can be
  /// changed but never cleared. Going back to "not set" needs a fresh view.
  bool needsFreshView(ReadingTheme next) {
    final before = toEpub().toJson(), after = next.toEpub().toJson();
    return before.keys.any((key) => !after.containsKey(key));
  }

  ReadingTheme copyWith({
    String? id,
    String? name,
    bool? original,
    ValueGetter<String?>? fontFamily,
    double? fontSize,
    double? fontWeight,
    double? letterSpacing,
    double? wordSpacing,
    double? lineHeight,
    double? paragraphSpacing,
    double? paragraphIndent,
    double? pageMargins,
    bool? justify,
    bool? hyphens,
    PageColumns? columns,
    bool? scroll,
    Color? background,
    Color? text,
    ImageTreatment? images,
    double? warmth,
    double? dim,
    double? grain,
    bool? ruler,
  }) => ReadingTheme(
    id: id ?? this.id,
    name: name ?? this.name,
    original: original ?? this.original,
    fontFamily: fontFamily != null ? fontFamily() : this.fontFamily,
    fontSize: fontSize ?? this.fontSize,
    fontWeight: fontWeight ?? this.fontWeight,
    letterSpacing: letterSpacing ?? this.letterSpacing,
    wordSpacing: wordSpacing ?? this.wordSpacing,
    lineHeight: lineHeight ?? this.lineHeight,
    paragraphSpacing: paragraphSpacing ?? this.paragraphSpacing,
    paragraphIndent: paragraphIndent ?? this.paragraphIndent,
    pageMargins: pageMargins ?? this.pageMargins,
    justify: justify ?? this.justify,
    hyphens: hyphens ?? this.hyphens,
    columns: columns ?? this.columns,
    scroll: scroll ?? this.scroll,
    background: background ?? this.background,
    text: text ?? this.text,
    images: images ?? this.images,
    warmth: warmth ?? this.warmth,
    dim: dim ?? this.dim,
    grain: grain ?? this.grain,
    ruler: ruler ?? this.ruler,
  );

  Map<String, dynamic> toJson() => {
    'kernleafTheme': formatVersion,
    'id': id,
    'name': name,
    'original': original,
    'fontFamily': fontFamily,
    'fontSize': fontSize,
    'fontWeight': fontWeight,
    'letterSpacing': letterSpacing,
    'wordSpacing': wordSpacing,
    'lineHeight': lineHeight,
    'paragraphSpacing': paragraphSpacing,
    'paragraphIndent': paragraphIndent,
    'pageMargins': pageMargins,
    'justify': justify,
    'hyphens': hyphens,
    'columns': columns.name,
    'scroll': scroll,
    'background': hex(background),
    'text': hex(text),
    'images': images.name,
    'warmth': warmth,
    'dim': dim,
    'grain': grain,
    'ruler': ruler,
  };

  String toShareText() => const JsonEncoder.withIndent('  ').convert(toJson()..remove('id'));

  /// Throws [FormatException] when [source] is not a Kernleaf theme.
  static ReadingTheme fromShareText(String source, {required String id}) {
    final Object? json;
    try {
      json = jsonDecode(source.trim());
    } on FormatException {
      throw const FormatException('That text is not a Kernleaf theme.');
    }
    if (json is! Map<String, dynamic> || json['kernleafTheme'] is! int) {
      throw const FormatException('That text is not a Kernleaf theme.');
    }
    if ((json['kernleafTheme'] as int) > formatVersion) {
      throw const FormatException('That theme was made with a newer version of Kernleaf.');
    }
    return fromJson({...json, 'id': id});
  }

  static ReadingTheme fromJson(Map<String, dynamic> json) {
    const d = ReadingTheme(id: '', name: '');
    double number(String key, double fallback) {
      final value = json[key];
      if (value is! num || !value.isFinite) return fallback;
      final (low, high) = ranges[key]!;
      return value.toDouble().clamp(low, high);
    }

    bool flag(String key) => json[key] == true;
    final name = json['name'], font = json['fontFamily'];
    return ReadingTheme(
      id: json['id'] is String ? json['id'] as String : 'custom',
      name: name is String && name.trim().isNotEmpty
          ? name.trim().substring(0, math.min(40, name.trim().length))
          : 'Shared theme',
      original: flag('original'),
      fontFamily: font is String && readerFonts.any((f) => f.name == font) ? font : null,
      fontSize: number('fontSize', d.fontSize),
      fontWeight: number('fontWeight', d.fontWeight),
      letterSpacing: number('letterSpacing', d.letterSpacing),
      wordSpacing: number('wordSpacing', d.wordSpacing),
      lineHeight: number('lineHeight', d.lineHeight),
      paragraphSpacing: number('paragraphSpacing', d.paragraphSpacing),
      paragraphIndent: number('paragraphIndent', d.paragraphIndent),
      pageMargins: number('pageMargins', d.pageMargins),
      justify: flag('justify'),
      hyphens: flag('hyphens'),
      columns: PageColumns.values.asNameMap()[json['columns']] ?? d.columns,
      scroll: flag('scroll'),
      background: parseHex(json['background']) ?? d.background,
      text: parseHex(json['text']) ?? d.text,
      images: ImageTreatment.values.asNameMap()[json['images']] ?? d.images,
      warmth: number('warmth', d.warmth),
      dim: number('dim', d.dim),
      grain: number('grain', d.grain),
      ruler: flag('ruler'),
    );
  }

  /// Same look, ignoring the name.
  bool looksLike(ReadingTheme other) => mapEquals(
    toJson()..remove('id')..remove('name'),
    other.toJson()..remove('id')..remove('name'),
  );
}

String hex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

Color? parseHex(Object? value) {
  if (value is! String) return null;
  final match = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(value.trim());
  return match == null ? null : Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}

/// Fonts shipped with the app. All use the SIL Open Font License.
class ReaderFont {
  const ReaderFont(this.name, this.file, {this.note = '', this.italics = true, this.ext = 'ttf', this.serif = false});

  final String name, file, note, ext;
  final bool italics, serif;

  ReaderFontFamily get declaration => ReaderFontFamily(
    name: name,
    fallbacks: [serif ? 'serif' : 'sans-serif'],
    faces: [
      ReaderFontFace(asset: 'assets/fonts/$file-Regular.$ext'),
      ReaderFontFace(asset: 'assets/fonts/$file-Bold.$ext', weight: 700),
      if (italics) ...[
        ReaderFontFace(asset: 'assets/fonts/$file-Italic.$ext', style: ReaderFontStyle.italic),
        ReaderFontFace(asset: 'assets/fonts/$file-BoldItalic.$ext', weight: 700, style: ReaderFontStyle.italic),
      ],
    ],
  );
}

const readerFonts = [
  ReaderFont('Literata', 'Literata', note: 'Made for long reading', serif: true),
  ReaderFont('Merriweather', 'Merriweather', note: 'Sturdy on small screens', serif: true),
  ReaderFont('Lora', 'Lora', note: 'Soft, calligraphic', serif: true),
  ReaderFont('EB Garamond', 'EBGaramond', note: 'Classic print', serif: true),
  ReaderFont('Inter', 'Inter', note: 'Clean and neutral'),
  ReaderFont('Atkinson Hyperlegible', 'AtkinsonHyperlegible', note: 'Distinct letter shapes'),
  ReaderFont('Lexend', 'Lexend', note: 'Wide and open', italics: false),
  ReaderFont('OpenDyslexic', 'OpenDyslexic', note: 'Weighted letters', ext: 'otf'),
];

const presetThemes = [
  ReadingTheme(id: 'original', name: 'Original', original: true),
  ReadingTheme(
    id: 'paperback', name: 'Paperback', fontFamily: 'Literata', justify: true, hyphens: true,
    background: Color(0xFFF4ECDC), text: Color(0xFF33291D), grain: 0.5,
  ),
  ReadingTheme(
    id: 'first-edition', name: 'First edition', fontFamily: 'EB Garamond', fontSize: 1.2, lineHeight: 1.4,
    justify: true, hyphens: true, pageMargins: 1.6, background: Color(0xFFFBF7EE), text: Color(0xFF241C15),
  ),
  ReadingTheme(
    id: 'clear', name: 'Clear', fontFamily: 'Atkinson Hyperlegible', fontSize: 1.15, lineHeight: 1.7,
    letterSpacing: 0.04, paragraphSpacing: 0.8, paragraphIndent: 0,
    background: Color(0xFFFFFFFF), text: Color(0xFF111111),
  ),
  ReadingTheme(
    id: 'open', name: 'Open', fontFamily: 'OpenDyslexic', lineHeight: 1.8, letterSpacing: 0.02, wordSpacing: 0.05,
    paragraphSpacing: 1, paragraphIndent: 0, background: Color(0xFFE8F1F2), text: Color(0xFF16303A),
  ),
  ReadingTheme(
    id: 'lamplight', name: 'Lamplight', fontFamily: 'Lora', lineHeight: 1.65,
    background: Color(0xFF2B211A), text: Color(0xFFE9CFA6), images: ImageTreatment.darken, warmth: 0.2,
  ),
  ReadingTheme(
    id: 'midnight', name: 'Midnight', fontFamily: 'Inter', lineHeight: 1.6, paragraphSpacing: 0.6,
    paragraphIndent: 0, background: Color(0xFF000000), text: Color(0xFFB9BEC6), images: ImageTreatment.darken,
  ),
  ReadingTheme(
    id: 'moss', name: 'Moss', fontFamily: 'Merriweather', fontSize: 0.95, lineHeight: 1.75,
    background: Color(0xFFDDE5D3), text: Color(0xFF22301F),
  ),
];
