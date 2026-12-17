import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/book.dart';
import '../models/reading_theme.dart';
import 'book_files.dart';
import 'book_inspector.dart';

/// Books, themes and reading positions. Everything stays on the device.
class Library extends ChangeNotifier {
  Library(this.files, this._prefs);

  static const _booksKey = 'books.v1', _themesKey = 'themes.v1', _defaultKey = 'defaultTheme.v1';
  static const _welcomed = 'welcomed.v1';

  final BookFiles files;
  final SharedPreferences _prefs;
  final List<Book> books = [];
  final List<ReadingTheme> savedThemes = [];
  ReadingTheme defaultTheme = presetThemes[1];
  Timer? _pending;

  static Future<Library> open() async {
    final files = BookFiles();
    await files.init();
    final library = Library(files, await SharedPreferences.getInstance());
    library._load();
    await library._addWelcomeBook();
    return library;
  }

  void _load() {
    books.addAll(_list(_booksKey, Book.fromJson));
    savedThemes.addAll(_list(_themesKey, ReadingTheme.fromJson));
    final theme = _prefs.getString(_defaultKey);
    if (theme != null) defaultTheme = ReadingTheme.fromJson(jsonDecode(theme) as Map<String, dynamic>);
  }

  List<T> _list<T>(String key, T Function(Map<String, dynamic>) parse) => [
    for (final item in jsonDecode(_prefs.getString(key) ?? '[]') as List) parse(item as Map<String, dynamic>),
  ];

  Future<void> _addWelcomeBook() async {
    if (_prefs.getBool(_welcomed) ?? false) return;
    final data = await rootBundle.load('assets/books/welcome.epub');
    await import('welcome.epub', data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    await _prefs.setBool(_welcomed, true);
  }

  /// Copies a book into the app. Throws [ImportProblem] if it cannot be read.
  Future<Book> import(String fileName, Uint8List bytes) async {
    final details = await compute((input) => inspectBook(input.$1, input.$2), (bytes, fileName));
    final isPdf = fileName.toLowerCase().endsWith('.pdf');
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final book = Book(
      id: id,
      title: details.title,
      author: details.author,
      file: '$id.${isPdf ? 'pdf' : 'epub'}',
      isPdf: isPdf,
      hasCover: details.cover != null,
      added: DateTime.now(),
    );
    await files.write(book.file, bytes);
    if (details.cover != null) await files.write('$id.cover', details.cover!);
    books.insert(0, book);
    await save();
    return book;
  }

  Future<void> remove(Book book) async {
    books.remove(book);
    await save();
    await files.delete(book.file);
    await files.delete('${book.id}.cover');
  }

  ReadingTheme themeFor(Book book) => book.theme ?? defaultTheme;

  /// Applies a look to one book, or to every book without its own.
  void setTheme(Book book, ReadingTheme theme) {
    if (book.theme != null) {
      book.theme = theme;
    } else {
      defaultTheme = theme;
    }
    saveSoon();
  }

  void setOwnLook(Book book, {required bool own}) {
    book.theme = own ? themeFor(book) : null;
    saveSoon();
  }

  void saveTheme(ReadingTheme theme) {
    savedThemes.add(theme);
    saveSoon();
  }

  void deleteTheme(ReadingTheme theme) {
    savedThemes.removeWhere((t) => t.id == theme.id);
    saveSoon();
  }

  /// Positions and sliders change many times a second, so writes are grouped.
  void saveSoon() {
    notifyListeners();
    _pending?.cancel();
    _pending = Timer(const Duration(milliseconds: 600), save);
  }

  Future<void> save() async {
    _pending?.cancel();
    await _prefs.setString(_booksKey, jsonEncode([for (final b in books) b.toJson()]));
    await _prefs.setString(_themesKey, jsonEncode([for (final t in savedThemes) t.toJson()]));
    await _prefs.setString(_defaultKey, jsonEncode(defaultTheme.toJson()));
    notifyListeners();
  }
}
