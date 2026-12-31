# 15. Background tracking (Find Me replaces Overland)

Until now every account needed a second app, **Overland**, to record GPS and send it to `/ingest`. Find Me now does
that itself, on Android and iPhone: tap the status chip above 📷 on the map, turn a switch on in the **📍 Vị trí**
sheet, allow location "always".

> Since 2026-12-01 (travel-heatmap trips-and-sharing step 4) location is used for three independent things, any
> combination: **Vị trí trực tiếp** (`live`: friends you chose see where you are now, over MQTT, nothing kept),
> **Ghi hành trình** (`record`: your own trail, uploaded to `/ingest`) and a running **trip** (chapter 19; its
> fixes are uploaded too). GPS and the notification run iff one of them is on; the MQTT sender only for live; the
> `/ingest` queue only for record or a trip. `TrackerController._apply()` derives all of it, and `TrackerState.on`
> now means "GPS running". The switches are saved as `findme.live` / `findme.record`; the native tile and widget
> still read `findme.enabled` as "GPS running". A phone from before (enabled, nothing saved) starts with both on.

Design: `docs/superpowers/specs/2026-11-04-findme-tracker-design.md`. Server side (unchanged): `travel-heatmap`
`docs/guide/04-overland.md` and `lambdas/src/ingest.ts`.

## 1. What and why

### How a phone records you while the app is closed

A normal app stops running a few seconds after you leave it. Recording in the background is a special permission,
and the two systems grant it differently:

| | Android | iPhone |
|---|---|---|
| What keeps the app alive | A **foreground service**: a piece of the app the OS treats as "the user knows this is running". It must show a notification the whole time (**Find Me đang dùng vị trí**). | The **location background mode** (`UIBackgroundModes: location` in `Info.plist`): while location updates are on, iOS keeps the app running. A small blue/arrow indicator may show. |
| Permission | "While using the app", then separately **"Allow all the time"**. On Android 11+ the second step is only in Settings, never a pop-up. | "While using", then **"Always"** (iOS asks the second time on its own, sometimes days later, or you set it in Settings → Find Me → Location). |
| When it still stops | Some brands (Xiaomi, Oppo, Samsung's battery saver) kill apps anyway. Exempt Find Me from battery optimisation. | You **force-quit** it (swipe up in the app switcher). Low Power Mode. The 7-day sideload signature running out (chapter 14). |

### Why the OS kills apps, and how Find Me comes back

Phones free memory by terminating background apps. Two survival tricks:

- **iPhone: significant location change.** A cheap service built on cell towers and Wi-Fi (no GPS). While Find Me
  has it switched on, iOS **relaunches Find Me in the background** whenever you have moved about 500 m, even if iOS
  had terminated it. That is how Overland survives too. So after a system kill there is a gap of up to ~500 m, then
  recording resumes. A force-quit is the one case iOS respects: then nothing relaunches it.
- **Android: restart after reboot.** The foreground service is rarely killed, but a reboot ends everything. A
  **boot receiver** (Android calls it when the phone has started) checks "was tracking on?" and starts it again.

### Which permission for what (2026-12-29)

| Turned on | Needs | After a restart |
|---|---|---|
| **Vị trí trực tiếp** alone | "While using the app" (one normal box) | Off until the app is opened; with "Always" it comes back by itself. The 📍 sheet says so |
| **Ghi hành trình**, a trip (also from the tile or the widget) | "Always" | Comes back by itself |

GPS that starts while the app is on the screen goes on with the screen off, "While using" or not. What "Always" adds is a
start with no screen, and a trail without holes needs that. Android 14 stops an app that tries it without "Always", so
`TrackerController._missing` lets "While using" start GPS only on the screen (`onScreenProvider`); else live waits for
`recover()`. Recording refused while live runs leaves live alone; the status says what is missing for a minute.

The two are independent: recording without live uploads to `/ingest` and never connects to MQTT, live without recording
keeps nothing. On the map ⏺ is always there, above 📍, and each switches only its own thing.

### When location is switched off

The plugin's error does not say why GPS stopped ("location is off" can be untrue), so `TrackerController._gpsFailed` asks
the phone: no permission → `needLocation`; no "Always" where it is needed → `needAlways`; the switch off → `locationOff`; both fine → `gpsFailed`. Each has its own words
and a button to the right settings page. Live stops meanwhile, so friends do not see an old spot as if it were now.
`recover()` starts both again when the app is back in front (the phone's quick settings count: they take the focus) and
every minute.

Off the screen Android does not let an app start a foreground service. So when location goes off while GPS runs, the
stream and its notification are kept, and Google's location service goes on by itself once location is back. The next
time the app is on the screen, GPS starts afresh once, in case it did not.

### The blue indicator (iPhone)

The tracker sheet (tap the status chip next to 📍, or long-press 📍) on an iPhone has **Hiện chỉ báo vị trí** (Overland calls it "App using location"). On, iOS shows a
blue pill by the clock while Find Me records in the background; tapping it opens the app. It changes nothing about
accuracy, battery or how often fixes come: it is a visible "still recording" sign, handy while testing (no blue
pill = not recording). Off by default. Android has no such switch: its notification already plays that role.

### Batteries and accuracy

The settings are Overland's recommended ones, fixed in code (`lib/features/tracker/data/geolocator_source.dart`):
iPhone asks for ~100 m accuracy (GPS still answers, usually 5-30 m) and pauses when you stand still (not while live
location is on: paused, iOS only resumes after the ~500 m wake, so live keeps GPS on and costs more battery); Android asks for
high accuracy every 5 s, only when you moved 10 m (so about every 7 s on foot, every 5 s on a bike, never when still). The server drops anything worse than 100 m and merges standing
still into one point a minute, so the phone does not need to be clever.

**Lying still, Wi-Fi guessing (Android).** Indoors, or with battery saver on (GPS off while the screen is off), the
phone answers with Wi-Fi guesses (30-100 m) that can land a street away while it lies on the table. `StillDetector.kt`
watches the accelerometer (5 Hz, batched by the sensor hub for 10 s: next to no battery, no permission): a 5 s slice
whose acceleration swings more than 0.5 m/s² is movement. While the fixes stream is listened to, `GeolocatorSource`
asks it ("findme/motion", `motion_channel.dart`) about every fix: if the phone has not moved since the last GPS fix,
for at least a minute, the new fix goes out as that GPS spot at the new time (`domain/still_hold.dart`
`holdWhenStill`), to the queue, the live position and the widget alike. Not when the GPS measures 2 m/s or more (a
ride so smooth that the phone looks still). No sensor, or no reading for a
minute (Android may stop sensors in the background): the fix goes out as it came. The server also drops Wi-Fi jumps
when it draws the trail (travel-heatmap guide 14). iPhone: not yet (its motion API needs a permission).

**Drift: a trail you never walked.** Between tall buildings the satellites' signals reach the phone by way of the walls,
and the place it works out can walk off by itself, 10 m at a time, round a block and back, each fix rated good (seen 2026-12-26: rated 4 to 12 m, standing still 100 m away). On
the map that is a loop of paws; to anything that looks at places alone (the server too) it is a walk. But the GPS
measures **speed** separately, from the Doppler shift of the signal, and while you stand still echoes hardly change it. `DriftGuard`
(`domain/drift_guard.dart`, Android and iPhone) compares the two for every step between two fixes:

| The GPS measures | The step | What goes out |
|---|---|---|
| under 0.3 m/s at both ends | any | the last believed spot, at the new time (a *held* fix) |
| more | faster than 1.5 x that speed + 1 m/s | held |
| more | in line with it | the fix; after a hold only from the second such step in a row |

It lets a fix through when it cannot tell: no speed measured (Wi-Fi guesses), a gap of over a minute with a clear
move, the first GPS fix after a Wi-Fi guess. If the place gets 300 m away step by step while the speed keeps saying "standing", the
speed is what is broken: the fix goes out and the guard sleeps until it sees 2 m/s again. The 🐞 GPS tab shows the
speed of every fix, and on the ones kept back `held, 85 m off`: how far from the held spot the phone claimed to be. While it holds, the map's marker, a new pin and a check-in use the
held spot too (`heldSpotProvider`); with recording and live both off nobody watches, and they show what the phone says. A trail recorded before this keeps its loops: speeds were never
stored, so the server cannot tell them from walks.

**Jumps to where you cannot be.** One fix a kilometre away, rated 5 m, five seconds after the last: no phone does that.
The guard calls a step a jump when it needs over 70 m/s (250 km/h) and the GPS did not measure a speed like it at both
ends (a plane does), or when it is over 300 m and faster than the measured speed allows (the second table row). The spot
stays put and the guard watches the place out there:

| What comes next | What happens |
|---|---|
| fixes back near the old spot | the jump leaves no mark |
| three GPS steps out there that the measured speed accounts for (some 30 m on foot) | you really are there: the trail goes on from there |
| no speed to go by, but at least three more fixes over a minute or longer | the same, but the next jump away is believed at once |

No jump: anything after 10 minutes without a fix (a flight, the phone off), a second fix that contradicts the first (an old
position at the start), the first GPS fix after nothing but Wi-Fi guesses. So coming out of the metro the trail and the
marker wait a few steps before they follow you. What it cannot catch is a false place you could really have reached at
the speed the GPS measured.

### More accurate location: motion and floors (Android, a switch)

**Vị trí chính xác hơn** in the 📍 sheet, off until you turn it on. The guard above believes the GPS's measured speed; between
or up in tall buildings that can be wrong as well. With the switch on, three more things are asked with every fix
(`MotionSense.kt` reads them, `domain/motion_sense.dart` decides, `DriftGuard` obeys). None of it is stored or sent.

| Sensor | Says | Needs |
|---|---|---|
| Google's activity detection (Activity Recognition Transition API) | still, on foot, or riding | the physical activity permission, Google Play services |
| step sensor | when the last step was | the same permission |
| air pressure | going up or down: pressure falls about 0.12 hPa a metre | no permission, but not every phone has the sensor (the sheet says so) |

| What they say | What the spot does |
|---|---|
| Android says still and no step since; or no step for 20 s once the phone has counted one | stays |
| a lift or stairs: 4 m up or down within 20 s | stays while it lasts |
| 6 m or more above the street, and walking about | stays within 200 m |
| riding: Android says so, or 4 m/s (14 km/h) measured in the last 2 minutes | the guard decides as without the switch |

The permission is asked for when the switch is turned on; refused, the switch stays off. Weather moves the pressure too, but over
hours, so only quick changes count. One floor on foot is too little to be sure of, and a ride up a hill is no floor. "Street
level" is where you were when recording started, after a ride, or once you are 200 m away from the building. It costs a little when
the sensors are wrong: the trail is up to 300 m late (200 m upstairs), and then goes on. The 🐞 GPS tab ends each line with
what they said: `still, standing, up 33 m`. iPhone: not built (its motion API needs a permission of its own).

### The queue: why "delete only after ok"

Every fix (one GPS position) is appended to a file on the phone, `queue.jsonl`, one line each. Uploading reads the
oldest up to 500, sends them in Overland's exact format, and **only when the server answers `{"result":"ok"}`**
removes them. Offline for a day? The file grows, and everything is sent later. If the app dies between "server said
ok" and "file rewritten", the same fixes are sent again next time, and the server simply overwrites them (it keys
points by time + device). Duplicates are harmless; losses are not.

Removing lines means rewriting the file. Writing over `queue.jsonl` directly could leave half a file if the phone
died in the middle. So the new content goes to `queue.jsonl.tmp`, then a **rename** swaps it in. A rename is atomic:
afterwards there is either the old file or the new one, never a mix.

The app asks "how many are waiting?" several times per fix, so `PointQueue` remembers the answer together with the
file's length, and reads the file again only when the length is not the one it left.

When does it upload? As soon as 50 fixes wait, or 1 minute after the last successful upload while moving (5 minutes
while still), or at once when the app goes to the background, tracking stops or the phone is plugged in, or when you
press **Gửi ngay** (chapter 20: live movement goes over MQTT, so `/ingest` can wait). A failure (no network, server error) waits 1, 2, 4, 8, 16, then 30 minutes before trying again.

| Server answer | What the app does |
|---|---|
| `200 {"result":"ok"}` | Removes that batch. |
| `401` | The token was replaced (another phone asked for one) or the account is switched off. Asks for a new token once and sends again. If the fresh token is refused too: keeps everything, shows **Token sai hoặc đã đổi**, tries again after the backoff. |
| `400` | The server says the batch is malformed: a bug in the app. Moves it to `rejected.jsonl` (kept, not retried) and shows **Điểm bị từ chối: N**, so one bad batch cannot block the rest. |
| anything else, or no answer | Keeps everything, tries again later. Not shown as a problem. |

### The token

The app gets the ingest token itself: when tracking is switched on with no token, or after `/ingest` says 401, it
calls `POST /me/ingest-token` with the sign-in token (like `/me`). The server makes a new token for the account
(the old one, e.g. Overland's, stops at once) and the app keeps it in the Keychain / Keystore like the sign-in
session (chapter 04), with the account's `sub`, never shown, never logged.

| `/me/ingest-token` answer | What the app does |
|---|---|
| `200 {"url", "token"}` | Saves the token, uploads. (`url` is `<API_URL>/ingest` and is not used.) |
| `401` | The usual signed-out screen; shows **Chưa có token** until you sign in again. Fixes are kept. |
| `403` | Admin login or a switched-off account: **Tài khoản này không ghi được hành trình**, not asked again until **Gửi ngay** or the switch. |
| `429`, other errors, no answer | **Chưa có token**, tries again after the backoff. |

It is only asked for while the account that owns the tracking is signed in, never for someone else's sign-in.

Only a deliberate **sign-out (👤 → 👋)** or account delete ends tracking on this phone: GPS stops at once, a running trip ends
(on the server too), then one last upload attempt of at most 10 s, then the queue and the token are deleted. When the sign-in merely expires (30 days, or a 401 from the API), tracking carries on: the ingest
token does not depend on the sign-in. If **another account** signs in on the same phone, the previous account's
tracking is ended first, so nobody's points are ever sent with someone else's token.

## 2. Code

| File | Role |
|---|---|
| `lib/features/tracker/domain/fix.dart` | `Fix` (one position) and `overlandBatch` (the exact JSON `/ingest` reads). |
| `lib/features/tracker/domain/upload_policy.dart` | When to upload (50 / 5 min) and the backoff steps. Pure functions, easy to test. |
| `lib/features/tracker/data/point_queue.dart` | The queue file: append, peek, commit, reject, crash-safe rewrite. |
| `lib/features/tracker/data/ingest_client.dart` | One `POST /ingest`; maps the answer to ok / unauthorized / rejected / retry. Not `ApiClient` on purpose: that one would sign you out on a 401. |
| `lib/features/tracker/data/tracker_store.dart` | The token (secure storage) and the on/off flag (`shared_preferences`, read by Android's boot receiver). |
| `lib/features/tracker/data/geolocator_source.dart` | The real GPS through the `geolocator` package. Tests use a fake (`test/helpers/tracker_fakes.dart`). |
| `lib/features/tracker/domain/drift_guard.dart`, `still_hold.dart` | Takes back fixes that wandered off by themselves (section 1). Pure, one per GPS stream. |
| `lib/features/tracker/domain/motion_sense.dart`, `data/sense_channel.dart`, `android/.../MotionSense.kt` | "More accurate location": what the sensors say, whether it holds the spot, and the native side. |
| `lib/features/tracker/presentation/tracker_controller.dart` | The brain: start/stop, each fix into the queue, one upload at a time. |
| `lib/features/tracker/presentation/tracker_sheet.dart` | The tracker sheet, plus `trackerDisclosed` (the dialog shown before the first location prompt) and `trackerStatus`. |
| `lib/features/tracker/presentation/track_button.dart` | The map's location controls above 📷: 📍 (a share-location pin, live on/off), the red ⏺ / ■ above it (recording, live or not), the round 🧳 for trips with its name beside it, and the status chip; rides above the trail sheet. |
| `lib/features/tracker/data/wake_channel.dart` + `ios/Runner/AppDelegate.swift` | iPhone: significant-location monitoring and the background relaunch. |
| `android/.../BootReceiver.kt` + `trackerBoot` in `lib/main.dart` + `lib/features/tracker/boot.dart` | Android: restart after a reboot. |

### First native code: how Dart and Swift / Kotlin talk

Until now every line was Dart. Two small native files do what no Flutter package covered.

**A method channel** is a named pipe between Dart and the platform. `WakeChannel` (Dart) and `AppDelegate.swift`
both open `findme/tracker`:

```dart
static const _ch = MethodChannel('findme/tracker');
await _ch.invokeMethod<void>('startSignificant');   // Dart -> Swift
_ch.setMethodCallHandler((call) async { if (call.method == 'wake') f(); }); // Swift -> Dart
```

```swift
let ch = FlutterMethodChannel(name: "findme/tracker", binaryMessenger: messenger)
ch.setMethodCallHandler { call, result in ... startMonitoringSignificantLocationChanges() ... }
channel?.invokeMethod("wake", arguments: nil)   // on every significant change
```

**`AppDelegate.swift`, line by line, in words:**

1. `CLLocationManager` is Apple's location object. One is kept for significant changes only (geolocator has its
   own for GPS).
2. `didFinishLaunchingWithOptions` runs on every start. If `launchOptions` contains `.location`, iOS started us
   *because of a location event*: there is no window. Apple says to restart significant monitoring right away.
   With no window, Flutter's usual engine (created by the window's storyboard) never starts, so this code starts
   its own `FlutterEngine`, registers the plugins and runs the screenless Dart function `trackerBoot` (the same
   one Android uses after a reboot). It calls `resume()`: tracking is back.
3. `didInitializeImplicitFlutterEngine` runs when the normal, windowed engine starts (you opened the app). The
   background engine is stopped, so only one copy of Dart writes the queue.
4. `locationManager(_:didUpdateLocations:)` is each significant change: it sends `wake` to Dart, and Dart restarts
   the GPS stream (iOS may have paused it while you stood still).

**`BootReceiver.kt`, in words:** Android calls `onReceive` with `BOOT_COMPLETED` after a restart (the manifest
declares the receiver and the `RECEIVE_BOOT_COMPLETED` permission). It reads the on/off flag Dart saved
(`shared_preferences` keeps it in the `FlutterSharedPreferences` file with a `flutter.` prefix). If it was on, it
starts a Flutter engine without any screen and runs the Dart function `trackerBoot` (marked
`@pragma('vm:entry-point')` so the compiler keeps it). `trackerBoot` resumes the tracker; geolocator's foreground
service shows its notification again. When you then open the app, `MainActivity` stops that screenless engine before the
screen's own Dart starts, so only one copy ever writes the queue (the iPhone does the same in `AppDelegate`).

**`MainActivity.kt`, the other job:** it gives Flutter one engine kept for the life of the process. Otherwise the engine
dies with the screen when you swipe the app out of Recents, and recording stops with it (chapter 17, section 3). Because the engine outlives the screen, `shouldDispatchAppLifecycleState`
keeps Flutter from telling Dart "detached" when Android destroys the screen: coming back from "detached" skips `onShow`,
and the map stayed asleep on its last picture. Dart stays "paused" instead and wakes up normally.

## 3. Run

```powershell
flutter run --flavor dev --dart-define-from-file=config/dev.json
```

1. Sign in, tap the status chip above 📷 (**Vị trí: tắt**).
2. Turn **Ghi hành trình** on. Read the explanation, **Đồng ý**. Allow location (for **Vị trí trực tiếp** alone that is all); on Android 11+ the app shows
   **Thiếu quyền vị trí "Luôn luôn"**: tap **Mở cài đặt** → Permissions → Location → **Allow all the time**, come
   back, switch on again.

### Fake a walk on the emulator

The emulator has no GPS, but it can replay a route:

1. In the emulator window: **⋯ (Extended controls) → Location → Routes**.
2. Search two places a few hundred metres apart (or load a `.gpx` file), **Save route**, set speed, **Play route**.
3. Watch the tracker sheet (tap the chip "Đang ghi"): **Điểm cuối** says "vừa xong", **Điểm chờ gửi** grows.

## 4. Look

- The chip says what is on, with a green dot while GPS runs: "Đang chia sẻ vị trí · đang ghi", "Đang chia sẻ vị trí",
  "Đang ghi" or "Vị trí: tắt". On a trip it says "Đang đi · còn …", and 🧳 is blue with "Kết thúc chuyến đi" beside it.
- The sheet: status, the two switches, trip presets, waiting count, last upload, last fix, **Gửi ngay**.
- Live only: the waiting count stays 0 and nothing goes to `/ingest`; the friend's marker moves.
- The 🐞 console (dev builds): `POST /api/ingest 200`; tap it: the body shows `coordinates: •••` (never the real
  numbers).
- The map of that account (on the phone or the web) gets the new paw prints within a minute after an upload.
- `travel-heatmap` ingest log line: `{"received":N,"stored":N,...}` (ch04 **4. Look**).

## 5. Test

Unit and widget tests, no device:

```powershell
flutter test test/features/tracker
```

On devices (by hand; not done automatically):

| Check | How | Expected |
|---|---|---|
| Records in the background | Emulator route playing, press Home, wait 5 min, reopen | Points kept coming (Điểm cuối recent), uploads happened |
| Offline | Emulator: turn Wi-Fi + data off, walk the route, turn back on, **Gửi ngay** | Điểm chờ gửi back to 0, nothing missing on the map |
| Reboot (Android) | Tracking on, then `adb reboot`, wait for the home screen, play the route | The notification **Find Me đang dùng vị trí** is back without opening the app, Điểm cuối moves |
| iPhone relaunch | Sideloaded build (chapter 14), tracking on, leave it in the background for hours (iOS kills it eventually), walk > 1 km | Points from after the walk appear; a gap of ≤ ~500 m is normal |
| Sign-out | 👤 → 👋, sign in again | Vị trí: tắt, Điểm chờ gửi 0 |

`adb` lives in `D:\Android\Sdk\platform-tools` (chapter 01).

## 6. Moving an account from Overland to Find Me

Two apps sending for the same account at the same time would interleave their points (both iPhones say
`device_id: iphone`). So: try Find Me on a **different** account first. When you switch your own account, turn
Overland's tracking off (or uninstall it) *before* switching Find Me's on. Switching Find Me on asks the server for a
new token, which stops Overland's at once.

## 7. Google Play

Play reviews apps that read location in the background. What it needs, and where it lives:

- **Prominent disclosure** before any permission prompt: the dialog in `tracker_sheet.dart` (text says what, in the
  background even when closed, why, sent to the Find Me server; **Đồng ý** / **Không**).
- **Background location declaration** in Play Console (App content → Sensitive permissions), a **demo video**, a
  **privacy policy URL**, and the **Data safety** form. Drafts for all of these: [play-store-location.md](play-store-location.md).
- Play account and app IDs: chapter 14.

## 8. Troubleshooting

| Symptom | Fix |
|---|---|
| **Thiếu quyền vị trí "Luôn luôn"** | Settings → Apps → Find Me → Permissions → Location → Allow all the time (iPhone: Settings → Find Me → Location → Always, Precise on). |
| **Thiếu quyền vị trí** | Location is refused altogether: the same page → Allow only while using the app is enough for live, all the time for recording and trips. |
| **Điện thoại đang tắt vị trí** | The phone's own location switch is off; the permission is fine. **Mở cài đặt vị trí**, or the switch in the phone's quick settings. GPS and live start again by themselves: at once when the app is back in front, else within a minute. |
| **GPS chưa chạy được, đang thử lại** | Location is on and allowed, and GPS stopped all the same. On Android most likely Google's **Location Accuracy** is off (the button leads there): Google's service then refuses to start, and the plugin calls that "location is off" too. Tried again every minute. 🐞 → GPS has the error's kind. |
| **Tiết kiệm pin: vị trí sẽ lệch** (Android) | Power saving is on. With the screen off Android switches the GPS chip off for every app, foreground service or not: fixes then come from Wi-Fi / cell towers (30-70 m, hopping hundreds of metres) or not at all for minutes. No app can override it; turn power saving off while recording. Checked when GPS starts and every minute (`powerSavingProvider`). The 🐞 GPS tab shows it as `acc 40 m` lines and `+300 s` gaps. |
| **Chưa có token** | Signed out (sign in again) or offline / server busy (it retries; **Gửi ngay** asks now). Fixes are kept meanwhile. |
| **Token sai hoặc đã đổi** | `/ingest` refused even a fresh token: the account is probably switched off. Check it on the admin page. |
| **Tài khoản này không ghi được hành trình** | `/me/ingest-token` said 403: an admin login or a switched-off account. |
| Notification missing on Android 13+ | Notifications for Find Me are off; tracking still runs. Allow notifications to see it. |
| Stops after a while (Android) | Battery optimisation: Settings → Apps → Find Me → Battery → Unrestricted. The tracker sheet has a shortcut. |
| **Chưa có token** on the iPhone after a while in the pocket (fixed 2026-11-06) | The Keychain was only readable while unlocked, so a locked phone "lost" the token. Now it is readable after the first unlock since power-on, and the app keeps the token in memory once read. Only right after a reboot, before the first unlock, nothing can be read: fixes wait and go after you unlock. |
| Stops after a while (iPhone) | You force-quit it, or Low Power Mode is on, or the sideload expired (reinstall). |
| **Điểm bị từ chối** above 0 | A bug in the app's batch format. Keep `rejected.jsonl` (in the app's files) for debugging; report it. |
| A loop of paws where you never went | Drift between buildings. 🐞 → GPS: `held` lines are the ones kept back, with how far off they were. Wrong paws with no `held` beside a speed near 0 mean the guard missed them; a speed that agrees with the loop means the GPS was fooled on both. |
| **Vị trí chính xác hơn** does not turn on | The physical activity permission was refused; after two refusals Android no longer asks. **Mở cài đặt** → Permissions → Physical activity → Allow. |
| Points on the map late | Uploads wait for 50 fixes or 5 minutes. **Gửi ngay** sends at once. |

## 9. The account moves to another phone

Only the account's one phone gets an upload token (chapter 04, "One phone per account"). When it moves, the old phone's
upload gets 401, its request for a new token gets `401 other-phone`, and `forget(upload: false)` ends tracking without
a last upload. It hears this at its next upload, so a phone that is still or offline finds out later; the server takes
nothing from it meanwhile.

## Revision notes

**Key concepts**
- Background location: Android = foreground service + notification + "Allow all the time"; iPhone = location
  background mode + "Always".
- Survival: iPhone significant-location relaunch (~500 m); Android boot receiver. Neither survives a force-quit.
- Queue: append-only file, removed only after `{"result":"ok"}`, rewritten via temp file + rename.
- A method channel is a named pipe between Dart and Swift/Kotlin.

**Diagram**

```
GPS (geolocator) --> TrackerController --> queue.jsonl --(50 / 5 min / Gửi ngay)--> POST /ingest
       ^                     |                  ^                                        |
 wake (iOS significant)      |                  +------ kept unless {"result":"ok"} ------+
 boot receiver (Android) ----+
```

**Self-check**

<details>
<summary>1. Why can't Android just ask for "Allow all the time" in a pop-up?</summary>

Since Android 11 the system only offers that choice in Settings. The app can only send you there.
</details>

<details>
<summary>2. The phone dies right after the server said ok. What happens?</summary>

The queue was not rewritten yet, so the same fixes are sent again. The server overwrites points with the same time
and device, so nothing is duplicated and nothing is lost.
</details>

<details>
<summary>3. Why does a 401 from /ingest not sign you out?</summary>

The ingest token and the sign-in session are different things. A wrong ingest token only stops uploads; the
fixes stay queued until a new token works.
</details>

<details>
<summary>4. Why does AppDelegate start its own Flutter engine on a location relaunch?</summary>

A background relaunch opens no window, and the normal engine is created by the window. Without its own engine,
no Dart code would run, so tracking would not resume.
</details>

Next: back to [README](README.md).
