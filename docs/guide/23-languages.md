# 23. Languages: Vietnamese and English

The app speaks Vietnamese (the web's own words, copied verbatim) and English. On a Vietnamese phone it starts in
Vietnamese, on any other phone in English, and the account sheet lets you pick. This chapter explains where the words
live, how the language is chosen, and how to add a new text.

## 1. Where the words live

```
lib/core/l10n/
  strings.dart      abstract class Strings: one getter or method per text
  strings_vi.dart   class StringsVi implements Strings: the Vietnamese
  strings_en.dart   class StringsEn implements Strings: the English
  l10n.dart         AppLang, the global `s`, the saved choice, languageProvider
```

Every widget, controller and repository reads its texts from one global, `s`:

```dart
import 'package:findme/core/l10n/l10n.dart';

Text(s.close);                       // a getter: "Đóng" / "Close"
Notice(s.friendRemoved(f.name));     // a method for a text with a value in it
```

Because both language classes `implements Strings`, a text missing in one language is a compile error, not a blank
button on a phone. Code comments stay as they were (they may quote the Vietnamese).

> **Web dev note.** On the web this would be an i18n library and JSON files keyed by string ids. Here the "keys" are
> Dart getters, so a typo is caught by the analyzer and "find usages" works.

Why not Flutter's own `flutter_localizations` + `intl` + ARB files? They need new packages (and a regenerated
`pubspec.lock`), and they hand texts out through `BuildContext`, which repositories and `core/time/format.dart` don't
have. A plain class is enough for two languages. The price: Material's own widgets (date picker, text selection
menu) stay in their default English in both languages, as before.

## 2. How the language is chosen

1. **At start** (`main`, and the headless tracker `trackerBoot` / `tripCommand`): `loadLang()` reads the
   SharedPreferences key `lang` (`vi` or `en`). Nothing saved = follow the phone: `fromLocale(phone locale)` is
   Vietnamese when the language code is `vi`, English for everything else.
2. **In the app:** 👤 Tài khoản → **Ngôn ngữ / Language**: *Theo điện thoại / Follow phone*, *Tiếng Việt*, *English*.
   Signed out, the welcome card has a small **VI / EN** switch. Both call `languageProvider.notifier.set(choice)`
   (`null` = follow the phone again): it saves the key, swaps `s` and changes the provider's state.
3. **The switch rebuilds everything.** `FindMeApp` watches `languageProvider`; the `MaterialApp` is keyed by the
   language and gets a fresh navigator, so the whole tree is built again with the new `s`. Open sheets and dialogs
   close (that's why the account sheet closes when you pick a language). This is a `ponytail:` shortcut: nothing
   listens to `s` itself.
4. **Tests** pump `FindMeApp` without `main`, so `s` keeps its default, `StringsVi()`, and every existing test that
   finds Vietnamese text still passes. A test that wants English sets `s = const StringsEn()` and puts it back in
   `tearDown` (see `test/core/l10n_test.dart`).

## 3. Adding a text

1. Add the member to `Strings`, under the comment of its feature:

   ```dart
   String get saveBag;                    // a plain text
   String friendsNow(String name);        // a text with a value
   String tripCount(int n);               // a count: English needs a singular
   ```

2. Add it to **both** `StringsVi` (the web's Vietnamese, verbatim) and `StringsEn`:

   ```dart
   @override
   String get saveBag => 'Lưu túi';
   @override
   String friendsNow(String name) => 'Bạn và $name đã là bạn bè 🎉';
   @override
   String tripCount(int n) => '🧳 $n chuyến đi';
   ```

   ```dart
   @override
   String get saveBag => 'Save bag';
   @override
   String friendsNow(String name) => 'You and $name are friends now 🎉';
   @override
   String tripCount(int n) => n == 1 ? '🧳 1 trip' : '🧳 $n trips';
   ```

3. Use it: `Pill(label: s.saveBag)`. A widget that was `const Text('…')` can't stay `const` once it reads `s`: move
   the `const` down to the parts that still are (`style: const TextStyle(…)`).

Rules of thumb:

- **Same English as the web.** The web app has the same English; the glossary there and here: dấu chân = paw prints,
  hành trình = journey, Vị trí trực tiếp = Live location, chuyến đi = trip, link chia sẻ = share link, bạn bè =
  friends, lời mời = request, túi = bag, ghim = pin. *Find Me* and *Furr* are never translated.
- **Tone:** warm, light, short, sentence case; keep the emoji. "…nhé" is a friendly tone, not "please".
- **Numbers:** dates stay `dd/MM` and times 24 h in both languages; decimals go through `s.decimal('1.5')`, which
  gives `1,5` in Vietnamese and `1.5` in English.
- **Time words** (`vừa xong`, `12 phút trước`, `còn 25 phút`…) are methods in the *Time words* section, used by
  `core/time/format.dart`. Change them there, not in the callers.
- **A local variable named `s`** hides the global: Dart then reads `s.close` on your local object. Name locals
  `st`, `link`, `stop`… in any function that also shows text.

## 4. What the server is told

The server words some texts itself: the sign-up code mail and the push notifications (trip ended, link expired). So
the app sends its language:

- `POST /signup` body gets `lang: 'vi' | 'en'` (`AuthRepository.signUp`);
- `PUT /me/push` body gets `lang` too (`PushRepository.register`), and `PushController` registers the phone again
  when the language changes, so the next push comes in the new language (best effort: offline, it waits for the next
  start).

A server that ignores `lang` keeps answering in Vietnamese. Error texts the server or our Cognito triggers send to be
shown as they are (`AuthError.detail`, e.g. a wrong invite code) stay in the server's language.

## 5. Android's own texts

The home-screen widget, the Quick Settings tile and the reminders notification channel are drawn by Kotlin, not
Flutter. Their texts are Android resources:

```
android/app/src/main/res/values/strings.xml      English (the default)
android/app/src/main/res/values-vi/strings.xml   Vietnamese
```

Kotlin reads them with `context.getString(R.string.tile_label)` (or `getQuantityString` for "1 day ago" / "2 days
ago"); XML with `@string/widget_empty`. These follow the **phone's** language, not the choice in the account sheet:
Android picks `values-vi` on a Vietnamese phone. Keep their words the same as the matching Dart texts (`ago()`,
`tripLeft()`). The app name comes from the flavors in `build.gradle.kts` (`resValue`), so don't add `app_name` to
`strings.xml` (it would be defined twice). A trip name made in Dart ("Chuyến đi 30/11 14:05" / "Trip 30/11 14:05")
reaches Kotlin already written.

## 6. What stays Vietnamese (for now)

- **iOS permission texts** in `ios/Runner/Info.plist` (location, camera, microphone, photos). Translating them needs
  `InfoPlist.strings` files added to the Xcode project, which can't be done without a Mac here.
- Texts the server sends ready-made, until the server reads `lang` (§4).
- Material's own widgets stay English in both languages (§1); the 🐞 debug console is English.
