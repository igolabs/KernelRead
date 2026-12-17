# Kernleaf

An open source ebook reader for iOS and Android. You decide exactly how the page looks.

No account, no store, no ads, no tracking. Books stay on your device.

**Status: early prototype (0.1.0).**

## What works

- EPUB and PDF import. Copy-protected books are recognised and politely refused, never unlocked.
- Live look panel: eight typefaces, size, weight, letter, word, line and paragraph spacing, indent, margins, alignment, hyphenation, columns, page and text colours, picture treatment, warmth, dimming, paper grain, reading ruler, and scrolling or page turns.
- Eight starting looks. Save your own, undo changes, give one book its own look, or share a look as text.
- A warning, with a one-tap fix, when the text and page colours are too close together.
- Bookmarks with notes.
- **Back to where you were**: appears after a jump or a burst of page turns.
- Recent places, and saved position in every book.

PDF pages have a fixed layout, so PDFs get the page effects and scrolling only.

## Not built yet

- Importing your own fonts. The reading plugin only accepts fonts bundled with the app, so this needs a plugin extension.
- Letter spacing tighter than normal (the reading engine starts at zero).
- Search, highlights, dictionary, "Open with" from other apps, backup and restore.
- Blocking scripts and remote content inside books.
- Drop caps, page-turn animations, background images, automatic day and night looks.

## Run it

Needs Flutter 3.50 or later. iOS builds also need a Mac with Xcode.

```
flutter pub get
flutter test
flutter run
```

The browser build (`flutter run -d chrome`) is for development. It opens only the bundled sample, always shows the controls, and has no PDF support. After upgrading `flutter_readium`, refresh its script with `dart run flutter_readium:copy_js_file web/`.

`python3 tool/make_sample_book.py` rebuilds the sample book.

## Where things are

| Path | What it does |
| --- | --- |
| `lib/models/reading_theme.dart` | Every look setting, the presets, and the shareable format |
| `lib/models/place_keeper.dart` | Decides when you have lost your place |
| `lib/services/book_inspector.dart` | Checks imported files and spots copy protection |
| `lib/services/library.dart` | Saves books, looks and positions |
| `lib/widgets/look_panel.dart` | The look panel |
| `lib/screens/reader_screen.dart` | The reader |

## Before a store release

- Create your own Android signing key. Release builds are currently signed with Flutter's debug key.
- Confirm the app ID `app.kernleaf.reader`. It cannot change after the first release.

## Licence

Code: [MPL 2.0](LICENSE). Bundled fonts: SIL Open Font License, see `assets/fonts/licences`. The page rendering uses [Readium](https://readium.org) through [flutter_readium](https://pub.dev/packages/flutter_readium), both BSD 3-Clause.
