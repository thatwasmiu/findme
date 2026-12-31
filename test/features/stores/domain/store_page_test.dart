import 'package:findme/features/stores/domain/map_store.dart';
import 'package:findme/features/stores/domain/store_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const pdf = 'https://shop.example/menu.pdf';
  late StorePage page;
  setUp(() => page = StorePage());

  test('a file Android can only download: to the browser, not for ever', () {
    // Android asks for the same address again each time the answer turns out to be a file.
    final said = [
      for (var i = 0; i < 3; i++) page.decide(pdf, mainFrame: true),
    ];
    expect(said, [StoreLink.stay, StoreLink.stay, StoreLink.phone]);
    expect(page.loading, isFalse);
    // Tapped again later: the same once more.
    expect(page.decide(pdf, mainFrame: true), StoreLink.stay);
  });

  test('the same page opened again and again is not a file', () {
    for (var i = 0; i < 5; i++) {
      expect(page.decide(pdf, mainFrame: true), StoreLink.stay);
      page.moved();
    }
  });

  test('frames asking for the same address are not counted', () {
    for (var i = 0; i < 5; i++) {
      expect(page.decide(pdf, mainFrame: false), StoreLink.stay);
    }
  });

  test('a failed page stays failed until the next one starts', () {
    page
      ..started()
      ..error(-2, mainFrame: true)
      ..finished();
    expect((page.loading, page.failed), (false, true));
    page.started();
    expect((page.loading, page.failed), (true, false));
  });

  test('a picture that fails is not the page', () {
    page
      ..started()
      ..error(-2, mainFrame: false);
    expect((page.loading, page.failed), (true, false));
  });

  test('left for another page while loading: that one is still loading', () {
    page
      ..started()
      ..error(-999, mainFrame: true);
    expect((page.loading, page.failed), (true, false));
  });

  test('a refused redirect: the first page says so, a later one stays', () {
    page
      ..started()
      ..error(102, mainFrame: true);
    expect((page.loading, page.failed), (false, true));
    page
      ..started()
      ..finished()
      ..started()
      ..error(102, mainFrame: true);
    expect((page.loading, page.failed), (false, false));
  });
}
