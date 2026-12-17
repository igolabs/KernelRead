import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_readium/flutter_readium.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../models/book.dart';
import '../models/place_keeper.dart';
import '../models/reading_theme.dart';
import '../services/library.dart';
import '../widgets/look_panel.dart';
import '../widgets/page_effects.dart';
import '../widgets/places_panel.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({required this.library, required this.book, super.key});
  final Library library;
  final Book book;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> with WidgetsBindingObserver {
  final _readium = FlutterReadium();
  final _controls = ValueNotifier(false);
  late final PlaceKeeper _places = PlaceKeeper(history: widget.book.history);
  StreamSubscription<Locator>? _moves;
  Timer? _applySoon;
  Publication? _publication;
  Locator? _start;
  String? _problem;
  bool _lookOpen = false;
  int _viewNumber = 0;

  Book get book => widget.book;
  Library get library => widget.library;
  ReadingTheme get theme => library.themeFor(book);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start = book.place;
    _open();
  }

  Future<void> _open() async {
    try {
      _setDefaults();
      _moves = _readium.onTextLocatorChanged.listen(_moved);
      final publication = await _readium.openPublication(library.files.url(book.file));
      if (!mounted) return unawaited(_readium.closePublication());
      setState(() => _publication = publication);
    } catch (error) {
      debugPrint('Could not open book: $error');
      if (mounted) {
        setState(() => _problem = 'This book would not open. The file may be damaged or locked with a password.');
      }
    }
  }

  void _setDefaults() {
    _readium.setDefaultPreferences(theme.toEpub());
    _readium.setDefaultPDFPreferences(_pdf(theme));
  }

  PDFPreferences _pdf(ReadingTheme theme) => PDFPreferences(
    layout: theme.scroll ? PDFLayout.scrollVertical : PDFLayout.paginated,
    fit: theme.scroll ? PDFFit.width : PDFFit.page,
    pageSpacing: 8,
  );

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) unawaited(library.save());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _applySoon?.cancel();
    unawaited(_moves?.cancel());
    if (_publication != null) unawaited(_readium.closePublication());
    // After this frame: the library screen is rebuilding right now.
    unawaited(Future.microtask(library.save));
    _controls.dispose();
    super.dispose();
  }

  void _moved(Locator place) {
    if (!mounted) return;
    setState(() {
      _places.moved(place);
      book
        ..place = place
        ..history = _places.history;
    });
    library.saveSoon();
  }

  Future<void> _go(Locator place) async {
    setState(_places.aboutToJump);
    await _readium.goToLocator(place);
  }

  Future<void> _goBack() async {
    final place = _places.takeOffer();
    setState(() {});
    if (place != null) await _readium.goToLocator(place);
  }

  void _changeLook(ReadingTheme next) {
    final previous = theme;
    _places.layoutChanged();
    library.setTheme(book, next);
    _setDefaults();
    setState(() {
      if (!book.isPdf && previous.needsFreshView(next)) {
        _start = book.place;
        _viewNumber++;
      }
    });
    // Sliders fire on every frame; the page only needs the latest value.
    _applySoon ??= Timer(const Duration(milliseconds: 60), () {
      _applySoon = null;
      unawaited(book.isPdf ? _readium.setPDFPreferences(_pdf(theme)) : _readium.setEPUBPreferences(theme.toEpub()));
    });
  }

  Bookmark? get _bookmarkHere {
    final here = _places.current;
    if (here == null) return null;
    for (final b in book.bookmarks) {
      if (b.place.href != here.href) continue;
      final a = b.place.locations?.progression ?? 0, c = here.locations?.progression ?? 0;
      if ((a - c).abs() < 0.0005) return b;
    }
    return null;
  }

  void _toggleBookmark() {
    final here = _places.current, existing = _bookmarkHere;
    if (here == null) return;
    setState(() {
      if (existing != null) {
        book.bookmarks.remove(existing);
      } else {
        book.bookmarks
          ..add(Bookmark(place: here, label: placeName(_publication!, here), created: DateTime.now()))
          ..sort((a, b) => (a.place.locations?.totalProgression ?? 0).compareTo(b.place.locations?.totalProgression ?? 0));
      }
    });
    library.saveSoon();
  }

  void _showPlaces() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => PointerInterceptor(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: PlacesPanel(
          publication: _publication!,
          book: book,
          history: _places.history,
          onChanged: () {
            setState(() {});
            library.saveSoon();
          },
          onGo: (place) {
            Navigator.pop(sheet);
            _controls.value = false;
            unawaited(_go(place));
          },
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final publication = _publication;
    if (_problem != null) {
      return Scaffold(
        appBar: AppBar(title: Text(book.title)),
        body: Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(_problem!, textAlign: TextAlign.center))),
      );
    }
    final page = theme.background;
    return Scaffold(
      backgroundColor: page,
      body: publication == null
          ? Center(child: CircularProgressIndicator(color: theme.text))
          : Stack(
              fit: StackFit.expand,
              children: [
                SafeArea(
                  // The browser engine never reports taps, so its controls stay
                  // on screen and the page starts below them.
                  minimum: kIsWeb ? const EdgeInsets.only(top: 72, bottom: 16) : EdgeInsets.zero,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ReadiumReaderWidget(
                        key: ValueKey(_viewNumber),
                        publication: publication,
                        initialLocator: _start,
                        shouldShowControls: _controls,
                        fontFamilyDeclarations: [for (final font in readerFonts) font.declaration],
                        onInternalLinkActivated: (_) => setState(_places.aboutToJump),
                        loadingWidget: ColoredBox(color: page),
                      ),
                      if (theme.ruler) ReadingRuler(theme: theme),
                    ],
                  ),
                ),
                PageEffects(theme: theme),
                ValueListenableBuilder(
                  valueListenable: _controls,
                  builder: (context, visible, _) => _chrome(visible || _lookOpen || kIsWeb),
                ),
              ],
            ),
    );
  }

  Widget _chrome(bool visible) {
    final scheme = Theme.of(context).colorScheme;
    final here = _places.current;
    final percent = ((here?.locations?.totalProgression ?? 0) * 100).round();
    final marked = _bookmarkHere != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (visible)
          Align(
            alignment: Alignment.topCenter,
            child: PointerInterceptor(
              child: Material(
                color: scheme.surface,
                elevation: 4,
                child: SafeArea(
                  bottom: false,
                  child: Row(
                    children: [
                      IconButton(tooltip: 'Back to library', icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.maybePop(context)),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              here == null ? book.title : placeName(_publication!, here),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text('$percent% read', style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: marked ? 'Remove bookmark' : 'Bookmark this page',
                        icon: Icon(marked ? Icons.bookmark : Icons.bookmark_border), onPressed: _toggleBookmark,
                      ),
                      IconButton(tooltip: 'Contents and bookmarks', icon: const Icon(Icons.toc), onPressed: _showPlaces),
                      IconButton(
                        tooltip: 'Change the look',
                        icon: const Text('Aa', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        onPressed: () => setState(() => _lookOpen = !_lookOpen),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (marked && !visible)
          Align(
            alignment: Alignment.topRight,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(right: 18),
                child: IgnorePointer(child: Icon(Icons.bookmark, size: 22, color: theme.text.withValues(alpha: 0.6))),
              ),
            ),
          ),
        if (_places.offer case final offer? when !_lookOpen)
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: PointerInterceptor(
                  child: Material(
                    color: scheme.inverseSurface,
                    elevation: 6,
                    borderRadius: BorderRadius.circular(28),
                    clipBehavior: Clip.antiAlias,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: scheme.onInverseSurface, padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
                            ),
                            icon: const Icon(Icons.u_turn_left),
                            label: Text(
                              'Back to where you were  ${_PlacesText.percent(offer)}',
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                            ),
                            onPressed: _goBack,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Stay here', color: scheme.onInverseSurface, icon: const Icon(Icons.close),
                          onPressed: () => setState(_places.dismiss),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (_lookOpen)
          Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: FractionallySizedBox(
                heightFactor: 0.52,
                child: PointerInterceptor(
                  child: LookPanel(
                    library: library, book: book, onChanged: _changeLook,
                    onClose: () {
                      _controls.value = false;
                      setState(() => _lookOpen = false);
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

abstract final class _PlacesText {
  static String percent(Locator place) {
    final total = place.locations?.totalProgression;
    return total == null ? '' : '(${(total * 100).round()}%)';
  }
}
