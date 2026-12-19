import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:findme/core/l10n/strings.dart';
import 'package:findme/core/l10n/strings_en.dart';
import 'package:findme/core/l10n/strings_vi.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'package:findme/core/l10n/strings.dart';

/// The languages the app speaks. Vietnamese first: it is the web's own.
enum AppLang { vi, en }

/// Every text the app shows: `s.close`, `s.minAgo(12)`.
///
/// ponytail: a global, so code with no BuildContext (repositories, controllers,
/// `core/time/format.dart`) can use it too. Its ceiling: nothing listens to it,
/// so a language change rebuilds the whole app from the root (FindMeApp is
/// keyed by the language). Tests pump FindMeApp without `main`, so the default
/// stays Vietnamese and their Vietnamese finders keep working.
Strings s = const StringsVi();

/// The language [s] speaks now.
AppLang get currentLang => s is StringsEn ? AppLang.en : AppLang.vi;

/// No saved choice: the app follows the phone's language.
bool _followPhone = true;

/// Vietnamese on a Vietnamese phone, English everywhere else.
AppLang fromLocale(Locale locale) =>
    locale.languageCode == 'vi' ? AppLang.vi : AppLang.en;

Strings stringsFor(AppLang lang) => switch (lang) {
  AppLang.vi => const StringsVi(),
  AppLang.en => const StringsEn(),
};

void _use(AppLang lang) => s = stringsFor(lang);

/// SharedPreferences key: 'vi' or 'en'; absent = follow the phone.
const langKey = 'lang';

/// The choice saved on this phone, or null (follow the phone).
Future<AppLang?> savedLang() async {
  try {
    final v = (await SharedPreferences.getInstance()).getString(langKey);
    return AppLang.values.asNameMap()[v];
  } on Object {
    return null; // unreadable: follow the phone
  }
}

/// Before `runApp` (and in the headless tracker): the saved choice, else the
/// phone's language.
Future<void> loadLang() async {
  final saved = await savedLang();
  _followPhone = saved == null;
  _use(saved ?? fromLocale(PlatformDispatcher.instance.locale));
}

/// The language shown, and whether it only follows the phone.
typedef LangChoice = ({AppLang lang, bool followPhone});

/// The account sheet's language switch. FindMeApp watches it and rebuilds.
class LanguageController extends Notifier<LangChoice> {
  @override
  LangChoice build() => (lang: currentLang, followPhone: _followPhone);

  /// [choice] null = follow the phone again. Saved on this phone.
  Future<void> set(AppLang? choice) async {
    final lang = choice ?? fromLocale(PlatformDispatcher.instance.locale);
    _followPhone = choice == null;
    _use(lang);
    state = (lang: lang, followPhone: choice == null);
    try {
      final p = await SharedPreferences.getInstance();
      if (choice == null) {
        await p.remove(langKey);
      } else {
        await p.setString(langKey, choice.name);
      }
    } on Object {
      // not saved: the next start follows the phone again
    }
  }
}

final languageProvider = NotifierProvider<LanguageController, LangChoice>(
  LanguageController.new,
);
