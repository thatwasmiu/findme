# Cheatsheet

All commands run in PowerShell in the project folder. Flutter lives in `C:\src\flutter\bin` (add it to PATH, chapter 01).

## Setup

| Command | Does |
|---|---|
| `flutter doctor -v` | Checks the tools (chapter 01) |
| `flutter doctor --android-licenses` | Accepts Android licences |
| `flutter emulators` / `flutter emulators --launch Pixel_7_API_35` | Lists / starts emulators |
| `flutter devices` | Lists connected phones and emulators |
| `flutter pub get` | Downloads packages (like `npm install`) |
| `Copy-Item config\example.json config\dev.json` | Creates your config (then fill it in) |

## Run and build

| Command | Does |
|---|---|
| `flutter run --flavor dev --dart-define-from-file=config/dev.json` | Runs the dev app; `r` hot reload, `R` restart, `q` quit |
| `flutter run --flavor prod --dart-define-from-file=config/prod.json` | Runs the prod app |
| `flutter logs` | Device log |
| `flutter build apk --flavor dev --debug --dart-define-from-file=config/dev.json` | APK in `build\app\outputs\flutter-apk\` |
| `flutter build appbundle --flavor prod --dart-define-from-file=config/prod.json` | Play Store bundle (chapter 13) |
| `flutter clean` | Deletes build output (when a build is stuck) |
| `… --dart-define="APP_VERSION=$(git rev-parse --short HEAD) $((Get-Date).ToUniversalTime().ToString('yyyy-MM-dd HH:mm'))"` | Add to any build: commit + time shown as "Phiên bản …" in the 👥 sheet (else "dev") |

Dev builds: the 🐞 button opens the debug console (HTTP calls with status and error code, errors, MQTT events, GPS fixes as `acc 12 m  +10 s  14 m  late 1 s`, environment).

## Quality

| Command | Does |
|---|---|
| `flutter test` | All unit + widget tests |
| `flutter test test/features/trail` | One folder |
| `flutter test test/features/auth` | Sign-in and sign-up (Đăng ký → mã 6 số qua `/signup` → vào luôn) |
| `flutter test --name "stale load"` | Tests whose name matches |
| `flutter test --coverage` | Coverage in `coverage\lcov.info` |
| `flutter test integration_test --flavor dev --dart-define-from-file=config/example.json` | Full app on the emulator |
| `flutter analyze` | Lints (must be "No issues found!") |
| `dart fix --apply` | Auto-fixes lint issues |
| `dart format .` | Formats all code |
| `dart run build_runner build -d` | Regenerates `*.g.dart` / `*.freezed.dart` |

## Config keys (`config/dev.json`, `config/prod.json`)

| Key | Value | Web equivalent |
|---|---|---|
| `API_URL` | Find Me HTTP API URL | `WEB_ORIGIN` + `/api` (full address, not the web's bare `/api`) |
| `AUTHORITY` | `https://cognito-idp.<region>.amazonaws.com/<pool id>` | `authority` |
| `CLIENT_ID` | Cognito app client id | `clientId` |
| `WEB_ORIGIN` | Web app address; share links are `WEB_ORIGIN/s/<id>` | the site you open |
| `MQTT_URL` | optional live broker, `wss://mqtt.daste.io.vn`; empty = no live channel | `mqttUrl` |
| `FIREBASE_AUTH_KEY` | optional: Firebase signs people in instead of Cognito (guide 04); must match the server's `auth` | `firebase.apiKey` |
| `GOOGLE_CLIENT_ID` | optional: the Google button on Android, only with the key above | `firebase.googleClientId` |
| `GOOGLE_IOS_CLIENT_ID` | optional: the Google button on the iPhone (the iOS client id of the same Google project) | none |
| `SOCIAL_LOGINS` | optional: `github,facebook,discord`, the ones the server has (`firebaseAuth.social`) | `firebase.social` |
| `SENTRY_DSN` | optional Sentry project key (chapter 21 §12, §13); empty = no crash reports, no timings | none |

## Flavors

| Flavor | App name | Android id |
|---|---|---|
| `dev` | Find Me Dev | `app.findme.mobile.dev` |
| `prod` | Find Me | `app.findme.mobile` |

iOS bundle id: `app.findme.mobile` (no flavors yet, chapter 13).
Privacy manifest: `ios/Runner/PrivacyInfo.xcprivacy`; new data sent to the API = new entry there + App Privacy in App Store Connect + `travel-heatmap/web/public/privacy.html`.
Privacy policy URL: `<WEB_ORIGIN>/privacy.html` (welcome card link).

## Stored on the phone

| Key | Where | What |
|---|---|---|
| `findme.session` | secure storage (Keystore / Keychain) | access + refresh token |
| `findme:start` | shared_preferences | last point shown `[lon, lat]`, 4 decimals |
| `findme.shownFriends` | shared_preferences | ids of friends shown on the map |
| `findme.today` | shared_preferences | today's trail (yours + shown friends'), for one account (`sub`) and one day |
| `findme.stores` | shared_preferences | the last list of stores on the map; cleared at sign-out |
| `findme.ingest` | secure storage | the ingest token from `POST /me/ingest-token` + the account (`sub`) it belongs to (chapter 15) |
| `findme.tracking` | shared_preferences | tracking on/off (Android's boot receiver reads it as `flutter.findme.tracking`) |
| `findme.trackerDisclosure` | shared_preferences | the location explanation was accepted once |
| `findme.trackerOwner` | shared_preferences | the account (`sub`) that switched tracking on, before any token was fetched |
| `findme.trackerIndicator` | shared_preferences | iPhone: show the blue location indicator while tracking (a phone setting, kept on sign-out) |
| `findme.sharing` | shared_preferences | trip mode: `always` / `trip` as `GET /me` last said; the tile and widget read it natively (chapter 19) |
| `findme.tripUntil` | shared_preferences | trip mode: when the running trip ends, epoch ms (absent = no end) |
| `findme.tripPreset` | shared_preferences | trip mode: the last preset, used by the tile and widget (`1h` the first time; kept on sign-out) |
| `findme.tripMeter` | shared_preferences | the running trip's distance, time on the move, top speed and last spot, JSON (chapter 19); gone at its end and on sign-out |
| `findme.tripPending` | shared_preferences | trips: starts and ends the server has not answered yet, in order, JSON list (chapter 19) |
| `findme.leaving` | shared_preferences | a sign-out that has not finished; the next start finishes it (chapter 04) |
| `tracker/queue.jsonl`, `tracker/rejected.jsonl` | app documents folder | fixes waiting for `/ingest`; batches the server refused |
| `lang` | shared_preferences | the language picked in 👤 Tài khoản: `vi` / `en`; absent = follow the phone (chapter 23; kept on sign-out) |

All three are cleared when you sign out or the session expires (the next login may be someone else); `findme.today`
also on a login without a map. The tracker's keys and files are cleared only by a deliberate sign-out (👤 → 👋) or account delete or when
another account signs in, never by an expired session.

## Timings

| What | Value |
|---|---|
| Trail + shown friends (one `/track`) | 60 s, and at once when a friend is switched on |
| Friends list | 60 s |
| Access token renewal | when < 60 s left |
| Any request (`appDio`) | gives up after 15 s without a connection, 60 s without an answer |
| Sign-out behind the form | the last upload ≤ 10 s, every other call ≤ 5 s |
| Replay alone / together | 120 ms per print (min 10 s) / 60 s |
| Tracker upload | at 50 waiting fixes, or 1 min (moving) / 5 min (still) after the last ok, or Gửi ngay; at once on background, stop, plug-in; ≤ 500 per request |
| Live publish (MQTT) | each fix ≥ max(5 m, acc/2) from the last sent, ≤ 1/s, acc ≤ 100 m; last one again every 5 min still (ts = now); reconnect 2 s doubling to 60 s |
| Tracker backoff after a failure | 1, 2, 4, 8, 16, 30 min |
| GPS | Android: every 5 s if moved 10 m; iPhone: ~100 m accuracy, pauses when still unless live is on (switching live restarts GPS) |
| Drift (`DriftGuard`) | a step is held at the last spot when the GPS measures < 0.3 m/s at both ends, or the step is faster than 1.5 x the speed + 1 m/s; 🐞 GPS shows `held, 85 m off` |
| Jump (`DriftGuard`) | over 70 m/s, or over 300 m and faster than the measured speed allows: held until 3 GPS steps out there agree with the speed, or 3 more fixes over a minute; none after 10 min without a fix |
| More accurate (`MotionSense`, Android, 📍 sheet, off at first) | no step for 20 s, Android's "still", a lift or stairs: the spot stays; 6 m up: stays within 200 m; not on a ride (4 m/s); 🐞 GPS shows `standing, up 33 m` |
| GPS stopped | the status says why: no "Always", the phone's location is off, or neither; starts again when the app is in front and every minute; 🐞 GPS shows `GPS stopped: …` in red |
| Power saving (Android) | GPS chip off with the screen off → tower fixes or none. The tracker warns "Tiết kiệm pin: vị trí sẽ lệch"; only fix is turning it off |

## Tracker (chapter 15)

| Command | Does |
|---|---|
| `flutter test test/features/tracker` | Tracker unit + widget tests |
| `D:\Android\Sdk\platform-tools\adb.exe reboot` | Reboots the emulator or phone (tracking should come back on its own) |
| Emulator ⋯ → Location → Routes → Play route | Fakes a walk |

## Live positions (chapter 20)

| Command | Does |
|---|---|
| `flutter test test/features/tracker/data/live_sender_test.dart` | connect, publish, throttle, reconnect, clear (fake broker) |
| `npx mqtt sub -h mqtt.daste.io.vn -p 443 -l wss -i "<id>/cli" -u findme -P "<ticket>" -t "live/<id>" -v` | watch your own live messages (ticket: travel-heatmap ch. 23 §6) |

## Trip mode (chapter 19)

| Command / body | Does |
|---|---|
| `PUT /me/sharing {"start": "15m"\|"1h"\|"tonight"\|"open"}` | starts a trip (the app does this, then turns GPS on) |
| `PUT /me/sharing {"end": true}` / `{"mode": "always"\|"trip"}` | ends it / switches the mode |
| `adb shell cmd statusbar click-tile app.findme.mobile.dev/app.findme.findme.TripTileService` | taps the "Chuyến đi" tile |
| `adb shell cmd statusbar add-tile app.findme.mobile.dev/app.findme.findme.TripTileService` | adds the tile to Quick Settings |

## Photo pins (chapter 16)

- Look Back: `<WEB_ORIGIN>/lb/api/findme/…`, media `<WEB_ORIGIN>/lb/media/<key>`.
- Media may answer 302 to `https://<image host>/s/<place>/<exp>/<sig>/<key>` (24–48 h); Dart and ExoPlayer follow it, no code.
- Login: `POST /media-ticket` → `POST /lb/api/findme/session` → cookie `fm_user`, memory only, renewed after 6 h.
- New pin: fresh fix (15 s, given up at 20 s) or no pin; name from a stop ≤ 100 m, else `GET /place-name?lat&lon`
  (`{name, pending}`, 4 tries 3 s apart). Camera photos only.
- Switch: `PUT /lb/api/findme/media/<id>/shared {"shared": true|false}` (images only).
- Friends: `POST /pin-grant` → `{grant, exp}` (null with no friends) → `POST /lb/api/findme/shared/session {grant}` →
  pins with `sub` + cookie `fm_shared_friends`. Every 5 min, new pass under 60 s left.
- Links: `pics: true` on `POST /shares` / `PATCH /shares/<id>` ("Ảnh", 🖼️).
- Uploads: tus 1.0.0, 1 MiB chunks. Limits on Look Back: 500 MiB a file, 5 GiB an account.
- Pin photos wait in `<app files>/uploads/` (`queue.json` + the files) until the pins list shows them. Retries 15 s … 5 min
  while the app runs; Android's `UploadWorker` when it does not (`adb shell dumpsys jobscheduler | grep findme`). Half an
  upload lives 24 h on Look Back.
- Polling: every 5 s only while a file is `processing`.
- App icon: `assets/images/logo.png` and the launcher files all come from the web's `web/public/icon-512.png`.

### Photos go as they are

| Command / item | Does |
|---|---|
| tus metadata `pinId`, `filename`, `filetype` | The original file, nothing else; Look Back's worker makes thumb (400), display (2048), AVIF and blur |
| `.heic` / `.heif` → `image/heic` / `image/heif` | Gallery HEIC goes as it is; Look Back converts it |
| Media `processing` → `ready` | The picture appears a few seconds after the upload ends (pins poll every 5 s meanwhile) |

## Home-screen widget (chapter 17)

| Command / item | Does |
|---|---|
| `adb emu geo fix <lon> <lat>` | One fake position on the emulator (lon first; move 10 m or more each time) |
| `adb shell run-as app.findme.mobile.dev ls -l files/widget` | The widget's files: `widget.png`, `day.jsonl`, `last.json`, `tiles/` (OSM) or `map_tiles/` (`MAP_URL` set) |
| `adb shell run-as app.findme.mobile.dev ls -l files/maps` | The offline Vietnam map (👤 Bản đồ ngoại tuyến), read by the map, album pictures and widget |
| `adb shell run-as app.findme.mobile.dev ls -l files/map-sprite` | The map's badges, name box and patterns, copied out of the app at start |
| `python3 tool/furr/characters.py` | Redraw the other characters, `assets/images/characters/*.webp` (needs `pip install cairosvg Pillow`; add a name for just one) |
| `python3 tool/furr/outfits.py` | Redraw Ferr's outfits, `assets/images/furr/*.webp` (needs `pip install cairosvg Pillow`; add a name for just one) |
| `python3 tool/map/game_sprite.py assets/map/sprite` | Redraw the map's sprite (needs Pillow) |
| `python3 tool/map/picture_sets.py assets/map/sprite` | Redraw the sets of map pictures and their previews (needs `pip install cairosvg Pillow`; add a name for just one) |
| `python3 tool/map/picture_sets.py --png my-set old` | A set's pictures as PNGs, to start your own from |
| `python3 tool/map/make_picture_pack.py --name "Kẹo ngọt" --pictures my-set --out keo-ngot.json` | Pack a folder of PNGs for 👤 Hình trên bản đồ → Nhập từ tệp (needs Pillow; the names are in the script) |
| `python3 tool/map/game_style.py assets/map/style.json` | Re-apply the game look to the style (safe to run again) |
| `python3 tool/map/make_style_pack.py --name "Đêm" --style assets/map/style.json --out night.json` | Pack a style for 👤 Kiểu bản đồ (`--sprite`, `--widget`, `--recolour`) |
| `"STYLES_URL": "https://find-me-styles.vercel.app"` in `config/dev.json` | Shows Kho kiểu on top of the looks in 👤: the templates page in the app, Download installs the style (empty = hidden) |
| `adb shell run-as app.findme.mobile.dev ls -l files/map-styles` | Imported map styles (`packs/<id>/`) and the widget's colours |
| `flutter test test/features/widget` | Widget unit tests |

- Redraw at most once a minute while the tracker runs; label alone about every 30 min when it doesn't.
- Zoom 16, picture 400x400 px, tiles kept 7 days, failed tile retried after 5 min.

## Bag and avatar (chapter 18)

- 👤 → Mật khẩu: set a first password (Google accounts) or change it; no server call, straight to Firebase or Cognito (chapter 04).
- 👤 → 🗑️ Xoá tài khoản: type your name → `DELETE /me` → signed out (owner account: no button). Server side: `travel-heatmap` f17b5ea.
- 👤 → "🎒 Túi của tôi & ảnh đại diện": edit your bag; the round picture on top changes your avatar.
- A friend's bag: tap their marker, or "🎒 Túi" in 👥. A share link opens it only with 🎒 on.
- 8 pockets; phone, Zalo, email, YouTube, Spotify, TikTok, Instagram once each; links, QR, photos, notes repeat.
- Pictures: Look Back upload → receipt (10 min) → `PUT /me/bag`; old pictures deleted only after a save.
- `flutter test test/features/bag` runs its tests.

## Debugging a real phone (chapter 21)

`adb` = `D:\Android\Sdk\platform-tools\adb.exe`; package `app.findme.mobile.dev` (dev) or `app.findme.mobile` (prod).

| Command | Does |
|---|---|
| `adb pair <ip>:<pairing port> <code>` then `adb connect <ip>:<port>` | Wireless debugging (Developer options → Wireless debugging; two different ports) |
| `adb shell "ps -A -o PID,STIME,TIME,S,NAME \| grep -i findme"` | Running? `TIME` climbing + `R` = frozen loop; new `STIME` = restarted |
| `adb logcat -d -b crash` | Crashes since the phone started |
| `adb logcat -d -b main,system \| Select-String 'ANR in'` | Freezes ("isn't responding") |
| `adb shell dumpsys meminfo <package>` | Memory; TOTAL PSS climbing = leak or loop |
| `flutter attach -d <serial> --app-id <package> --machine` | VM service of a running debug app (`wsUri`); waits forever if the app started long ago |
| `dart tool/vm_stack.dart <wsUri> [errors]` | Dart stack of the main isolate, or the 🐞 Errors list, even when the screen is frozen |
| `adb shell dumpsys package <package> \| Select-String LOCATION` | Location permissions (FINE = precise, BACKGROUND = all the time) |
| `adb shell settings get global low_power` | 1 = Power saving on (GPS off with the screen off) |
| `adb shell am force-stop <package>` | Stops app, tracker and GPS (comes back when opened) |
| `adb exec-out screencap -p > shot.png` | Screenshot to the PC |

## Git and CI

| Command | Does |
|---|---|
| `git remote add origin https://github.com/YOUR-USER/findme.git` | Connects to GitHub (chapter 12) |
| `git push -u origin main` | First push; CI starts |
| GitHub → Actions → CI → Run workflow | Starts CI by hand, iOS build included |
| GitHub → Actions → Play release → Run workflow | Signed `.aab` of Find Me Dev to Play internal testing (chapter 26) |
| `git tag v1.2.0` then `git push origin v1.2.0` | Same, with version name 1.2.0 |

## Store release (chapter 14)

| Command / item | Does |
|---|---|
| `keytool -genkey -v -keystore $env:USERPROFILE\findme-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload` | Creates the Android upload key (once; back it up) |
| `flutter build apk --flavor prod --release --dart-define-from-file=config/prod.json` | APK to install directly |
| `flutter build appbundle --flavor prod --release --dart-define-from-file=config/prod.json` | `.aab` for Google Play |
| `flutter build ipa --release --dart-define-from-file=config/prod.json` | iOS archive (Mac only) |
| `version: 1.0.0+N` in `pubspec.yaml` | Raise `N` before every store upload |
| Apple Developer Program | 99 USD/year; free Apple ID = own iPhone only, 7-day installs |
| Apple ID | free at account.apple.com: email + phone for SMS, no Apple device needed |
| iPhone without a Mac | Sideloadly (Windows, free, third-party) + `findme-unsigned-ipa` from CI, second Apple ID; chapter 14 A2 |
| `FINDME_DEV_CONFIG` | GitHub Actions secret = content of `config/dev.json`; CI's APK / `.ipa` use it (else placeholders) |
| `android/key.properties` | Local upload key: `storeFile`, `storePassword`, `keyAlias` (never commit; chapter 26) |
| `ANDROID_UPLOAD_KEYSTORE_BASE64`, `ANDROID_UPLOAD_KEYSTORE_PASSWORD` | GitHub secrets: the upload key for CI's signed `.aab` (optional `ANDROID_UPLOAD_KEY_ALIAS`, `ANDROID_UPLOAD_KEY_PASSWORD`) |
| `PLAY_SERVICE_ACCOUNT_JSON` | GitHub secret: Google Cloud service account key; Play release then uploads the `.aab` to internal testing |
| Actions → **Play signing key** | adds the key Play signs with to Firebase, for the Google button (chapter 26, step 6); needs the GitHub variable `FIREBASE_PROJECT_ID` |
| `PLAY_VERSION_CODE_OFFSET`, `PLAY_RELEASE_STATUS` | GitHub variables: replace the 10000 version code base; force `draft` uploads (optional, Play release falls back to draft by itself) |
| Google Play Console | 25 USD once; new personal accounts: 12 testers × 14 days before production |
| Plan limits | links ≤ 24 h, 3 live links, 10 friends incl. pending (server 409 `limit`); see travel-heatmap guide ch. 25 §8 |
| Plans | ⚑ on the map adds a stop; 🗂️ → Plans → a plan → **See all stops on the map** fits every stop in view (`fitToProvider`) |
| Map location controls | 📍 (share-location pin) live on/off; red ⏺ / ■ recording on/off, live or not; 🧳 with its name beside it starts or ends a trip; chip or long press opens the 📍 sheet (`track_button.dart`) |
| Trip numbers | while a trip runs, a line under the top bar: speed now and distance; tap it for time, average and top (`trip_status.dart`, counted in `trip_meter.dart`); **Chuyến đi** → tap a finished trip |
| Trips | map 🧳 / tile / widget start a trip; top bar **Chuyến đi** sheet: end; tap a trip for numbers, album, rename, delete; the yellow button makes one from history; who sees new trips: **Cả chuyến đi mới** on each link and friend; see chapter 19 |

## Trip albums (chapter 19)

| Call | What |
|---|---|
| `GET <web>/lb/api/findme/trip-albums` | your trip albums (fm_user cookie) |
| `PUT <web>/lb/api/findme/trip-albums/by-trip/<trip id>` | make or rebuild one: `{title, from, until, mode, dates, exclude, cover, captions, journey}` |
| `<LOOKBACK_URL>/fm/<album id>#t=<ticket>` | the album page the WebView opens |

## Languages (chapter 23)

| Item | What |
|---|---|
| `lib/core/l10n/strings.dart` | one getter or method per text; add it to `StringsVi` (web's Vietnamese, verbatim) and `StringsEn` too |
| `s.close`, `s.friendsNow(name)` | read a text anywhere (the global `s`, `import 'package:findme/core/l10n/l10n.dart'`) |
| `s.decimal('1.5')` | `1,5` in Vietnamese, `1.5` in English |
| 👤 → Ngôn ngữ / Language | Theo điện thoại / Follow phone, Tiếng Việt, English; the welcome card has VI / EN |
| `s = const StringsEn();` in a test | English for that test; put `s = const StringsVi()` back in `tearDown` |
| `android/app/src/main/res/values(-vi)/strings.xml` | widget, Quick Settings tile and reminders channel texts; follow the phone's language |
| `lang` in `POST /signup` and `PUT /me/push` | tells the server which language to write the code mail and pushes in |

## Nearby buzz and together moments (chapter 27)

```powershell
flutter test test/features/nearby test/features/together   # the rule, the watch, the live connection, the moments
```

- Shared preference `findme.nearby`: the friends ticked for nearby buzz (`{id: name}`), forgotten at sign-out.
- Android notification channel `nearby` ("Bạn bè ở gần"), separate from `reminders`.
- Routes (server chapter 32): `POST /friends/{id}/together`, `GET /friends/together`; push `kind: together`.

## Update prompt from Google Play (chapter 28)

```powershell
flutter test test/features/update   # when to ask, "No thanks", Restart
```

- Only on a copy Play installed; `flutter run` and hand-installed APKs never show it.
- Shared preference `findme.updateDeclined`: the build declined and when (`<version code>:<ms>`), quiet for 2 days.
- To see it: newer build through **Play release**, open the app's Play Store page once, then reopen the app.

## Voice calls (chapter 29)

```powershell
flutter test test/features/calls    # a whole call without a phone
adb logcat -s FindMeCalls           # when Android refused to ring or to keep the call
```

- Shown when `GET /me` says `calls: true` (server: travel-heatmap chapter 35) and the build has `MQTT_URL`. No new config key.
- Push kind `call`, data only: `ticket`, `until`, `name`, `label`. `PUT /me/push` sends `calls: true`, so older builds never ring.
- Channel `findme/calls`; engine without a screen: `callRing`; notification channels `calls` (rings) and `ongoing_call`.
- Links: always through the relay. Friends: direct first.

## Stores on the map (chapter 30)

```powershell
flutter test test/features/stores
```

- `GET /stores` at start and on return after 10 minutes. Placed at `/admin` → Cửa hàng (server: travel-heatmap chapter 36).
