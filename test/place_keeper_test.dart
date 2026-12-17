import 'package:flutter_readium/flutter_readium.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kernleaf/models/place_keeper.dart';

void main() {
  late DateTime clock;
  late PlaceKeeper places;

  Locator page(int n) => Locator(
    href: 'chapter${n ~/ 10}.xhtml',
    type: 'application/xhtml+xml',
    locations: Locations(position: n, progression: (n % 10) / 10, totalProgression: n / 100),
  );
  void read(int from, int to, {int seconds = 30}) {
    for (var n = from; n <= to; n++) {
      places.moved(page(n));
      clock = clock.add(Duration(seconds: seconds));
    }
  }

  setUp(() {
    clock = DateTime(2026);
    places = PlaceKeeper(now: () => clock);
  });

  test('ordinary reading never offers a return', () {
    read(1, 30);
    expect(places.offer, isNull);
    expect(places.history, isEmpty);
  });

  test('a burst of swipes offers the page that was being read', () {
    read(1, 12);
    for (final n in [13, 14, 15, 16]) {
      clock = clock.add(const Duration(milliseconds: 300));
      places.moved(page(n));
    }
    expect(places.offer?.locations?.position, 12);
    expect(places.takeOffer()?.locations?.position, 12);
    places.moved(page(12));
    expect(places.offer, isNull);
    expect(places.history.first.locations?.position, 12);
  });

  test('one accidental page turn is not a jump', () {
    read(1, 5);
    places.moved(page(6));
    expect(places.offer, isNull);
  });

  test('a contents jump offers a return, even after a short stay', () {
    read(1, 5, seconds: 6);
    places.moved(page(6));
    places.aboutToJump();
    places.moved(page(60));
    expect(places.offer?.locations?.position, 6);
    clock = clock.add(const Duration(seconds: 10));
    places.moved(page(61));
    expect(places.offer?.locations?.position, 6);
  });

  test('the offer goes away once the reader settles in the new place', () {
    read(1, 5);
    places.aboutToJump();
    places.moved(page(60));
    clock = clock.add(const Duration(minutes: 1));
    places.moved(page(61));
    expect(places.offer, isNull);
    expect(places.history.single.locations?.position, 5);
  });

  test('changing the font does not look like a jump', () {
    read(1, 20);
    places.layoutChanged();
    places.moved(page(16));
    places.moved(page(24));
    expect(places.offer, isNull);
  });

  test('walking back by hand clears the offer', () {
    read(1, 10);
    for (final n in [11, 12, 13, 14, 13, 12, 11, 10]) {
      places.moved(page(n));
    }
    expect(places.offer, isNull);
  });

  test('history is limited and has no duplicates', () {
    for (var n = 1; n < 60; n++) {
      places.moved(page(n));
      places.aboutToJump();
    }
    expect(places.history.length, PlaceKeeper.historyLimit);
    places.moved(page(3));
    places.aboutToJump();
    places.moved(page(9));
    places.moved(page(3));
    places.aboutToJump();
    expect(places.history.where((h) => h.locations?.position == 3).length, 1);
  });
}
