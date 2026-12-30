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
  assets/images/            ← Ferr (the mascot) and the logo
  assets/fonts/             ← Nunito, the app's rounded font (open licence beside it)
  docs/                     ← this guide, the design, the plan, HANDOFF.md
```

## The look

The app looks like a game panel laid over the map: deep navy panels with a dark outline and round corners,
slanted navy tiles for buttons, and gold for the main action (shapes below the table). All the colours live in
`Palette` (`lib/core/theme/palette.dart`). The map keeps its own light OpenStreetMap colours (after `pastelMatrix`),
so the navy stands well clear of it:

| Name | Colour | Used for |
|---|---|---|
| `panel`, `panelDeep` | navy `#1E3A6E` to `#15294D` | the panel gradient (cards, the top bar); `panelDeep` is also the page behind sheets and dialogs |
| `tile` | `#2C5196` | raised buttons and pills, the 📷 button, photo frames, stop bubbles |
| `field` | `#0F2142` | the sunken well of text fields |
| `edge`, `glow` | `#0B1730`, `#3B5C99` | the 2 px dark outline and hard drop; the bright inner edge of a panel |
| `gold`, `goldEdge`, `onGold` | `#F5B83D`, `#A8740F`, `#3A2600` | the main action (Chia sẻ, a selected pill, live sharing on, switches), its darker rim, the text on it |
| `accent` | light gold `#FFD27A` | accent icons and links on a panel |
| `ink`, `muted` | `#F3F6FC`, `#AFC3E6` | text; secondary text |
| `rec`, `recDot` | red `#D92D20`, `#FF7A6E` | the record button's fill while recording (white ■ on it) and friend-request counts; the record dot on a navy tile |
| `live` | green `#7CE0A0` | the dot while live sharing runs |
| `error` | `#FF8A80` | problem text, readable on navy |
| `pink` | `#F48FB1`, Ferr's camera | only Ferr and the rings around faces |
| `land` | `#FFFFF6` | what is drawn under the map tiles (the home-screen widget) |

**Shapes (the slanted look, 2026-12-15; level boards, 2026-12-29).** Small parts lean, in the manner of a stylish game
menu; boards don't, because on something that large a leaning edge looks crooked. Panels, sheets and dialogs have level
edges and round corners (`panelShape`, `sheetShape`, `boardRadius` in `card_box.dart`) and only a soft shadow. The leaning
shapes are in `shapes.dart`: `QuadBorder`, four straight edges with none quite level, is a trip's tile. `SlantBorder` is a parallelogram that leans right,
for pills, the top bar's tiles, the chips beside the map buttons, name plates and snack bars. Button words are bold
italic, and every hard drop goes down and to the right (`slantShadow`, 3 by 4 px). The round map buttons (🧳, record,
live, 📷) stay round on purpose: the owner wanted them kept as circles.

`card_box.dart` holds the pieces: `CardBox` (the panel, with a short gold tab on its left edge), `panelShape`,
`softOutline` (the 2 px outline), `softShadow` (the straight-down drop the round buttons keep), `slantShadow` and
`panelShadows`. The top bar (`top_bar.dart`) shows the look in one place: Ferr's face in a gold frame, tipped a
little, beside the name and your last point (a tap takes the map there), a big gold Chia sẻ, three slanted tiles that
open a page (Bạn bè, Chuyến đi, Tài khoản; the icon beside the word, or over it with large phone text), and the days
in one sunken track (`date_filter.dart`), so choosing days never looks like a button that opens something. `Pill`
takes an optional `icon`. A page of settings uses `MenuPanel` (one flat rounded card per category, its
name above) and `MenuRow` (`menu_row.dart`): icon, name, how it is set now in words or as a little picture (`preview`), and
an arrow. `openSetting` opens a row's choices in a sheet of their own. `PillStyle.danger` is the dark pill with a red rim and
red words, for Thu hồi and Xoá. The Chia sẻ sheet (`shares_sheet.dart`) shows the look on a sheet: a tipped gold link
badge by the title, slanted gold name plates over its parts ("Link mới", "Link đang chia sẻ" with the count of live
links), the new-link form in one panel, and each link as a panel with a green diamond while it works. Use `Pill` and `CardBox` rather
than new colours so a screen keeps this look; Material widgets (dialogs, sheets, switches, snack bars) pick it up from
`buildTheme()`, which is a dark theme. The paw and friend colours (`trail/domain/colors.dart`) stay the web's, so a
trail looks the same on both. The home-screen widget's frame (`res/drawable/trail_widget_bg.xml`) has not changed yet.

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
