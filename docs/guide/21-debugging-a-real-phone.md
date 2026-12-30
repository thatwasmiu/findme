# Chapter 21: Debugging a real phone

The commands that answer "what is the app doing on that phone right now?": connect without Android Studio, read logs,
tell a crash from a freeze, see memory and CPU, stop the Dart code where it is and print its stack, check GPS,
permissions, battery limits and the files the app keeps. Every command here was used on a real phone (a Galaxy A12,
SM-A125F) or is a standard `adb` command, and is read-only unless it says otherwise.

Chapter 02 covers `flutter run`, hot reload and the 🐞 console; chapter 15 covers the tracker's own tests. This
chapter is for when something goes wrong on a phone in your hand.

## 1. Setup once

`adb` (Android Debug Bridge) is in `D:\Android\Sdk\platform-tools` and is **not on PATH**. In PowerShell, make a
short name for the session:

```powershell
Set-Alias adb D:\Android\Sdk\platform-tools\adb.exe
```

In Git Bash: `alias adb=/d/Android/Sdk/platform-tools/adb.exe`. The rest of this chapter writes plain `adb`.

On the phone, turn on **Developer options** once: Settings → About phone → Software information → tap
**Build number** 7 times. Then Settings → **Developer options** has everything below.

Package names (one per flavor, both can be installed side by side):

| Build | Package | Name on the phone |
|---|---|---|
| `--flavor dev` | `app.findme.mobile.dev` | Find Me Dev |
| `--flavor prod` | `app.findme.mobile` | Find Me |

The examples use the dev one. `$P` below means the package; in PowerShell set `$P = 'app.findme.mobile.dev'`.

## 2. Connecting the phone

### 2.1 With a cable

1. Developer options → **USB debugging** on.
2. Plug the cable in and unlock the phone. A notification "USB …" should appear: pick **File transfer**.
3. The phone asks **Allow USB debugging?** → **Allow** (tick "Always allow from this computer").
4. `adb devices` lists it as `device`.

| You see | Means |
|---|---|
| empty list, no "USB" notification on the phone | the cable only charges, or the port is loose: try another cable or port |
| empty list, Windows shows no Samsung/Android device (`Get-PnpDevice -PresentOnly \| ? FriendlyName -match 'SAMSUNG\|Android'`) | same as above, or the Samsung USB driver is missing (download it from Samsung's developer site and install it yourself) |
| `unauthorized` | the "Allow USB debugging?" prompt is waiting on the phone |
| `offline` | `adb kill-server`, unplug, plug in again |

### 2.2 Without a cable (Wireless debugging, Android 11+)

The phone and the PC must be on the **same Wi-Fi**. This is the quickest way when no data cable is at hand.

1. Developer options → **Wireless debugging** on → **Allow**.
2. Tap the words **Wireless debugging** to open its page. At the top: **IP address & Port**, e.g.
   `10.6.66.33:35863`. That is the **connect** address.
3. Tap **Pair device with pairing code**. A popup shows a **Wi-Fi pairing code** (6 digits) and its own
   **IP address & Port**, e.g. `10.6.66.33:43785`. That is the **pairing** address: a different port. Keep the popup
   open until step 4 is done; closing it changes the code.
4. On the PC:

```powershell
adb pair 10.6.66.33:43785 016697      # pairing address + code; once per PC
adb connect 10.6.66.33:35863          # connect address; every time
adb devices -l                        # 10.6.66.33:35863  device  model:SM_A125F
```

`failed to connect` before pairing is normal: pair first. Both ports change when Wireless debugging is turned off
and on again, so read them from the phone each time. `adb mdns services` can find phones by itself on some networks,
not on all.

With more than one device attached, add `-s <serial>` to every command: `adb -s 10.6.66.33:35863 shell …`.

`adb disconnect` drops the wireless link; turning Wireless debugging off on the phone closes it for good.

## 3. Is the app running, stuck or gone?

```powershell
adb shell pidof $P                                          # the process id, nothing if not running
adb shell "ps -A -o PID,STIME,TIME,S,NAME | grep -i findme" # start time, CPU time used, state
```

`TIME` is the CPU time the process has used. Run it twice a few seconds apart:

| What you see | Means |
|---|---|
| no line | not running (crashed, force-stopped, or Android removed it) |
| `TIME` barely moves, state `S` (sleeping) | normal: idle, waiting for GPS or the network |
| `TIME` climbs about 1 s per second, state `R` (running) | **frozen in a loop**: the Dart code never lets go of the main thread |
| `STIME` changed since last time | the process restarted (crash, Force stop, or Android killed it in the background) |

Which threads use the CPU (the main thread has the same id as the process):

```powershell
adb shell "top -H -n 1 -p <pid> | head -15"
```

A Flutter app's main thread is named after the package (cut to 15 letters, e.g. `ndme.mobile.dev`); `1.raster` draws
frames; `DartWorker` threads do GC and isolates. Since Flutter 3.29, Dart runs **on the main thread**, so a Dart loop
freezes the whole app and Android shows **"… isn't responding"** (an ANR) after about 5-10 s without an answer to a
touch.

## 4. Logs

`adb logcat` is the phone's log, shared by every app. `-d` prints what is there and stops (without it, it follows).

```powershell
adb logcat -d -t 2000 > $env:TEMP\phone.log                 # last 2000 lines to a file
adb logcat -d --pid=(adb shell pidof $P)                    # only our process
adb logcat -d -s flutter                                    # only print()/debugPrint() from Dart
adb logcat -d -b crash                                      # crashes only; kept until the phone restarts
adb logcat -d -b main,system | Select-String 'ANR in|Input dispatching|FATAL EXCEPTION'
adb logcat -c                                               # empty the log (to start a clean capture)
```

- **A crash** (the process dies): `FATAL EXCEPTION` (Kotlin/Java) or a `DEBUG` tombstone (native) in `-b crash`.
  A Dart exception is **not** a crash: it shows in the 🐞 Errors tab and in `-s flutter`, and the app goes on.
- **A freeze**: `ANR in app.findme.mobile.dev … Input dispatching timed out` in the `system` buffer, and no crash.
- The log is a ring: on a busy phone lines older than ~20-30 minutes are gone. Capture it soon after the problem,
  or `adb logcat -c` first and reproduce.
- `flutter logs -d <serial>` follows only Flutter's lines, like `-s flutter`.

Our app never logs tokens, coordinates, share or friend codes (chapter 02), but other apps and the system do (for
example `LocationManager` lines). Look at a log before you paste it anywhere.

## 5. Memory and CPU

```powershell
adb shell dumpsys meminfo $P            # memory by kind; look at the summary at the bottom
adb shell dumpsys gfxinfo $P            # frame times since the app started (Janky frames %)
adb shell dumpsys gfxinfo $P reset      # start counting again, use the app, then read it
```

In `meminfo`, **TOTAL PSS** is the app's share of RAM and **TOTAL SWAP PSS** what Android pushed to swap. Read it twice a minute apart: a
steady number is fine, one that keeps climbing is a leak or a loop. The frozen one in §10.1 had **1,497,579 KB PSS and 851,224 KB in swap**,
with Native Heap only 10 MB: Dart's own heap was growing without end. Dart's heap does not have its own line; it
falls under "Other mmap" / "Unknown".

**Where the CPU goes** (no root needed for a debuggable app; the dev flavor is one):

```powershell
adb shell simpleperf record --app $P -t <pid> --duration 3 -g -o /data/local/tmp/fm.data
adb shell "simpleperf report -i /data/local/tmp/fm.data --sort dso,symbol -n | head -40"
```

`libflutter.so` has no symbols, so its lines read `libflutter.so[+224b960]`: good enough to tell "all in the Flutter
engine / GC" from "in Kotlin" or "in the kernel", not more. For Dart functions use §6.

Debug builds are several times slower than release ones: judge speed, frame times and memory only on a
`--profile` or release build (`flutter run --profile --flavor dev …`; DevTools works with `--profile`).

## 6. Stopping the Dart code and reading its stack

A debug build (what `flutter run` installs) runs a **VM service**: a WebSocket on the phone that lets a tool pause
the Dart code, read its stack and evaluate expressions. DevTools uses it; so does `tool/vm_stack.dart`.

### 6.1 Get the VM service address

- Installed with `flutter run`: it prints `A Dart VM Service on … is available at: http://127.0.0.1:…/…=/`.
  `flutter run --machine` prints it as `"wsUri":"ws://127.0.0.1:…/…=/ws"`.
- Already running (installed earlier, or reopened):

```powershell
flutter attach -d 10.6.66.33:35863 --app-id app.findme.mobile.dev --machine > $env:TEMP\attach.log
# in another window, once the log shows "app.started":
Select-String '"wsUri":"[^"]*"' $env:TEMP\attach.log
```

`flutter attach` finds the address in logcat, where the app wrote it **when it started**. If the process has been
running a long time, that line has rotated out of the log and attach waits forever
(`Waiting for a connection from Flutter on SM A125F...`). Then: leave attach running, Force stop the app on the
phone (§8) and open it again: attach connects within seconds. A frozen app is easy to freeze again with the same
steps once attach is waiting.

The address belongs to one process: after the app restarts (new `STIME` in §3), run attach again.

### 6.2 Print the stack, or the 🐞 errors, from the PC

```powershell
dart tool/vm_stack.dart ws://127.0.0.1:64706/eQrZAbbT9yw=/ws           # top 40 frames of the main isolate
dart tool/vm_stack.dart ws://127.0.0.1:64706/eQrZAbbT9yw=/ws errors    # the 🐞 Errors list, oldest first
```

The script pauses the main isolate, prints, and resumes it. On a healthy app the stack is whatever was running at that
moment (a build, a timer). On a frozen app it is the loop, and the same few frames repeat. This is the output that
found the freeze in §10.1:

```
#1 notifyListeners (package:flutter/src/foundation/change_notifier.dart:442)
#2 add (package:findme/core/debug/debug_log.dart:98)
#3 <anonymous closure> (package:findme/core/debug/debug_log.dart:148)
#4 reportError (package:flutter/src/foundation/assertions.dart:1193)
#5 notifyListeners (package:flutter/src/foundation/change_notifier.dart:437)
#6 add (package:findme/core/debug/debug_log.dart:98)
...
```

The `errors` mode works because the 🐞 console keeps its lists in memory (`DebugLog.instance`): even when the
screen is frozen and you cannot open the console, the PC can read it.

### 6.3 DevTools

The `"app.devTools"` line of attach (or `flutter run`'s output) has a DevTools link. Its **Debugger** tab pauses and
shows the stack with source; **Memory** shows the Dart heap by class; **Performance** shows frame times (meaningful in
`--profile` only); **Logging** has `print` and errors.

## 7. Location: GPS, permission, power limits

```powershell
adb shell dumpsys package $P | Select-String 'LOCATION|POST_NOTIFICATIONS'   # granted=true/false per permission
adb shell appops get $P | Select-String 'LOCATION'                            # allow / foreground / ignore
adb shell settings get secure location_mode                                   # 3 = location on, 0 = off
adb shell settings get global low_power                                       # 1 = Power saving on
adb shell dumpsys deviceidle | Select-String 'mState|mLightState'             # Doze: ACTIVE / IDLE
adb shell am get-standby-bucket $P                                            # 10 active … 40 rare, 45 restricted
adb shell dumpsys activity services $P                                        # is GeolocatorLocationService running?
adb shell dumpsys notification --noredact | Select-String -Context 0,3 'findme'  # the "Find Me đang dùng vị trí" notification
```

- **Precise or approximate?** `ACCESS_FINE_LOCATION: granted=true` = precise. Only `ACCESS_COARSE_LOCATION` granted =
  approximate: every position is rounded to about 2 km. Fix on the phone: Settings → Apps → Find Me Dev → Permissions
  → Location → **Use precise location**.
- **Background**: `ACCESS_BACKGROUND_LOCATION: granted=true` ("Allow all the time") is needed for tracking with the
  screen off.
- **Power saving on** (`low_power` = 1) turns the GPS chip off with the screen off: tower fixes or none. The tracker
  warns about it (cheatsheet "Timings").
- `GeolocatorLocationService` restarts by itself after the process dies (`START_STICKY`), so its notification can be
  there with no app behind it. Force stop (§8) removes both.

`adb shell dumpsys location` shows the providers (gps, network, fused), who is asking for updates, and the **last
known positions**: those are real coordinates. Read it on your screen; do not paste it into chats or tickets.

**Why a first fix is rough:** a GPS that was off answers first with a Wi-Fi or cell-tower fix (often 50-150 m off);
satellites take 5-30 s to give 5-20 m. While the tracker runs, the GPS stays warm. A camera pin therefore keeps
the best of several reads for up to 14 s (`bestSpot` in `lib/features/pins/presentation/pins_controller.dart`).

**Emulator only:** `adb emu geo fix <lon> <lat>` fakes a position (chapter 17).

## 8. Starting, stopping, resetting

| Command | Does | Undo |
|---|---|---|
| `adb shell monkey -p $P -c android.intent.category.LAUNCHER 1` | opens the app like a tap on its icon | — |
| `adb shell am force-stop $P` | **stops everything**: the screen, the tracker, GPS, the live link. Same as Settings → Apps → Force stop. Tracking stays "on" in its settings and comes back when the app opens or the phone restarts | open the app |
| `adb shell am kill $P` | kills it only if it is in the background (like Android freeing memory) | — |
| `adb shell pm revoke $P android.permission.ACCESS_FINE_LOCATION` | takes precise location away (the app is killed) | `pm grant` the same, or the Settings screen |
| `adb shell pm clear $P` | **deletes all the app's data**: sign-in, queued points not yet uploaded, the widget's day. Like reinstalling | none: sign in again |
| `adb reboot` | restarts the phone; tracking should come back on its own (chapter 15) | — |

`force-stop` and `pm clear` lose state you may need: capture logs, the stack (§6) and files (§9) first.

## 9. The app's files

A debuggable app's private folder can be read with `run-as` (prod builds cannot):

```powershell
adb shell run-as $P ls -l files app_flutter shared_prefs
adb shell run-as $P cat shared_prefs/FlutterSharedPreferences.xml      # switches: flutter.findme.tracking, .live, .record, trip ids
adb shell run-as $P ls -l files/widget                                 # widget.png, day.jsonl, last.json, tiles/
adb exec-out run-as $P cat files/widget/widget.png > widget.png        # copy a file to the PC
```

Tokens live in `flutter_secure_storage` (encrypted with the Android Keystore): nothing to read there, on purpose.
The upload queue and `day.jsonl` hold **coordinates**: copy them to the PC only to debug, and delete the copies.

## 10. Recipes

### 10.1 The app froze ("isn't responding"), then opens to a black screen

Seen 2026-12-10 on the Galaxy A12. Do **not** tap "Close app": the frozen process is the evidence.

1. Connect (§2) and check it is a loop, not a crash: §3 shows `TIME` climbing, state `R`; §4 shows `ANR in … Input
   dispatching timed out` and nothing in `-b crash`.
2. Memory (§5): PSS growing between two reads = the loop allocates.
3. Stack (§6): start `flutter attach`; if it waits forever, Force stop on the phone, open the app, repeat the steps
   that froze it; then `dart tool/vm_stack.dart <wsUri>` and, for the 🐞 list, `… errors`.
4. The repeating frames name the loop. That day: `DebugLog.add` → `notifyListeners` → the 🐞 badge rebuilt mid-build
   → Flutter error → `hookErrors` → `DebugLog.add` … (fixed: `DebugLog` now notifies in a microtask).
5. Why the screen stayed black: the app keeps one Flutter engine for the whole process (`MainActivity.kt`), so
   reopening shows the same stuck engine. Why location stayed on: its only switch is on that screen. Force stop ends
   both.

### 10.2 The app closes by itself

`adb logcat -d -b crash` right away (it survives until the phone restarts). `FATAL EXCEPTION … at app.findme…`
points at Kotlin code (`android/app/src/main/kotlin`); a native tombstone usually at a plugin.

### 10.3 Tracking stopped with the screen off

Check, in order: §7 background permission and `low_power`; `am get-standby-bucket` (45 = restricted: Settings → Apps
→ Find Me → Battery → **Unrestricted**); `dumpsys activity services $P` for `GeolocatorLocationService`; the 🐞 GPS
tab for `+60 s` gaps (chapter 02).

### 10.4 Positions are off by tens of metres

§7: precise permission, Power saving, and whether the GPS was warm. Compare the 🐞 GPS tab's `acc` with Google Maps'
blue circle at the same spot.

### 10.5 Something looks slow

Install a profile build (§5), `dumpsys gfxinfo $P reset`, use the slow screen for a minute, `dumpsys gfxinfo $P`:
"Janky frames" and the 90th/95th percentile frame times. DevTools Performance (§6.3) shows which build or paint
took long.

## 11. Screenshots and recordings

```powershell
adb exec-out screencap -p > shot.png                       # a screenshot straight to the PC
adb shell screenrecord --time-limit 30 /sdcard/rec.mp4     # up to 30 s; Ctrl+C stops earlier
adb pull /sdcard/rec.mp4; adb shell rm /sdcard/rec.mp4
```

A map screenshot shows where you are: crop it before sharing.

## 12. Crash reports from other people's phones (Sentry)

Everything above needs the phone on your desk. With `SENTRY_DSN` in `config/dev.json` / `config/prod.json` (and in
the CI secret that writes `config/dev.json`), every build sends uncaught Dart errors, Kotlin crashes, native crashes
and ANRs ("isn't responding") to Sentry (free plan: 5k errors a month). Empty key = Sentry never starts.

- Get the key: sentry.io → new project → Flutter → copy the DSN (`https://…@….ingest.sentry.io/…`). It only lets
  someone *send* events, so it is fine inside the app, but keep it out of git like the rest of the config.
- `release` is `findme@<APP_VERSION>`, so pass `APP_VERSION` (cheatsheet) to tell builds apart; `environment` is
  `release` or `debug`.
- What leaves the phone: stack, device model, Android version, app state. Not the user, not requests, not
  `debugPrint` lines, no screenshots. Every message, breadcrumb and Flutter error description goes through `scrub`
  (`lib/core/crash/crash_reports.dart`): emails, `Bearer` tokens, url query strings, numbers with 4+ decimals
  (coordinates), long ids with a digit (share/trip ids, tokens) and 8-symbol friend codes become `<email>`, `<num>`,
  `<id>`, `<code>`. It is pattern matching: if a Sentry issue ever shows a value it should not, add a rule and a line
  to `crash_reports_test.dart`.
- Kotlin, native and ANR events come from Sentry's Android SDK and skip `scrub`; they carry stacks, device info and
  the labels of §13.
- The headless entries (`trackerBoot`, `tripCommand`) start Sentry too, so a tracker crash after a reboot shows up.

## 13. Slow screens and hidden failures (Sentry)

The same `SENTRY_DSN` also tells how fast the app is on people's phones and what it swallows quietly. Without the key
none of this runs. What is sent:

| What | Where in Sentry | Good to know |
|---|---|---|
| Slow and frozen frames per screen, for as long as it is used | Explore → Traces, `span.op:ui.screen`; sum `frames.slow`, `frames.frozen`, `frames.total`, group by the span's name | `ScreenWatch`. Slow: over 1/60 s to build or draw. Frozen: over 700 ms. One span per visit, cut every 5 minutes; `findme.worst_frame_ms` is its longest frame |
| How long the app takes to start | Dashboards → Mobile Vitals; `span.op:app.start` | Cold and warm, measured by the SDK. Reopening the app while its process lives is no start |
| How long each sheet or page takes to open | `span.op:ui.load` | `… initial display` inside it = the first frame; the whole span lasts until the calls it made are answered |
| Calls to the server | `span.op:http.client` | `ApiTiming`. Every call while the app or a screen opens; otherwise only failed ones and those over 1 s; in the background only 5xx |
| Failures the app gets over by itself | Issues, `level:warning`, `area:push` (`sign-in`, `live`, `tracker`, `widget`…) | `reportQuiet`. The same one once a day per phone, at most 20 kinds a day; no network, signed out and wrong passwords are left out |

Everything carries three labels: `tracking` (on / off), `map_style` (built-in / imported) and `offline_map` (yes / no).
On issues they are tags, on spans attributes that start with `findme.`.

- **What leaves the phone.** Spans skip `beforeSend`, so they have their own filter, `scrubSpan`: the name and every
  text go through `scrub`, and only the attributes on its list stay (no address, user, phone name or time zone). A call
  is its method and masked path (`GET /api/friends/•`, the same words as in 🐞). A hidden failure is the error's kind
  and its code, never its text: a `FormatException` quotes the answer it could not read.
- **A new sheet or page** needs a line in `Screen` and `routeSettings: Screen.….route` (a page: `settings:`), or its
  frames count for the screen below. Dialogs, and the pin and plan cards on the map, count for what is under them.
- **A new `catch` that carries on** calls `reportQuiet('area: what did not work', e, st)` in place of `debugPrint`.
- **A new API path** needs its words in `_routeWords` (`debug_log.dart`), or it shows as `•`.
- **Not timed:** the entries without a screen (`trackerBoot`, `tripCommand`), and map tiles (their address says where
  you look).
- **How much:** `tracesSampleRate` is 1, all of it. The free plan takes 5 million spans and 5 000 errors a month
  (checked 25 Dec 2026); Settings → Stats & Usage shows where you are. Too many: lower the rate, not the filters.
- Debug builds are slow by nature: pick `environment:release` before comparing numbers.
- The two frame counts differ on fast phones: Sentry's own, on `ui.load`, calls a frame slow against the phone's own
  refresh rate (8 ms at 120 Hz) and counts the building only.

## 14. Lag: the app or the phone?

🐞 → **Lag** (dev builds, also the ones on Play's test track). Use the app until it stutters, then look: each stutter is
one entry, **APP is slow** (red, ours to fix), **PHONE is slow** (orange) or **DRAWING is slow** (purple), e.g.
`Map · 14 of 90 frames late · worst 84 ms · mostly drawing · phone speed 38%`.

- **How it decides** (`lib/core/perf/lag_check.dart`): when frames come late, it times the same bit of arithmetic every
  time, away from the app's own thread. 100 % is an ordinary phone (2.4 GHz). A late frame that such a phone would have
  drawn in time (16.7 ms) is the phone's, any other the app's; the majority names the stutter.
- **mostly …**: *building widgets* and *other work on the app thread* are Dart code; *drawing* is the graphics side
  (many shadows, big pictures, the map).
- **Phone speed now**, on top: low while the phone is weak, hot, busy with other apps or saving power. ↻ measures again.
- Fewer than 3 late frames, none over 100 ms, are not listed. A slow answer from the server is not lag: see **HTTP**.
- A debug build (`flutter run`) is slower than a real one: judge on a release or profile build.
- **DRAWING is slow**: `ponytail:` only the processor is timed, not the graphics chip, so on a phone with a good processor
  this is either the app drawing too much or weak graphics (the emulator always). Compare with another phone.

Nothing leaves the phone, and a build without the console has none of this.

## Files

`tool/vm_stack.dart` (stack and 🐞 errors over the VM service), `lib/core/debug/debug_log.dart` (the 🐞 lists,
`hookErrors`), `android/app/src/main/kotlin/app/findme/findme/MainActivity.kt` (one engine per process),
`lib/features/tracker/data/geolocator_source.dart` (GPS settings, the notification), `lib/core/crash/crash_reports.dart`
(Sentry, `scrub`, `scrubSpan`, labels), `lib/core/crash/quiet_failures.dart`, `lib/core/perf/` (`ScreenWatch`,
`ApiTiming`), `lib/crash_labels.dart`.
