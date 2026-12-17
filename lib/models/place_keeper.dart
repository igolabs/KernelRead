import 'package:flutter_readium/flutter_readium.dart';

/// Works out when a reader has lost their place, and remembers where it was.
///
/// Ordinary reading means pausing on each page. A place the reader paused at is
/// their "anchor". Moving a long way without pausing (a burst of swipes, a fling
/// of the scroll) or jumping on purpose (contents, search, a link) offers the
/// anchor back through [offer].
class PlaceKeeper {
  PlaceKeeper({List<Locator> history = const [], this.now = DateTime.now}) : _history = [...history];

  /// A pause this long counts as reading.
  static const pause = Duration(seconds: 5);

  /// A pause this long at the new place means the move was intended.
  static const settled = Duration(seconds: 40);

  /// Rough page count that turns a quick move into a jump.
  static const jumpDistance = 3;
  static const historyLimit = 20;

  final DateTime Function() now;
  final List<Locator> _history;

  Locator? _anchor, _current;
  DateTime? _arrived;
  int _moves = 0;
  DateTime? _ignoreUntil;

  /// The place to offer a return to, or `null`.
  Locator? offer;

  Locator? get current => _current;

  /// Places the reader left by jumping, newest first.
  List<Locator> get history => List.unmodifiable(_history);

  /// Changing the font or spacing moves page boundaries. Those moves are not
  /// the reader's, so they must not trigger an offer.
  void layoutChanged() => _ignoreUntil = now().add(const Duration(seconds: 2));

  /// Call for every position the reading engine reports.
  void moved(Locator to) {
    final time = now();
    final from = _current, arrived = _arrived;
    if (from != null && _same(from, to)) return;
    _current = to;
    _arrived = time;

    if (from == null || arrived == null) {
      _anchor = to;
      return;
    }
    if (_ignoreUntil?.isAfter(time) ?? false) {
      // Follow the reflow, but only if the reader was at their anchor.
      if (_anchor != null && _same(_anchor!, from)) _anchor = to;
      return;
    }
    final stayed = time.difference(arrived);
    if (stayed >= pause) {
      _anchor = from;
      _moves = 0;
      if (stayed >= settled) offer = null;
    }
    _moves++;
    final anchor = _anchor;
    if (anchor == null) return;
    if (_distance(anchor, to) >= jumpDistance) {
      if (offer == null) _remember(anchor);
    } else if (offer != null && _distance(offer!, to) == 0) {
      offer = null; // Found their own way back.
    }
  }

  /// Call just before the app itself moves the reader somewhere.
  void aboutToJump() {
    final from = _current;
    if (from == null) return;
    _remember(from);
    _anchor = from;
    // The arrival must not read as a second jump from the same anchor.
    _arrived = now();
  }

  /// Takes the offer. The caller then navigates to the returned place.
  Locator? takeOffer() {
    final target = offer;
    offer = null;
    if (target != null) {
      _anchor = target;
      _current = null;
      _arrived = null;
      _moves = 0;
    }
    return target;
  }

  void dismiss() {
    offer = null;
    _anchor = _current;
    _moves = 0;
  }

  void _remember(Locator place) {
    offer = place;
    _history.removeWhere((old) => _same(old, place));
    _history.insert(0, place);
    if (_history.length > historyLimit) _history.removeLast();
  }

  int _distance(Locator a, Locator b) {
    final pa = a.locations?.position, pb = b.locations?.position;
    if (pa != null && pb != null) return (pa - pb).abs();
    // Without positions, count moves instead.
    return _same(a, b) ? 0 : _moves;
  }

  static bool _same(Locator a, Locator b) =>
      a.href == b.href &&
      ((a.locations?.progression ?? 0) - (b.locations?.progression ?? 0)).abs() < 0.0005;
}
