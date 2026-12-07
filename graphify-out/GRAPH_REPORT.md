# Graph Report - findme  (2026-12-07)

## Corpus Check
- 223 files · ~151,016 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 41 file(s) not represented in the graph (top: .xml 15, (none) 5, .plist 5)

## Summary
- 3166 nodes · 4820 edges · 190 communities (166 shown, 24 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS · INFERRED: 16 edges (avg confidence: 0.94)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `1bebb7f8`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- models.dart
- friend_models.dart
- debug_log.dart
- tracker_fakes.dart
- map_view.dart
- replay_controller.dart
- pins_repository.dart
- tracker_controller.dart
- pin.dart
- shares_sheet.dart
- authControllerProvider
- share.dart
- fakes.dart
- trail_math.dart
- bag_editor.dart
- with
- tracker_controller_test.dart
- AppDelegate
- app_config.dart
- avatar_crop.dart
- bag_widgets.dart
- dependencies
- pin_sheet.dart
- card_box.dart
- paw_layer.dart
- bag.dart
- pins_ui_test.dart
- date_range.dart
- tile_math.dart
- pins_repository_test.dart
- widget_updater_test.dart
- trail_controller.dart
- auth_controller.dart
- tracker_store.dart
- trail_widget.dart
- map_screen.dart
- render.dart
- friends_controller.dart
- friends_sheet.dart
- bag_repository.dart
- bag_sheet.dart
- add_pin_sheet.dart
- fix.dart
- TrailWidgetProvider.kt
- hachiware.dart
- replay_bar.dart
- widget_updater.dart
- tile_cache.dart
- render.dart
- client_files.dart
- auth_repository_test.dart
- format.dart
- debug_console.dart
- welcome_screen.dart
- point_queue.dart
- BootReceiver.kt
- SpikeEntry
- session_store.dart
- package:mocktail/mocktail.dart
- friendsControllerProvider
- trail_sheet.dart
- file_day_log.dart
- track_button.dart
- auth_repository_test.dart
- pins_controller.dart
- colors.dart
- tile_cache_test.dart
- bag_icons.dart
- app_errors.dart
- Mock
- static const
- trip.dart
- authControllerProvider
- top_bar.dart
- List
- home_widget_host.dart
- live_trail_widget.dart
- package:findme/core/theme/palette.dart
- prefs.dart
- TripTileService
- rules
- Find Me Flutter app built and pushed; local Android toolchain blocked (no admin, 8.8 GB free)
- geolocator_source_test.dart
- trips_sheet.dart
- package:findme/features/trail/domain/colors.dart
- trips_sheet_test.dart
- package:flutter_riverpod/flutter_riverpod.dart
- freezed
- StatelessWidget
- friend_pins_controller.dart
- package:findme/features/auth/presentation/auth_controller.dart
- ConsumerState
- upload_policy.dart
- TripBridge
- shares_sheet_test.dart
- Cheatsheet
- friends_repository.dart
- trail_controller_test.dart
- ConsumerState
- location_source.dart
- guide/README.md
- Review Focus
- date_filter.dart
- File Structure
- Find Me tracker on real devices: review fixes, token API wiring, emulator/iPhone bugs, map polish
- Find Me mobile app (Flutter): design
- AppDelegate.swift
- Review Focus
- Find Me tracker (replaces Overland): design
- Review Focus
- Home-screen widget: where I am now
- version.dart
- .onReceive
- Find Me tracker (replaces Overland): built, final-review fixes half done
- 04. Sign-in (Cognito) and secure storage
- MainActivity.kt
- 01. Install the tools on Windows
- hachiware_test.dart
- Review Focus
- fake_adapter.dart
- 02. Running the app
- 1. What and why
- Chapter 16: Photo pins
- live_sender_test.dart
- account_sheet_test.dart
- 14. Store accounts and app IDs (Apple and Google)
- package:flutter_test/flutter_test.dart
- 15. Background tracking (Find Me replaces Overland)
- return
- day_log.dart
- Google Play: background location (drafts)
- Evidence & Data
- 05. The map and paw prints
- 10. Testing
- 13. Later: iOS without a Mac, signing, App Store and Play Store
- DebugEntry
- 1. What and why
- 17. Home-screen widget (where am I now)
- 03. Project structure
- package:findme/features/pins/domain/pin.dart
- Chapter 18: The bag and your avatar
- CLAUDE.md
- 00. Flutter for web developers
- 11. Code generation, lints, formatting
- 12. CI with GitHub Actions
- package:findme/features/tracker/data/tracker_store.dart
- 06. Date filter and live refresh
- 08. Replay
- 09. Share links and friends
- account_sheet.dart
- LaunchImage.imageset/README.md
- trips_repository.dart
- package:findme/core/config/app_config.dart
- Chapter 20: Live positions over MQTT
- LastPoint
- Live positions over MQTT, phone side: design
- package:findme/core/theme/palette.dart
- package:findme/core/storage/prefs.dart
- upload_policy_test.dart
- Files Changed
- MemoryTrackerStore
- dart:math
- TrackerController
- trail_painting.dart
- Chapter 19: Trips
- package:findme/features/bag/domain/bag.dart
- Fix
- app_config.dart
- idle
- _SharesSheetState
- main.dart
- palette.dart
- DebugLog
- authControllerProvider
- DebugHttpLog
- _HachiwareState
- geolocator_source.dart
- LiveLink
- MockTrips

## God Nodes (most connected - your core abstractions)
1. `dependencies` - 21 edges
2. `authControllerProvider` - 20 edges
3. `Find Me Flutter app built and pushed; local Android toolchain blocked (no admin, 8.8 GB free)` - 20 edges
4. `Find Me tracker on real devices: review fixes, token API wiring, emulator/iPhone bugs, map polish` - 19 edges
5. `TrackerController` - 18 edges
6. `friendsControllerProvider` - 17 edges
7. `Cheatsheet` - 16 edges
8. `trackerControllerProvider` - 16 edges
9. `File Structure` - 16 edges
10. `nowProvider` - 16 edges

## Surprising Connections (you probably didn't know these)
- `Where things stand` --references--> `FindMeWidget`  [INFERRED]
  docs/HANDOFF.md → ios/FindMeWidget/FindMeWidget.swift
- `Where things stand` --references--> `AppDelegate`  [INFERRED]
  docs/HANDOFF.md → ios/Runner/AppDelegate.swift
- `First native code: how Dart and Swift / Kotlin talk` --references--> `MainActivity`  [INFERRED]
  docs/guide/15-background-tracking.md → android/app/src/main/kotlin/app/findme/findme/MainActivity.kt
- `Find Me Tracker Implementation Plan` --references--> `AppDelegate`  [INFERRED]
  docs/superpowers/plans/2026-11-04-findme-tracker.md → ios/Runner/AppDelegate.swift
- `The two Android pieces` --references--> `BootReceiver`  [INFERRED]
  docs/guide/17-home-screen-widget.md → android/app/src/main/kotlin/app/findme/findme/BootReceiver.kt

## Import Cycles
- None detected.

## Communities (190 total, 24 thin omitted)

### Community 0 - "models.dart"
Cohesion: 0.06
Nodes (43): class, hash, identical, null, orElse, _self, _stops, _that (+35 more)

### Community 1 - "friend_models.dart"
Cohesion: 0.09
Nodes (35): _, avatar, class, friends, hash, id, identical, _incoming (+27 more)

### Community 2 - "debug_log.dart"
Cohesion: 0.04
Nodes (45): add, appDio, at, clear, _code, _cut, debugConsoleEnabled, error (+37 more)

### Community 3 - "tracker_fakes.dart"
Cohesion: 0.02
Nodes (90): accept, access, afterRequest, body, build, calls, connect, connects (+82 more)

### Community 4 - "map_view.dart"
Cohesion: 0.05
Nodes (36): avatar, build, clock, color, createState, didUpdateWidget, dispose, _fitted (+28 more)

### Community 5 - "replay_controller.dart"
Cohesion: 0.09
Nodes (20): build, clock, clockAt, copyWith, cycleSpeed, finish, own, playing (+12 more)

### Community 6 - "pins_repository.dart"
Cohesion: 0.04
Nodes (49): _api, _call, _cfg, _chunk, _clientOn, _clientStrike, _clientStrikes, _cookie (+41 more)

### Community 7 - "tracker_controller.dart"
Cohesion: 0.03
Nodes (71): _clearTrip, _command, copyWith, endTrip, _expired, _failed, _failures, _fixes (+63 more)

### Community 8 - "pin.dart"
Cohesion: 0.05
Nodes (39): best, bestM, Bubble, _cellPx, cells, count, createdAt, d (+31 more)

### Community 9 - "shares_sheet.dart"
Cohesion: 0.05
Nodes (37): _bag, _bagOk, build, _busy, _create, createState, _custom, dispose (+29 more)

### Community 10 - "authControllerProvider"
Cohesion: 0.16
Nodes (14): appConfigProvider, DebugSheet, build, WelcomeScreen, _form, BagFull, build, linkOpenerProvider (+6 more)

### Community 11 - "share.dart"
Cohesion: 0.14
Nodes (24): bag, class, hash, id, identical, null, operator, orElse (+16 more)

### Community 12 - "fakes.dart"
Cohesion: 0.09
Nodes (20): a, baseOverrides, clear, clearToday, f, fakeAuth, p, quietFriends (+12 more)

### Community 13 - "trail_math.dart"
Cohesion: 0.06
Nodes (36): a, at, b, byName, cursor, end, f, friendAsk (+28 more)

### Community 14 - "bag_editor.dart"
Cohesion: 0.06
Nodes (30): _back, _busy, createState, _dirty, dispose, _draft, _edit, _err (+22 more)

### Community 15 - "with"
Cohesion: 0.07
Nodes (31): env, name, runs-on, steps, CFG, TZ, if, name (+23 more)

### Community 16 - "tracker_controller_test.dart"
Cohesion: 0.05
Nodes (39): PointQueue, dir, fx, main, q, answer, base, c (+31 more)

### Community 17 - "AppDelegate"
Cohesion: 0.19
Nodes (4): 2. Code, First native code: how Dart and Swift / Kotlin talk, Task 10: iOS significant-location relaunch, AppDelegate

### Community 18 - "app_config.dart"
Cohesion: 0.08
Nodes (22): AppConfig, ApiClient, _cfg, _dio, send, _token, TokenGetter, call (+14 more)

### Community 19 - "avatar_crop.dart"
Cohesion: 0.09
Nodes (18): _busy, c, _clear, createState, _CropPainter, dispose, _err, _img (+10 more)

### Community 20 - "bag_widgets.dart"
Cohesion: 0.07
Nodes (27): _avatarBg, _bagBody, bagCream, bagInk, _bagRim, _bagShape, border, borderWidth (+19 more)

### Community 21 - "dependencies"
Cohesion: 0.05
Nodes (41): dependencies, battery_plus, dio, flutter, flutter_image_compress, flutter_map, flutter_riverpod, flutter_secure_storage (+33 more)

### Community 22 - "pin_sheet.dart"
Cohesion: 0.06
Nodes (30): _act, by, _c, child, createState, dispose, _err, _failed (+22 more)

### Community 23 - "card_box.dart"
Cohesion: 0.22
Nodes (7): build, CardBox, child, error, Notice, padding, text

### Community 24 - "paw_layer.dart"
Cohesion: 0.13
Nodes (13): best, bestD, build, camera, color, maxPx, nearestPrint, paint (+5 more)

### Community 25 - "bag.dart"
Cohesion: 0.08
Nodes (25): avatarPath, canAdd, clamp, copyWith, cropSquare, fromJson, href, image (+17 more)

### Community 26 - "pins_ui_test.dart"
Cohesion: 0.06
Nodes (26): PinInput, GeoApi, PinPicker, asked, askPermission, at, build, error (+18 more)

### Community 27 - "date_range.dart"
Cohesion: 0.07
Nodes (29): a, b, capExpiry, contains, customRange, f, from, hashCode (+21 more)

### Community 28 - "tile_math.dart"
Cohesion: 0.08
Nodes (24): cx, cy, half, hashCode, operator, sizePx, t, tileRect (+16 more)

### Community 29 - "pins_repository_test.dart"
Cohesion: 0.07
Nodes (25): main, api, bodies, calls, close, cookieOk, count, dio (+17 more)

### Community 30 - "widget_updater_test.dart"
Cohesion: 0.07
Nodes (25): HomeWidgetHost, WidgetHost, append, base, clear, clears, CountingHost, days (+17 more)

### Community 31 - "trail_controller.dart"
Cohesion: 0.08
Nodes (23): copyWith, error, _friends, go, load, loading, _now, _paused (+15 more)

### Community 32 - "auth_controller.dart"
Cohesion: 0.17
Nodes (17): prefsProvider, authRepositoryProvider, AuthController, AuthPhase, build, expired, noAccount, signIn (+9 more)

### Community 33 - "tracker_store.dart"
Cohesion: 0.05
Nodes (43): _cached, enabled, forget, _friendsKey, indicator, _indicatorKey, lastFriends, lastLinks (+35 more)

### Community 34 - "trail_widget.dart"
Cohesion: 0.09
Nodes (22): Fix, FriendPart, TrackAnswer, TrackPoint, DayTrail, TileKey, clear, days (+14 more)

### Community 35 - "map_screen.dart"
Cohesion: 0.08
Nodes (16): Spot, _adding, _closeSheets, createState, dispose, _life, onTap, _openPinId (+8 more)

### Community 36 - "render.dart"
Cohesion: 0.13
Nodes (13): area, bytes, canvas, cat, _decode, _hachiwareHeight, here, image (+5 more)

### Community 37 - "friends_controller.dart"
Cohesion: 0.08
Nodes (23): answer, apply, ask, copyWith, FriendsController, friendsPollMs, FriendsState, _list (+15 more)

### Community 38 - "friends_sheet.dart"
Cohesion: 0.09
Nodes (19): actions, _busy, _change, _check, _code, _confirm, createState, dispose (+11 more)

### Community 39 - "bag_repository.dart"
Cohesion: 0.08
Nodes (24): _api, BagRepository, CardError, cardErrorText, delay, deleteCard, freshReceipts, friendBag (+16 more)

### Community 40 - "bag_sheet.dart"
Cohesion: 0.12
Nodes (16): BagItem, Slots, BagSheet, _BagSheetState, color, createState, _failed, initState (+8 more)

### Community 41 - "add_pin_sheet.dart"
Cohesion: 0.11
Nodes (18): AddPinSheet, _AddPinSheetState, build, createState, dispose, _err, _fix, initState (+10 more)

### Community 42 - "fix.dart"
Cohesion: 0.08
Nodes (20): acc, at, deviceIdForPlatform, fromJson, hashCode, lat, lon, operator (+12 more)

### Community 44 - "hachiware.dart"
Cohesion: 0.10
Nodes (19): a, b, build, createState, didChangeDependencies, dispose, f, Fade (+11 more)

### Community 45 - "replay_bar.dart"
Cohesion: 0.13
Nodes (13): build, createState, didChangeDependencies, dispose, initState, _prev, ReplayBar, _ReplayBarState (+5 more)

### Community 46 - "widget_updater.dart"
Cohesion: 0.07
Nodes (24): clear, _closed, _dirty, _draw, _drawing, _drawnAt, _generation, _log (+16 more)

### Community 47 - "tile_cache.dart"
Cohesion: 0.11
Nodes (15): client, _dir, _failedAt, _fetch, fetchOsmTile, _file, _freshFor, maxFiles (+7 more)

### Community 48 - "render.dart"
Cohesion: 0.13
Nodes (14): codec, data, decode, fromARGB, here, image, main, o (+6 more)

### Community 49 - "client_files.dart"
Cohesion: 0.08
Nodes (24): blur, ClientEncoder, ClientFiles, d, display, displayEdge, _displayMaxBytes, displaySize (+16 more)

### Community 50 - "auth_repository_test.dart"
Cohesion: 0.11
Nodes (17): _api, AuthRepository, cfg, _cid, confirmSignUp, _fromResult, getAccessToken, login (+9 more)

### Community 51 - "format.dart"
Cohesion: 0.12
Nodes (16): ago, d, dayMonth, dm, duration, h, hhmm, hhmmIso (+8 more)

### Community 52 - "debug_console.dart"
Cohesion: 0.10
Nodes (17): _at, _block, build, child, createState, _Env, _errorRow, _fixRow (+9 more)

### Community 53 - "welcome_screen.dart"
Cohesion: 0.11
Nodes (18): _busy, _code, createState, dispose, _email, _err, _go, _invite (+10 more)

### Community 54 - "point_queue.dart"
Cohesion: 0.12
Nodes (16): append, clear, commit, count, create, dir, _drop, _endsMidLine (+8 more)

### Community 55 - "BootReceiver.kt"
Cohesion: 0.27
Nodes (5): BootReceiver, The two Android pieces, Task 11: Android reboot restart, How it gets made, Where We're Going

### Community 56 - "SpikeEntry"
Cohesion: 0.11
Nodes (11): describe(), FindMeWidget, .body, grantedGroups(), SpikeEntry, SpikeProvider, SpikeView, .body (+3 more)

### Community 57 - "session_store.dart"
Cohesion: 0.12
Nodes (15): access, expiresAt, fromJson, _key, load, refresh, save, SecureSessionStore (+7 more)

### Community 58 - "package:mocktail/mocktail.dart"
Cohesion: 0.13
Nodes (8): app, main, eight, main, pump, main, read, s

### Community 59 - "friendsControllerProvider"
Cohesion: 0.21
Nodes (19): build, build, build, friendsControllerProvider, friendsOnMapProvider, build, friendPinsControllerProvider, pinsControllerProvider (+11 more)

### Community 60 - "trail_sheet.dart"
Cohesion: 0.11
Nodes (18): build, initialExtent, lead, _medals, muted, name, oneDay, onReplay (+10 more)

### Community 61 - "file_day_log.dart"
Cohesion: 0.10
Nodes (14): append, clear, _day, _dir, _last, _parse, read, _readLast (+6 more)

### Community 62 - "track_button.dart"
Cohesion: 0.11
Nodes (16): bad, _busy, _Chip, _clock, createState, dispose, initState, live (+8 more)

### Community 63 - "auth_repository_test.dart"
Cohesion: 0.12
Nodes (15): adapter, answer, api, cfg, fail, load, main, ok (+7 more)

### Community 64 - "pins_controller.dart"
Cohesion: 0.12
Nodes (15): ask, askPermission, currentFix, deadline, _files, image, _paused, permissionNow (+7 more)

### Community 65 - "colors.dart"
Cohesion: 0.15
Nodes (12): atan2, bearing, distanceM, dLat, dLon, dx, dy, friendColor (+4 more)

### Community 66 - "tile_cache_test.dart"
Cohesion: 0.13
Nodes (13): a, answer, b, c, cache, dir, fetch, fetches (+5 more)

### Community 67 - "bag_icons.dart"
Cohesion: 0.18
Nodes (8): ItemType, BagIcon, build, _icons, _ink, _s, size, type

### Community 68 - "app_errors.dart"
Cohesion: 0.11
Nodes (18): AppError, AuthError, body, code, detail, field, FriendError, NetworkError (+10 more)

### Community 69 - "Mock"
Cohesion: 0.15
Nodes (6): MockBag, MockAuth, MockPins, MockShares, MockTrack, MockIngest

### Community 70 - "static const"
Cohesion: 0.12
Nodes (14): _android, _ch, onCommand, sync, takePicker, TripChannel, _ch, _ios (+6 more)

### Community 71 - "trip.dart"
Cohesion: 0.14
Nodes (13): key, label, localEnd, m, null, presetOf, rest, s (+5 more)

### Community 72 - "authControllerProvider"
Cohesion: 0.05
Nodes (34): _beat, _beatEvery, _c, connect, disconnect, _dropped, _first, _gap (+26 more)

### Community 73 - "top_bar.dart"
Cohesion: 0.10
Nodes (23): initState, locationSourceProvider, _tap, trackerControllerProvider, build, _clock, createState, _disclosure (+15 more)

### Community 74 - "List"
Cohesion: 0.21
Nodes (11): build, signedInProvider, build, friendCountProvider, FriendPinsController, build, PinsController, build (+3 more)

### Community 75 - "home_widget_host.dart"
Cohesion: 0.11
Nodes (11): main, main, picture, clear, _lastFixKey, _png, _pngKey, _provider (+3 more)

### Community 76 - "live_trail_widget.dart"
Cohesion: 0.15
Nodes (8): asset, create, dir, hachiware, _iosSpike, liveTrailWidget, _load, root

### Community 77 - "package:findme/core/theme/palette.dart"
Cohesion: 0.18
Nodes (9): badge, build, label, onTap, Pill, PillStyle, selected, semanticLabel (+1 more)

### Community 78 - "prefs.dart"
Cohesion: 0.11
Nodes (17): clear, clearToday, _last, _p, Prefs, readToday, rememberStart, round4 (+9 more)

### Community 80 - "rules"
Cohesion: 0.18
Nodes (10): analyzer, exclude, include, linter, rules, avoid_catching_errors, cascade_invocations, lines_longer_than_80_chars (+2 more)

### Community 81 - "Find Me Flutter app built and pushed; local Android toolchain blocked (no admin, 8.8 GB free)"
Cohesion: 0.06
Nodes (31): CI failures (owner-pasted logs), Code Analysis, Commit log, Config / platform / CI, Dependencies (pubspec.yaml), Docs, Environment facts, Evidence & Data (+23 more)

### Community 82 - "geolocator_source_test.dart"
Cohesion: 0.14
Nodes (9): asked, checkPermission, FakeGeolocator, getPositionStream, granted, main, requestAnswers, requestPermission (+1 more)

### Community 83 - "trips_sheet.dart"
Cohesion: 0.07
Nodes (27): _act, build, _busy, createState, _delete, dispose, _end, _err (+19 more)

### Community 84 - "package:findme/features/trail/domain/colors.dart"
Cohesion: 0.29
Nodes (6): advance, _minMs, _msPerPrint, nextSpeed, replayMs, speeds

### Community 85 - "trips_sheet_test.dart"
Cohesion: 0.15
Nodes (12): done, friends, link, main, now, pump, range, running (+4 more)

### Community 86 - "package:flutter_riverpod/flutter_riverpod.dart"
Cohesion: 0.15
Nodes (5): createState, message, _navigator, showTiles, main

### Community 87 - "freezed"
Cohesion: 0.18
Nodes (13): FriendPatterns, PendingPatterns, RelationsPatterns, StopPatterns, Friend, Pending, Relations, _Friend (+5 more)

### Community 88 - "StatelessWidget"
Cohesion: 0.14
Nodes (13): ConfigErrorApp, _Centered, BagGrid, BagHead, Initial, Pocket, PocketGrid, _Row (+5 more)

### Community 89 - "friend_pins_controller.dart"
Cohesion: 0.20
Nodes (8): friendPinsRefresh, grantDue, _grantMarginS, _paused, resumed, _seq, _timer, visibleFriendPins

### Community 90 - "package:findme/features/auth/presentation/auth_controller.dart"
Cohesion: 0.08
Nodes (21): main, confirmWith, main, pump, repo, tracker, main, _scoped (+13 more)

### Community 91 - "ConsumerState"
Cohesion: 0.17
Nodes (13): _choose, _pickPicture, pinsRepositoryProvider, _pick, _load, build, build, initState (+5 more)

### Community 92 - "upload_policy.dart"
Cohesion: 0.15
Nodes (11): backoff, every, m, maxAccuracyM, maxBatch, minMoveM, movingEvery, shouldUpload (+3 more)

### Community 94 - "shares_sheet_test.dart"
Cohesion: 0.12
Nodes (9): main, of, clipboard, live, main, now, old, pump (+1 more)

### Community 95 - "Cheatsheet"
Cohesion: 0.11
Nodes (17): Bag and avatar (chapter 18), Cheatsheet, Config keys (`config/dev.json`, `config/prod.json`), Flavors, Git and CI, Home-screen widget (chapter 17), Live positions (chapter 20), Photo pins (chapter 16) (+9 more)

### Community 96 - "friends_repository.dart"
Cohesion: 0.08
Nodes (21): answer, _api, deleteMe, FriendsRepository, me, _one, relations, remove (+13 more)

### Community 97 - "trail_controller_test.dart"
Cohesion: 0.10
Nodes (16): c, ctl, main, own, s, main, asked, c (+8 more)

### Community 98 - "ConsumerState"
Cohesion: 0.21
Nodes (9): FindMeApp, _FindMeAppState, AccountSheet, _AccountSheetState, FriendsSheet, _FriendsSheetState, MapScreen, MapView (+1 more)

### Community 99 - "location_source.dart"
Cohesion: 0.22
Nodes (8): GeolocatorSource, access, fixes, LocationAccess, LocationSource, openSettings, request, FakeLocation

### Community 100 - "guide/README.md"
Cohesion: 0.18
Nodes (3): 07. Trail panel (day diary and top places), Find Me mobile: learning guide, Find Me (mobile)

### Community 101 - "Review Focus"
Cohesion: 0.20
Nodes (9): Global Constraints, Review Focus, Task 1: Trip domain + friend store cut, Task 2: API: sharing calls and ingest `trip: false`, Task 3: Tracker drives the trip, Task 4: Trip UI (tracker sheet, account sheet, app resume, picker), Task 5: Android: tile, widget button, alarm, headless entrypoint, Task 6: Docs (+1 more)

### Community 102 - "date_filter.dart"
Cohesion: 0.17
Nodes (9): DateRange, _active, build, createState, historyDays, _now, onChange, _pick (+1 more)

### Community 103 - "File Structure"
Cohesion: 0.10
Nodes (20): Calls made in this plan (not in the spec), File Structure, Find Me Flutter App Implementation Plan, Global Constraints, Review Focus, Task 0: Toolchain and empty project that runs, Task 10: Top bar, date filter, trail sheet, Task 11: Replay (alone and together) (+12 more)

### Community 104 - "Find Me tracker on real devices: review fixes, token API wiring, emulator/iPhone bugs, map polish"
Cohesion: 0.12
Nodes (16): Code Analysis, Find Me tracker on real devices: review fixes, token API wiring, emulator/iPhone bugs, map polish, Gotchas & Discoveries, Key Decisions, Open Questions, Owner Q&A given this session (so the next session doesn't repeat or contradict), Quick Start for Next Session, Reference Documents (+8 more)

### Community 105 - "Find Me mobile app (Flutter): design"
Cohesion: 0.13
Nodes (14): 1. Intent and why, 2. Goals, 3. Non-goals, 4. Anti-goals (would be a failure even if it runs), 5. Constraints and decided how, 6. Docs (deliverable), 7. Left to the builder, Architecture (+6 more)

### Community 106 - "AppDelegate.swift"
Cohesion: 0.20
Nodes (6): CoreLocation, Flutter, SceneDelegate, RunnerTests, UIKit, XCTest

### Community 108 - "Review Focus"
Cohesion: 0.14
Nodes (13): Find Me Tracker Implementation Plan, Global Constraints, Review Focus, Task 12: Guide chapter 15, Play Store prep, handoff, Task 1: Fix model, Overland encoding, console masking, Task 2: Crash-safe file queue, Task 3: Ingest client, Task 4: Upload policy (pure) (+5 more)

### Community 109 - "Find Me tracker (replaces Overland): design"
Cohesion: 0.14
Nodes (13): 1. Intent and why, 2. Goals, 3. Non-goals, 4. Anti-goals (a failure even if it runs), 5. Constraints and decided how, 6. What the user sees, 7. Testing, 8. Left to the builder (+5 more)

### Community 110 - "Review Focus"
Cohesion: 0.15
Nodes (12): Global Constraints, Home-Screen Widget Implementation Plan, Review Focus, Task 1: Draft the guide chapter, Task 2: Throwaway test of background drawing (gate), Task 3: Tile maths and the day log, Task 4: Tile cache, Task 5: Draw the picture (+4 more)

### Community 111 - "Home-screen widget: where I am now"
Cohesion: 0.15
Nodes (12): Anti-goals, Biggest unknown: test this first, Goals, Guide chapter (for learning), Home-screen widget: where I am now, How it behaves, Left to the builder, Non-goals (+4 more)

### Community 118 - "Find Me tracker (replaces Overland): built, final-review fixes half done"
Cohesion: 0.15
Nodes (12): Code map, Final review findings (fresh Opus reviewer). The fix pass is IN PROGRESS, Find Me tracker (replaces Overland): built, final-review fixes half done, Gotchas, Key Decisions (owner), Key Rulings (executor; full list in the ledger), Quick Start, Reference Documents (+4 more)

### Community 119 - "04. Sign-in (Cognito) and secure storage"
Cohesion: 0.25
Nodes (8): 04. Sign-in (Cognito) and secure storage, Account sheet and deleting your account, Error messages, How it works, Password managers, Sign-up, Tests, The four screens before the map

### Community 120 - "MainActivity.kt"
Cohesion: 0.18
Nodes (5): MainActivity, Handoff: Find Me mobile (Flutter), Known gaps / decisions left open, Next steps, Where things stand

### Community 121 - "01. Install the tools on Windows"
Cohesion: 0.17
Nodes (12): 01. Install the tools on Windows, Done? Tell Claude, Fixing common doctor errors, Step 1. Turn on Developer Mode and virtualization, Step 2. Install the Flutter SDK, Step 3. Install Android Studio, Step 3b. No Android Studio: SDK and emulator from zip files, Step 4. Accept the Android licences (+4 more)

### Community 122 - "hachiware_test.dart"
Cohesion: 0.29
Nodes (3): hopY, host, main

### Community 123 - "Review Focus"
Cohesion: 0.20
Nodes (9): Global Constraints, Pins taken where you are, shared per picture (mobile port) Implementation Plan, Review Focus, Task 1: Repository and model, Task 2: Taking a pin where you are, Task 3: The pin sheet — "Chia sẻ" switch, read-only for friends, Task 4: Friends' shared pins on the map, Task 5: Share links get "Ảnh" (+1 more)

### Community 124 - "fake_adapter.dart"
Cohesion: 0.18
Nodes (10): calls, close, contentType, fakeDio, fetch, offline, Reply, requests (+2 more)

### Community 125 - "02. Running the app"
Cohesion: 0.20
Nodes (10): 02. Running the app, Building an APK to install on a phone, Running from VS Code, Seeing logs, Step 1. Get the packages, Step 2. Create your config file, Step 3. Start the emulator, Step 4. Run (+2 more)

### Community 126 - "1. What and why"
Cohesion: 0.29
Nodes (7): 1. What and why, Batteries and accuracy, How a phone records you while the app is closed, The blue indicator (iPhone), The queue: why "delete only after ok", The token, Why the OS kills apps, and how Find Me comes back

### Community 127 - "Chapter 16: Photo pins"
Cohesion: 0.18
Nodes (10): Chapter 16: Photo pins, Code, How the login works, Packages, Photos made ready on the phone, Pictures and videos through the image host, Shared photos, Test on a phone (+2 more)

### Community 128 - "live_sender_test.dart"
Cohesion: 0.14
Nodes (12): LiveSender, IngestToken, asked, lats, link, live, main, make (+4 more)

### Community 129 - "account_sheet_test.dart"
Cohesion: 0.10
Nodes (14): main, bob, c, main, prefs, rel, repo, s (+6 more)

### Community 130 - "14. Store accounts and app IDs (Apple and Google)"
Cohesion: 0.20
Nodes (10): 14. Store accounts and app IDs (Apple and Google), A2. Free, without a Mac: Sideloadly on Windows (third-party), A. Free: install on your own iPhone for 7 days, A. Free: install the APK directly, Android, B. Paid: Apple Developer Program (TestFlight and App Store), B. Paid: Google Play, iPhone (+2 more)

### Community 131 - "package:flutter_test/flutter_test.dart"
Cohesion: 0.12
Nodes (10): friends, jwt, main, mine, main, main, host, main (+2 more)

### Community 132 - "15. Background tracking (Find Me replaces Overland)"
Cohesion: 0.22
Nodes (9): 15. Background tracking (Find Me replaces Overland), 3. Run, 4. Look, 5. Test, 6. Moving an account from Overland to Find Me, 7. Google Play, 8. Troubleshooting, Fake a walk on the emulator (+1 more)

### Community 133 - "return"
Cohesion: 0.33
Nodes (3): c, read, startTrackerHeadless

### Community 134 - "day_log.dart"
Cohesion: 0.10
Nodes (18): FileDayLog, append, clear, DayLog, last, read, sameLocalDay, today (+10 more)

### Community 135 - "Google Play: background location (drafts)"
Cohesion: 0.25
Nodes (7): 1. In-app prominent disclosure (done in the app), 2. Background location declaration (Play Console → App content → Sensitive permissions), 3. Demo video (≤ 30 s, unlisted YouTube link), 4. Foreground service type (Play Console → App content → Foreground service permissions), 5. Privacy policy (done), 6. Data safety form (answers), Google Play: background location (drafts)

### Community 136 - "Evidence & Data"
Cohesion: 0.29
Nodes (7): Build timings, Commits this session (all on main, pushed), Emulator permission evidence (before fix), Evidence & Data, Other log evidence, Test counts over the session, Web Hachiware spec (source of the port)

### Community 137 - "05. The map and paw prints"
Cohesion: 0.29
Nodes (7): 05. The map and paw prints, flutter_map in one picture, Flying, Paw prints: one painter, thousands of prints, Tapping things, Tests, Where the map opens

### Community 138 - "10. Testing"
Cohesion: 0.29
Nodes (7): 10. Testing, Rule: tests never touch the network, Running, Testing timers, When a test fails, Writing a unit test, Writing a widget test

### Community 139 - "13. Later: iOS without a Mac, signing, App Store and Play Store"
Cohesion: 0.22
Nodes (9): 13. Later: iOS without a Mac, signing, App Store and Play Store, App icon and name, Crash reporting, dev/prod on iOS, Google Play, iPhone without a Mac, Privacy manifest, Privacy policy page (+1 more)

### Community 140 - "DebugEntry"
Cohesion: 0.40
Nodes (5): DebugEntry, ErrorEntry, FixEntry, HttpEntry, MqttEntry

### Community 141 - "1. What and why"
Cohesion: 0.29
Nodes (7): 1. What and why, Being polite to the map server, How a picture gets from Dart to the home screen, iPhone spike: does it work with a free Apple ID? (branch `spike/ios-widget`), What a home-screen widget really is, What iPhone would need, Why widgets refresh so rarely, and how Find Me gets around it

### Community 142 - "17. Home-screen widget (where am I now)"
Cohesion: 0.33
Nodes (5): 17. Home-screen widget (where am I now), 2. The real files, 3. What the emulator taught us, 4. Run and test, Troubleshooting

### Community 143 - "03. Project structure"
Cohesion: 0.33
Nodes (6): 03. Project structure, Folders, How state works: Riverpod in two minutes, Inside a feature: three layers, One request, end to end, Where errors are turned into words

### Community 144 - "package:findme/features/pins/domain/pin.dart"
Cohesion: 0.29
Nodes (5): a, b, item, main, pin

### Community 145 - "Chapter 18: The bag and your avatar"
Cohesion: 0.33
Nodes (5): Chapter 18: The bag and your avatar, Code, How it works, Try it, Where to find it

### Community 146 - "CLAUDE.md"
Cohesion: 0.40
Nodes (3): Architecture, Commands (PowerShell), Conventions

### Community 147 - "00. Flutter for web developers"
Cohesion: 0.40
Nodes (5): 00. Flutter for web developers, Concept map: React → Flutter, How a mobile app differs from the PWA, What Flutter is, Words you will meet

### Community 148 - "11. Code generation, lints, formatting"
Cohesion: 0.40
Nodes (5): 11. Code generation, lints, formatting, Before every commit, Code generation (freezed + json_serializable), Formatting (`dart format`), Lints (`flutter analyze`)

### Community 149 - "12. CI with GitHub Actions"
Cohesion: 0.40
Nodes (5): 12. CI with GitHub Actions, Reading a failed run, Step 1. Put the project on GitHub, Step 2. Watch it run, Why iOS runs less often

### Community 151 - "06. Date filter and live refresh"
Cohesion: 0.50
Nodes (4): 06. Date filter and live refresh, Live refresh, exactly like the web, Testing time without waiting, The date filter

### Community 153 - "08. Replay"
Cohesion: 0.67
Nodes (3): 08. Replay, The clock, Two modes

### Community 154 - "09. Share links and friends"
Cohesion: 0.50
Nodes (4): 09. Share links and friends, 👥 Friends, Limits (2026-11-30), 🔗 Share links

### Community 155 - "account_sheet.dart"
Cohesion: 0.09
Nodes (14): base, buildTheme, copyWith, _askName, _busy, createState, _err, open (+6 more)

### Community 157 - "trips_repository.dart"
Cohesion: 0.11
Nodes (15): _api, delete, end, fromHistory, list, rename, _send, start (+7 more)

### Community 158 - "package:findme/core/config/app_config.dart"
Cohesion: 0.07
Nodes (26): AccountMissing, ApiStatus, AuthExpired, HttpError, apiClientProvider, auth, adapter, cfg (+18 more)

### Community 159 - "Chapter 20: Live positions over MQTT"
Cohesion: 0.18
Nodes (10): 1. What MQTT is, in one minute, 2. Turning it on, 3. How the phone connects, 4. What gets published, 5. Stopping, 6. `/ingest` now waits longer, 7. In the background, 8. Check it (+2 more)

### Community 160 - "LastPoint"
Cohesion: 0.67
Nodes (3): LastPointPatterns, LastPoint, _LastPoint

### Community 161 - "Live positions over MQTT, phone side: design"
Cohesion: 0.18
Nodes (10): Answered by the owner (2026-11-24), Background, Connection, Files, `/ingest` batching, Live positions over MQTT, phone side: design, Privacy, Stopping (+2 more)

### Community 162 - "package:findme/core/theme/palette.dart"
Cohesion: 0.29
Nodes (3): _bubble, pins, _Waiting

### Community 164 - "upload_policy_test.dart"
Cohesion: 0.40
Nodes (3): go, main, now

### Community 165 - "Files Changed"
Cohesion: 0.40
Nodes (5): Docs, Files Changed, Scratch (not in repo), Source code, Tests

### Community 166 - "MemoryTrackerStore"
Cohesion: 0.67
Nodes (3): SecureTrackerStore, TrackerStore, MemoryTrackerStore

### Community 167 - "dart:math"
Cohesion: 0.17
Nodes (7): livePayload, liveTopic, m, _round, worthPublishing, main, main

### Community 168 - "TrackerController"
Cohesion: 0.16
Nodes (14): chargingProvider, ingestClientProvider, liveSenderProvider, pointQueueProvider, wakeChannelProvider, _apply, build, forget (+6 more)

### Community 174 - "trail_painting.dart"
Cohesion: 0.25
Nodes (7): glow, paint, paintPaws, pastelMatrix, path, paw, _pawPath

### Community 175 - "Chapter 19: Trips"
Cohesion: 0.50
Nodes (3): Chapter 19: Trips, How it works, What it is

### Community 177 - "Fix"
Cohesion: 0.50
Nodes (3): FixDenied, FixFailed, FixOk

### Community 178 - "app_config.dart"
Cohesion: 0.17
Nodes (11): api, apiUrl, authority, bad, clientId, cognitoHost, fromEnvironment, fromMap (+3 more)

### Community 180 - "_SharesSheetState"
Cohesion: 0.20
Nodes (12): _delete, friendsRepositoryProvider, _openSetup, sharesRepositoryProvider, _refresh, shareLauncherProvider, SharesSheet, _SharesSheetState (+4 more)

### Community 181 - "main.dart"
Cohesion: 0.20
Nodes (6): c, _headless, main, startTrackerHeadless, trackerBoot, tripCommand

### Community 182 - "palette.dart"
Cohesion: 0.18
Nodes (10): card, error, ink, lavender, muted, page, Palette, pink (+2 more)

### Community 184 - "authControllerProvider"
Cohesion: 0.24
Nodes (10): authControllerProvider, bagRepositoryProvider, AvatarCrop, _AvatarCropState, _run, BagEditor, _BagEditorState, _signedOut (+2 more)

### Community 186 - "_HachiwareState"
Cohesion: 0.28
Nodes (6): DebugOverlay, _DebugOverlayState, DateFilter, _DateFilterState, Hachiware, _HachiwareState

### Community 187 - "geolocator_source.dart"
Cohesion: 0.22
Nodes (6): access, fixes, _map, openSettings, request, _settings

### Community 188 - "LiveLink"
Cohesion: 0.67
Nodes (3): LiveLink, MqttLiveLink, FakeLink

## Knowledge Gaps
- **1752 isolated node(s):** `_mono`, `navigator`, `child`, `_at`, `_shown` (+1747 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 2259 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **24 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `FindMeWidget` connect `SpikeEntry` to `MainActivity.kt`?**
  _High betweenness centrality (0.229) - this node is a cross-community bridge._
- **What connects `_mono`, `navigator`, `child` to the rest of the system?**
  _1752 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `models.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.06376811594202898 - nodes in this community are weakly interconnected._
- **Why does `Where things stand` connect `MainActivity.kt` to `SpikeEntry`, `AppDelegate`?**
  _High betweenness centrality (0.215) - this node is a cross-community bridge._
- **Should `friend_models.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.08502024291497975 - nodes in this community are weakly interconnected._
- **Why does `MainActivity` connect `MainActivity.kt` to `AppDelegate`?**
  _High betweenness centrality (0.145) - this node is a cross-community bridge._
- **Should `debug_log.dart` be split into smaller, more focused modules?**
  _Cohesion score 0.04081632653061224 - nodes in this community are weakly interconnected._