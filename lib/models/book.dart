import 'package:flutter_readium/flutter_readium.dart';

import 'reading_theme.dart';

class Bookmark {
  Bookmark({required this.place, required this.label, required this.created, this.note = ''});

  final Locator place;
  final String label;
  final DateTime created;
  String note;

  Map<String, dynamic> toJson() => {
    'place': place.toJson(),
    'label': label,
    'created': created.toIso8601String(),
    'note': note,
  };

  static Bookmark? fromJson(Map<String, dynamic> json) {
    final place = Locator.fromJsonDynamic(json['place']);
    if (place == null) return null;
    return Bookmark(
      place: place,
      label: json['label'] as String? ?? 'Bookmark',
      created: DateTime.tryParse(json['created'] as String? ?? '') ?? DateTime(2000),
      note: json['note'] as String? ?? '',
    );
  }
}

class Book {
  Book({
    required this.id,
    required this.title,
    required this.author,
    required this.file,
    required this.isPdf,
    required this.added,
    this.hasCover = false,
    this.place,
    this.theme,
    List<Bookmark>? bookmarks,
    List<Locator>? history,
  }) : bookmarks = bookmarks ?? [],
       history = history ?? [];

  final String id, title, author;

  /// File name inside the app's books folder. Never a full path: iOS moves the
  /// app's folder when the app updates.
  final String file;
  final bool isPdf, hasCover;
  final DateTime added;
  Locator? place;

  /// Set when this book has its own look.
  ReadingTheme? theme;
  final List<Bookmark> bookmarks;
  List<Locator> history;

  double get progress => place?.locations?.totalProgression ?? 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'file': file,
    'isPdf': isPdf,
    'hasCover': hasCover,
    'added': added.toIso8601String(),
    'place': place?.toJson(),
    'theme': theme?.toJson(),
    'bookmarks': [for (final b in bookmarks) b.toJson()],
    'history': [for (final h in history) h.toJson()],
  };

  static Book fromJson(Map<String, dynamic> json) => Book(
    id: json['id'] as String,
    title: json['title'] as String,
    author: json['author'] as String? ?? '',
    file: json['file'] as String,
    isPdf: json['isPdf'] == true,
    hasCover: json['hasCover'] == true,
    added: DateTime.tryParse(json['added'] as String? ?? '') ?? DateTime(2000),
    place: Locator.fromJsonDynamic(json['place']),
    theme: json['theme'] is Map<String, dynamic> ? ReadingTheme.fromJson(json['theme'] as Map<String, dynamic>) : null,
    bookmarks: [
      for (final b in json['bookmarks'] as List? ?? const [])
        ?Bookmark.fromJson(b as Map<String, dynamic>),
    ],
    history: [
      for (final h in json['history'] as List? ?? const [])
        ?Locator.fromJsonDynamic(h),
    ],
  );
}
