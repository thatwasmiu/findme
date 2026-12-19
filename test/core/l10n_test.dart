import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/l10n/strings_en.dart';
import 'package:findme/core/l10n/strings_vi.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/features/tracker/domain/trip.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  // Back to the default every other test expects.
  tearDown(() => s = const StringsVi());

  test('the phone language picks Vietnamese only on a Vietnamese phone', () {
    expect(fromLocale(const Locale('vi')), AppLang.vi);
    expect(fromLocale(const Locale('vi', 'VN')), AppLang.vi);
    expect(fromLocale(const Locale('en', 'US')), AppLang.en);
    expect(fromLocale(const Locale('fr')), AppLang.en);
  });

  test('the default is Vietnamese (tests pump the app without main)', () {
    expect(s, isA<StringsVi>());
    expect(currentLang, AppLang.vi);
  });

  group('English time words', () {
    final now = DateTime.parse('2026-10-27T12:00:00Z');
    String at(int ms) =>
        now.add(Duration(milliseconds: ms)).toUtc().toIso8601String();

    setUp(() => s = const StringsEn());

    test('ago', () {
      expect(ago('2026-10-27T11:59:45Z', now: now), 'just now');
      expect(ago('2026-10-27T11:48:00Z', now: now), '12 min ago');
      expect(ago('2026-10-27T09:00:00Z', now: now), '3 h ago');
      expect(ago('2026-10-26T12:00:00Z', now: now), '1 day ago');
      expect(ago('2026-10-24T12:00:00Z', now: now), '3 days ago');
    });

    test('durations and what is left', () {
      expect(duration(45 * 60), '45 min');
      expect(duration(2 * 3600 + 10 * 60), '2 h 10 min');
      expect(remaining(at(25 * 60000), now: now), '25 min left');
      expect(remaining(at(5 * 3600000), now: now), '5 h left');
      expect(remaining(at(3 * 86400000), now: now), '3 days left');
      expect(remaining(at(-1000), now: now), 'expired');
    });

    test('trips and presets', () {
      expect(tripLeft(null, now), 'until I stop');
      expect(
        tripLeft(now.add(const Duration(hours: 1, minutes: 5)), now),
        '1 h 5 min left',
      );
      expect(TripPreset.values.map((p) => p.label), [
        '15 min',
        '1 hour',
        'tonight',
        'until I stop',
      ]);
      expect(Preset.today.label, 'Today');
      expect(autoName(DateTime(2026, 11, 30, 14, 5)), 'Trip 30/11 14:05');
    });

    test('decimal point in English, comma in Vietnamese', () {
      expect(s.decimal('1.5'), '1.5');
      s = const StringsVi();
      expect(s.decimal('1.5'), '1,5');
    });
  });

  test('switching the language saves it and updates s', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final lang = c.read(languageProvider.notifier);

    await lang.set(AppLang.en);
    expect(s, isA<StringsEn>());
    expect(c.read(languageProvider), (lang: AppLang.en, followPhone: false));
    expect((await SharedPreferences.getInstance()).getString(langKey), 'en');

    await lang.set(AppLang.vi);
    expect(s, isA<StringsVi>());
    expect((await SharedPreferences.getInstance()).getString(langKey), 'vi');

    // Back to the phone's language (flutter_test's phone speaks English).
    await lang.set(null);
    expect(currentLang, fromLocale(PlatformDispatcher.instance.locale));
    expect(c.read(languageProvider).followPhone, isTrue);
    expect((await SharedPreferences.getInstance()).getString(langKey), isNull);
  });

  test('a saved choice wins over the phone at start', () async {
    SharedPreferences.setMockInitialValues({langKey: 'vi'});
    await loadLang();
    expect(s, isA<StringsVi>());
    SharedPreferences.setMockInitialValues({langKey: 'en'});
    await loadLang();
    expect(s, isA<StringsEn>());
    SharedPreferences.setMockInitialValues({});
    await loadLang(); // nothing saved: the phone's language
    expect(currentLang, fromLocale(PlatformDispatcher.instance.locale));
  });
}
