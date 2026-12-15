# 03. Project structure

## Folders

```
findme/
  lib/                      ← the app's Dart code (like web/src)
    main.dart               ← entry point: reads config, starts the app
    app.dart                ← picks the screen: welcome card or map
    core/                   ← shared by every feature
      config/               ← AppConfig (the four config values)
      errors/               ← AppError and its kinds (AuthExpired, NetworkError, …)
      network/              ← ApiClient: every API call goes through it
      storage/              ← Prefs: small settings kept on the phone
      theme/                ← Palette (calm map colours), ThemeData (the Nunito font, buttons, sheets, dialogs)
      time/                 ← "12 phút trước", "2 giờ 10 phút", "HH:mm"
      widgets/              ← Pill, CardBox, Notice (the web's .pill, .card, .notice), MapBackdrop
    features/
      auth/                 ← sign-in with Cognito
      trail/                ← the map, paw prints, date filter, day diary
      replay/               ← ▶️ replay alone or together
      shares/               ← 🔗 share links
      friends/              ← 👥 friends
  test/                     ← tests, same folder layout as lib/
  integration_test/         ← a full-app test that runs on the emulator
  android/  ios/            ← native project shells (rarely touched)
  config/                   ← example.json (committed), dev.json / prod.json (yours, not committed)
  assets/images/            ← Furr (the mascot) and the logo
  assets/fonts/             ← Nunito, the app's rounded font (open licence beside it)
  docs/                     ← this guide, the design, the plan, HANDOFF.md
```

## The look

The colours are calm paper-map colours picked to sit on the OpenStreetMap tiles, and all live in `Palette`
(`lib/core/theme/palette.dart`). The tiles are near-white with pink motorways and peach roads (after
`pastelMatrix`), so nothing you press is pink or peach:

| Name | Colour | Used for |
|---|---|---|
| `blue` | deep navy `#1E3A6E` | selected pills, filled buttons, the 📷 and live 📍 buttons. White text on it |
| `blueDeep` | `#15294D` | blue text and icons on white (links, badges, spinners) |
| `blueSoft` | `#E3E9F3` | soft fills: photo frames, stop bubbles, text selection |
| `sand` | stone `#F1EEEA` | text fields, soft pills, dividers |
| `ink`, `muted` | `#2E2A28`, `#6B645E` | text; secondary text |
| `line` | `#E2DCD4` | the 1 px edge on cards, pills, sheets and dialogs |
| `rec` | red `#D92D20` | the record button (its dot, and its fill while recording, white ■ on it) and the top bar's friend-request count |
| `pink` | `#F48FB1`, Furr's camera | only Furr and the rings around faces |
| `page` | `#FAF8F5` | screens, sheets, dialogs |

Cards and buttons get a thin edge (`softOutline`) and a soft blurred shadow (`softShadow`), both in `card_box.dart`,
so white panels stay apart from the near-white map. The top bar (`top_bar.dart`) shows the look in one place: the name and your last point on the first row, then four
equal buttons with a Material icon over a word (Chia sẻ filled blue, the others stone grey); `Pill` takes an optional
`icon` for the same reason. Use `Pill` and `CardBox` rather than new colours so a screen
keeps this look; Material widgets (dialogs, sheets, switches, snack bars) pick it up from `buildTheme()`. The paw and
friend colours (`trail/domain/colors.dart`) stay the web's, so a trail looks the same on both.

## Inside a feature: three layers

Each folder under `features/` has up to three sub-folders:

| Layer | Contains | Knows about Flutter? | Example |
|---|---|---|---|
| `domain/` | Data shapes and pure logic | No | `trail_math.dart`: `timeline()`, `tailFrom()` |
| `data/` | Talking to the outside world (API, storage) | No | `track_repository.dart`: `GET /track` |
| `presentation/` | Screens, widgets, and the **controllers** that hold state | Yes | `trail_controller.dart`, `map_view.dart` |

The rule: arrows point **down** only. Presentation uses data and domain; data uses domain; domain uses nothing.
This keeps the logic testable without a phone and lets you swap the API layer without touching screens.

Most `domain/` code is a line-by-line port of the web's TypeScript (`trail.ts`, `dateRange.ts`), with the web's own
tests ported too. When you change behaviour, change both, or the web and the app drift apart.

## How state works: Riverpod in two minutes

A **provider** is a named, shared piece of state or a shared object. Widgets **watch** providers and rebuild when they
change. Three kinds are used here:

```dart
// 1. A shared object (no changing state): the API client
final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(...));

// 2. State with methods (a "controller"): the trail on screen
final trailControllerProvider = NotifierProvider<TrailController, TrailState>(TrailController.new);

// 3. Derived state: computed from other providers
final signedInProvider = Provider<bool>((ref) => ref.watch(authControllerProvider) == AuthPhase.signedIn);
```

In a widget:

```dart
class TopBar extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(trailControllerProvider);           // rebuild when the trail changes
    final ctl = ref.read(trailControllerProvider.notifier);  // call methods, e.g. ctl.setRange(...)
    ...
  }
}
```

**Signing out wipes everything.** Every account-scoped controller (trail, replay, friends) does
`ref.watch(signedInProvider)` in its `build()`. When you sign out, that value changes, Riverpod rebuilds those
controllers, and they start empty. The next person to sign in on the phone never sees the previous account's data.

## One request, end to end

What happens when you tap **7 ngày**:

1. `DateFilter` (presentation) calls `onChange(presetRange(Preset.d7, now))`.
2. `TopBar` passed `TrailController.setRange` as that callback; it stores the range and calls `load()`.
3. `load()` asks `TrackRepository.fetch(range)` (data).
4. `TrackRepository` calls `ApiClient.send('GET', '/track', query: {...})`.
5. `ApiClient` gets a token from `AuthRepository.getAccessToken()` (renewing it if needed), sends the request with
   `Authorization: Bearer …`, and turns HTTP statuses into typed errors: 401 → `AuthExpired`, 403 →
   `AccountMissing`, no answer → `NetworkError`, other → `ApiStatus`.
6. `TrackRepository` turns the JSON into a `Track` (domain) or maps `ApiStatus(400)` to `HttpError(400)`.
7. Back in `load()`: success → new state; `AuthExpired` → sign out; `HttpError(400)` → "Chọn tối đa 31 ngày một lần
   nhé 📅".
8. Every widget watching `trailControllerProvider` (map, top bar, trail sheet) rebuilds.

## Where errors are turned into words

| Error | Mapped in | Shown as |
|---|---|---|
| HTTP status → `AppError` | `core/network/api_client.dart` | (nothing yet) |
| 400/404/409 → feature error | each `*_repository.dart` | (nothing yet) |
| `AppError` → Vietnamese text | the controller or sheet that made the call | the same words as the web |

Next: [04. Sign-in](04-auth.md).
