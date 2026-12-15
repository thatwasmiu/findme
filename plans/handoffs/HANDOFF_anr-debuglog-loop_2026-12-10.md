# Find Me Dev ANR: DebugLog error feedback loop found and fixed (uncommitted); original build error still unknown

**Date:** 2026-12-10
**Status:** IN PROGRESS
**Bead(s):** none (no `bd` on this machine)
**Epic:** none
**Chain:** `standalone-3e10d9ba` seq `1`
**Parent:** `none — first in chain`
**Prior chain:** none — first in chain

---

## Related Handoffs

- `HANDOFF_findme-flutter-app_2026-11-03.md` — original app build-out, separate work stream
- `HANDOFF_findme-tracker_review-fixes_2026-11-04.md` — tracker review fixes, separate work stream
- `HANDOFF_findme-tracker_device-fixes_2026-11-06.md` — tracker device fixes, separate work stream

None of these is a parent: this session started from a question about MQTT pass renewal and ended on a new bug.

## Reference Documents

- `D:\daste\CLAUDE.md` — layout of the three worktrees (`tracking/`, `findme/`, `lookback/`) and how they fit together
- `D:\daste\findme\CLAUDE.md` — Flutter commands, architecture, conventions (Vietnamese UI, never log tokens/coordinates)
- `D:\daste\tracking\CLAUDE.md` — deploy commands (`docker compose run --rm dev npm run deploy`), broker notes
- `D:\daste\tracking\docs\HANDOFF.md` — §1 table of what is deployed / not deployed (source of the deploy-order answer)
- `D:\daste\tracking\docs\guide\23-live-mqtt.md` and `25-launch-caps.md` §7 — broker rebuild steps

## The Goal

The user (owner of Find Me) reported: "findme crash trong khi dùng -> bật lại màn đen -> không có cách nào để tắt định vị"
(the app crashes while in use, reopening shows a black screen, and there is no way to turn location off). The goal is
to find the root cause of the freeze, fix it so the dev build cannot lock itself up, find the original build error
that triggered it, and (separately) make sure a stuck app can never leave the user unable to stop location tracking.
Earlier in the same session the user also asked about MQTT pass renewal, merged/pushed all three repos and asked how
to deploy travel-heatmap; those are done and recorded below for context.

## Where We Are

- **Root cause of the freeze is proven** (Dart stack captured from the hung app on the phone): an infinite
  error feedback loop in `DebugLog` (`lib/core/debug/debug_log.dart`), dev flavor only.
  - Chain: something reports a Flutter error during a build → `DebugLog.hookErrors` → `DebugLog.add` →
    `notifyListeners()` → the 🐞 badge's `ListenableBuilder` (`lib/core/debug/debug_console.dart:85`) calls
    `markNeedsBuild()` mid-build → Flutter throws `setState() or markNeedsBuild() called during build` →
    `ChangeNotifier.notifyListeners` catches it and calls `FlutterError.reportError` → `hookErrors` → `add` → … forever.
  - Each round builds strings (`_interpolate` was the top frame), so CPU 100% and memory grows without bound.
- **It is not a crash, it is an ANR.** Screenshot 1 (17:40) showed "Find Me Dev isn't responding" while the
  🔗 "Chia sẻ vị trí" sheet was open and a trip "Chuyến đi 10/12 17:39 · Đang đi" was running. Screenshot 2 (17:46)
  showed the black Android 12 splash with the Hachiware icon: the same hung process, re-attached.
- **Why the whole app freezes:** Flutter 3.47.9 runs Dart on Android's platform main thread (merged threads since
  3.29), so a Dart loop blocks input dispatch → Android ANR.
- **Why reopening shows a black splash:** `MainActivity.provideFlutterEngine` caches one engine (`findme.app`) for
  the life of the process; a new Activity re-attaches to the same stuck engine, so no frame is ever drawn.
- **Why location can't be stopped:** the only off switch is in the stuck UI; geolocator's
  `GeolocatorLocationService` returns `START_STICKY` (geolocator_android 5.2.1), so the foreground notification
  survives and Android restarts the service after a process death. Workaround given to user: Settings → Apps →
  Find Me Dev → Force stop (also: revoke location permission).
- **Fix written (uncommitted)** in `lib/core/debug/debug_log.dart`: `add()` now calls `_changed()` instead of
  `notifyListeners()`. `_changed()` coalesces into one `scheduleMicrotask` per burst and sets `_notifyQueued`
  during the notify, so entries added by listeners' own errors are stored but start no new round. Added
  `import 'dart:async';`.
- **Tests added (uncommitted)** in `test/core/debug/debug_log_test.dart`:
  - `testWidgets('an entry added during a build does not mark the 🐞 badge dirty mid-build')` — failed on old code
    with exactly `setState() or markNeedsBuild() called during build` (verified), passes now.
  - `test('an error from a listener is kept, not fed back into another notify')` — listener adds an `ErrorEntry`
    on every notify; expects `calls == 1` and `errors.length == 2`. Not run against old code on purpose (old code
    would recurse to a stack overflow and could hang the test runner).
- **Verification:** `flutter analyze` → "No issues found!"; `flutter test` → `+557: All tests passed!` (555 before,
  +2 new). `dart format` reformatted the test file only.
- **Not done:** the fixed build is NOT installed on the phone (user said "thôi dừng" / "để lúc khác" during the
  Gradle build; I killed the `flutter run` and `flutter attach` processes I had started, PIDs 20420 and 4652).
- **Unknown:** the ORIGINAL Flutter error that first fired during a build (the trigger). All 200 entries in the hung
  app's `DebugLog.errors` were copies of the loop error, so the first one had been pushed out (`DebugLog.max = 200`).
  With the fix installed, that original error will simply show in the 🐞 console instead of freezing the app.
- Phone app state at session end: a new process (started 18:06:45, pid 26721) was at 2:43 CPU minutes in state `R`
  — probably hung again on the old build. User was told to Force stop it.
- **Earlier work this session (done):**
  - findme: merged `origin/main` (1 commit, `7bf6ede`) into `findme` → `1051466`; analyze clean, 555 tests passed;
    pushed `findme`.
  - Pushed `tracking` and `lookback` branches as new remote branches (both already contained main).
  - Merged branches into local `main` in each main checkout (`C:\Users\DatNT4\Desktop\works\{travel-heatmap,findme,scrapbook-album}`)
    and pushed `main`: travel-heatmap `e8b5ae1..e35cd44`, findme `7bf6ede..1780a26`, scrapbook-album `5ae961c..c31dd49`.
  - In findme's main checkout, uncommitted `graphify-out/GRAPH_REPORT.md` + `graph.json` edits were stashed as
    `claude-graphify-main-pre-merge-20261210` (SHA `7744a9cb2f148550b54f2fd3a15454898afdf9b3`) and NOT re-applied.
    User was asked drop vs keep and never answered — still pending.
  - Answered: app and web DO renew the MQTT pass before expiry (details in Code Analysis).
  - Answered: deploy order for travel-heatmap (Look Back → broker on VPS → `npm run deploy` → app build), and
    that Shares items must be deleted at that deploy. User has not reported a deploy.
  - Answered (Vietnamese): Find Me still shares the current location — "Vị trí trực tiếp" over MQTT per friend,
    and on links only inside a running picked trip.

## What We Tried (Chronological)

1. **Question: does the build renew the MQTT token before expiry?** Grepped `mqtt-pass` across repos; read
   `live_sender.dart`, `live_policy.dart` `renewAfter`, broker `server.ts:50`, web `useLive.ts`. Result: yes, both
   clients publish a new pass on topic `pass` at ~1/3 of remaining life (≈5 min of 15); broker swaps it and moves the
   kick. Commits `cdc6595` (findme) and `e35cd44` (tracking). Works only once the broker with `e35cd44` is deployed.
2. **"merge main and push all"**: fetched all three; only findme was behind (1 commit). Merged, ran analyze + 555
   tests, pushed all three branches with `-u`.
3. **"merge local all three and push"**: interpreted as merge each branch into `main` in the main checkouts. Two
   were already equal to their branch; findme main had 1 extra merge commit and dirty graphify files blocking the
   merge → stashed with a unique tag, merged, confirmed code diff `main` vs `findme` (excluding graphify-out) empty,
   pushed `main` in all three. A graphify post-merge hook started a background rebuild
   (log `C:/Users/DatNT4/.cache/graphify-rebuild.log`).
4. **"how to deploy the new travel-heatmap"**: read `tracking/CLAUDE.md`, `docs/HANDOFF.md` §1, guide ch. 23/25.
   Gave the ordered plan; noted the HANDOFF row "Live pass renewal … Broker first".
5. **Bug report, first hypothesis (crash + cached headless engine):** read `main.dart`, `app.dart`,
   `MainActivity.kt`, `TripBridge.kt`, `BootReceiver.kt`. Found engine caching (`findme.app`, `findme.tracker`) and
   that Dart has no first-frame blockers. Confirmed geolocator `START_STICKY`. No device connected → asked for logs.
6. **Screenshots arrived** → reclassified as ANR, not crash. Checked Flutter version 3.47.9 (merged threads).
   Grepped `while (` loops in `lib/`; read the three loops in `tracker_controller.dart` (lines ~307, ~739, ~838):
   all `await`, none obviously the culprit. Did not guess a fix.
7. **USB connection failed**: Windows showed no Samsung/Android PnP device, adb listed nothing, phone showed no USB
   notification. Switched to Wireless debugging. First gave the Vietnamese menu path; user asked for English labels.
8. **Wireless pairing**: `adb connect 10.6.66.33:35863` failed (not paired; TCP reachable per `Test-NetConnection`).
   `adb mdns services` found nothing. User then gave pairing port 43785 + code → `adb pair` OK, `adb connect` OK,
   device `SM_A125F` (Galaxy A12, product a12nnxx).
9. **On-device evidence (read-only):** package `app.findme.mobile.dev`, pid 8092, started 17:29:09, CPU 32:20,
   state `R`; flags DEBUGGABLE; APK contains `kernel_blob.bin` (debug JIT build). ActivityManager: "ANR in
   app.findme.mobile.dev … Input dispatching timed out … Waited 10001ms for MotionEvent" at 17:39:56 / 17:40:08.
   Crash buffer only had an unrelated `crash_dump helper failed` line. `dumpsys meminfo`: TOTAL PSS 1,497,579 KB,
   TOTAL SWAP PSS 851,224 KB (Native Heap only ~10 MB → memory is the Dart heap).
10. **simpleperf on the main thread** (`simpleperf record --app … -t 8092 --duration 3 -g`): 13,058 samples, nearly
    all in stripped `libflutter.so` offsets (`+224b960`, `+2243c14`…) → GC-heavy, no Dart symbols. Useful only to
    conclude "allocating loop".
11. **flutter attach to the hung process failed**: the VM service URL line had rotated out of logcat; attach waited
    forever ("Waiting for a connection from Flutter on SM A125F…").
12. **Tried to force-stop + relaunch myself** (`am force-stop` + monkey launch) → **denied by the auto-mode
    classifier** as destructive. Asked the user to Force stop and reopen instead, with attach waiting.
13. **Attach caught the restarted app** (wsUri `ws://127.0.0.1:64652/…`) but lost it when the process changed again
    at 18:02:41; re-ran attach → `ws://127.0.0.1:64706/eQrZAbbT9yw=/ws`. Wrote `stack.dart` (pause → getStack →
    resume over VM service JSON-RPC with `dart:io` WebSocket) and tested it on the healthy app (normal build frames).
14. **User reproduced the hang ("Đã treo lại")** → `stack.dart` printed the repeating frames
    `notifyListeners (change_notifier.dart:437) → add (debug_log.dart:98) → <closure> (debug_log.dart:148) →
    reportError (assertions.dart:1193) → notifyListeners …`. Root cause found.
15. **`errs.dart` (VM `evaluate` in the debug_log library)**: first try used wrong fields (`what`/`detail` →
    NoSuchMethodError; real fields are `type`/`message`). Fixed: `errors.length = 200`, oldest entries =
    "FlutterError: setState() or markNeedsBuild() called during build. This ListenableBuilder widget cannot be
    marked as needing to b…". The trigger error had been evicted.
16. **TDD fix:** wrote the widget test, ran it alone on old code → failed with the exact phone error; implemented
    `_changed()` microtask coalescing + re-entry guard; full suite 557 passed, analyze clean.
17. **Tried to read the bottom of the deep stack** (`stacktail.dart`, limit 20000) to see which build fired the first
    error → connection refused: the app process had restarted again (18:06:45) and attach had lost it.
18. **Started `flutter run --flavor dev --dart-define-from-file=config/dev.json -d 10.6.66.33:35863 --machine`** to
    install the fix → user stopped it during Gradle ("thôi dừng", "để lúc khác"). Killed run + attach processes.

## Key Decisions

- **Fix in `DebugLog` (the shared point), not in the 🐞 widget or each caller.** Every error path (`hookErrors` for
  FlutterError and PlatformDispatcher, `tileFailed`, dio interceptor, `fix`, `mqtt`) goes through `add`; one guard
  there covers all. Rejected: wrapping the `ListenableBuilder` in a post-frame rebuild (fixes only the badge, leaves
  any other listener able to loop), and removing `hookErrors` (loses the console's main value).
- **Microtask, not `SchedulerBinding.addPostFrameCallback`.** Microtasks run after the synchronous frame completes,
  so the badge rebuild is never mid-build, and it needs no binding in plain unit tests. Also coalesces bursts
  (fixes every 5 s, tile failures) into one notify.
- **`_notifyQueued` cleared AFTER `notifyListeners()`**, not before: an error raised by a listener during the
  notify then adds an entry but cannot schedule another round. Clearing first would recreate the loop as an
  infinite microtask chain (still an ANR).
- **`clear()` still notifies synchronously**: it is only called from a user tap in the console, never mid-build.
- **No speculative fix before evidence.** After reading the tracker loops, I explicitly did not change them; the
  user's screenshots + device stack decided it. (systematic-debugging skill was followed.)
- **Did not force-stop the app myself** after the classifier denial; asked the user to do it on the phone.
- **Old-code run of the listener test skipped** deliberately (would recurse to stack overflow, could hang runner).
- **Merges:** used `origin/main` for branch merges; for findme main checkout, stashed dirty generated files with a
  unique tag rather than discarding them.

## Evidence & Data

### Hung process facts (phone `10.6.66.33:35863`, SM-A125F)

| Item | Value |
|---|---|
| Package | `app.findme.mobile.dev` (versionName 1.0.0, DEBUGGABLE, debug JIT: `kernel_blob.bin` 89,452,568 B) |
| Hung pid / start | 8092, STIME 17:29:09 |
| CPU time when sampled | 00:32:20, state `R` |
| ANR log | WindowManager 17:39:56 "Waited 10001ms for MotionEvent"; ActivityManager 17:40:08 "Input dispatching timed out" |
| Memory | TOTAL PSS 1,497,579 KB; TOTAL RSS 678,831 KB; TOTAL SWAP PSS 851,224 KB; Native Heap PSS 10,524 KB; Dalvik 404 KB |
| simpleperf | 13,058 samples / 3 s on tid 8092; top: libflutter.so[+224b960] 7.01%, [+224b950] 3.71%, libc pthread_getspecific 3.62% |
| Other threads | 1.raster 10,546 ticks (S), DartWorker 378 (S), Jit thread 221 |
| Later processes | 24838/24924 (started 18:02:41, healthy at first, then reproduced), 26721 (18:06:45, CPU 2:43 `R` at last check) |

### Dart stack of the hung main isolate (from `stack.dart`, abridged — pattern repeats)

```
#0 _interpolate (dart:core-patch/string_patch.dart:879)
#1 notifyListeners (package:flutter/src/foundation/change_notifier.dart:442)
#2 add (package:findme/core/debug/debug_log.dart:98)
#3 <anonymous closure> (package:findme/core/debug/debug_log.dart:148)
#4 reportError (package:flutter/src/foundation/assertions.dart:1193)
#5 notifyListeners (package:flutter/src/foundation/change_notifier.dart:437)
#6 add (package:findme/core/debug/debug_log.dart:98)
#7 <anonymous closure> (package:findme/core/debug/debug_log.dart:148)
... repeats ...
```

Line numbers refer to the OLD `debug_log.dart` (98 = `notifyListeners()` in `add`, 148 = the `FlutterError.onError`
closure in `hookErrors`). A second isolate `[flutter_map: cache] Tile & Size Monitor Writer` also exists; the script
threw `RangeError (end): … 0..96: 300` printing it (my script's substring, not an app bug).

### DebugLog contents in the hung app (`errs.dart` evaluate)

| Expression | Result |
|---|---|
| `DebugLog.instance.errors.length` | 200 (= `DebugLog.max`, full) |
| oldest 2–3 entries `type: message` | `FlutterError: setState() or markNeedsBuild() called during build. This ListenableBuilder widget cannot be marked as needing to b…` (all identical) |

### Healthy-app stack sample (baseline, same script)

`add (dart:_compact_hash) → Image._ (dart:ui/painting.dart:1980) → clone → updateRenderObject (widgets/basic.dart:6929) → …`
— a normal rebuild; proves the script works and the loop frames above are not normal.

### Test results

| Run | Result |
|---|---|
| findme after merging origin/main (`1051466`) | analyze clean; `+555: All tests passed!` |
| New widget test on OLD DebugLog | FAILED: `FlutterError: setState() or markNeedsBuild() called during build` |
| Full suite with fix | analyze "No issues found! (ran in 5.2s)"; `00:47 +557: All tests passed!` |

### Git pushes this session

| Repo | Ref | Range / result |
|---|---|---|
| travel-heatmap | `tracking` | new remote branch, upstream set |
| findme | `findme` | `249cc0c..1051466` |
| look-back | `lookback` | new remote branch, upstream set |
| travel-heatmap | `main` | `e8b5ae1..e35cd44` |
| findme | `main` | `7bf6ede..1780a26` |
| look-back | `main` | `5ae961c..c31dd49` |

### MQTT pass renewal facts (answer to first question)

| Piece | Value / location |
|---|---|
| Pass life | `PASS_SECONDS = 900` in `tracking/lambdas/src/mqttPass.ts` |
| App renewal time | `renewAfter()` `lib/features/tracker/domain/live_policy.dart:39`: `max(60 s, left/3)`, fallback 5 min |
| App renewal | `LiveSender` publishes new pass to topic `pass` (`passTopic`), retries later on null pass |
| Broker | `tracking/broker/src/server.ts:50`: same `sub` → replace pass, `kickAt(client, next.exp)`; otherwise ignored |
| Web | `tracking/web/src/useLive.ts`: `RENEW_RETRY_MS = 60_000`, `RENEW_REFUSED_MS = 3_000`, `RESYNC_MS = 60_000` |
| Fallback | broker hangs up within 3 s of a renewal → clients reconnect at each pass end instead |

### Device commands that worked (Git Bash; adb at `D:\Android\sdk\platform-tools\adb.exe`, not on PATH)

```bash
A="/d/Android/sdk/platform-tools/adb.exe -s 10.6.66.33:35863"
/d/Android/sdk/platform-tools/adb.exe pair 10.6.66.33:<pairing-port> <6-digit-code>   # from "Pair device with pairing code"
/d/Android/sdk/platform-tools/adb.exe connect 10.6.66.33:<debug-port>                  # top of Wireless debugging page
$A shell "ps -A -o PID,STIME,TIME,S,NAME | grep -i findme"        # TIME climbing + state R = hung loop
$A logcat -d -b main,system | grep -i -E "ANR in|Input dispatching"
$A shell dumpsys meminfo <pid> | grep -E "TOTAL PSS|TOTAL SWAP"
flutter attach -d 10.6.66.33:<debug-port> --app-id app.findme.mobile.dev --machine > attach.log   # only works if the VM service URL is still in logcat (i.e. process started recently)
dart stack.dart ws://127.0.0.1:<port>/<token>/ws                  # wsUri from attach.log
```

What did NOT work: `adb connect` before pairing (refused); `adb mdns services` (found nothing on this network);
USB (no PnP device at all); `flutter attach` to a process started long ago (URL rotated out of logcat);
`am force-stop` from me (classifier denied); `python` in Git Bash (hangs — Windows Store stub; use `dart` scripts).

### Deploy order given for travel-heatmap (from `tracking/docs/HANDOFF.md` §1)

| Step | What | Why |
|---|---|---|
| 1 | Look Back (`lookback` work, now on its `main`) | Find Me now sends `quota` tickets and grants with trip windows |
| 2 | Broker on VPS: `cd broker && docker compose up -d --build` | must accept renewals before clients send them; check `{"fn":"broker","listening":9001}` |
| 3 | AWS + web: `docker compose run --rm dev npm run deploy` or GitHub Actions `deploy.yml` from `main` | tests → web build → cdk deploy; **delete existing Shares items** at this deploy (owner decision 2026-11-30) |
| 4 | Find Me app build from findme `main` | per-friend setup, trips, renewal |

Checks: 🐞 → MQTT shows `pass renewed` every ~5 min and no `dropped after ~897 s`; 4th link → 409 `limit`;
new point items have `expiresAt`; Shares/Points TTL on `expiresAt`.

### "Còn chia sẻ vị trí hiện tại không?" answer

- Yes. Friends: switch "Vị trí trực tiếp" (`tracker_sheet.dart:178`, MQTT, independent of record/trips) + per-friend
  "Vị trí trực tiếp" in `friends_sheet.dart:99`, default ON per friend (`friend_models.dart` `live: m['live'] != false`).
- Links: current location only inside a running picked trip (`tracking/lambdas/src/public.ts:72`, `runningOf`).
- Per-friend setup and trips are not yet deployed server-side.

### Data files (scratchpad, may be cleared on reboot)

- `C:\Users\DatNT4\AppData\Local\Temp\claude\s\881945369544\scratchpad\stack.dart` — pause/getStack/resume over VM service; `dart stack.dart ws://127.0.0.1:PORT/TOKEN/ws`
- `C:\Users\DatNT4\AppData\Local\Temp\claude\s\881945369544\scratchpad\errs.dart` — evaluates `DebugLog.instance.errors` (newest edit prints the 12 oldest with time, type, message)
- `C:\Users\DatNT4\AppData\Local\Temp\claude\s\881945369544\scratchpad\stacktail.dart` — same as stack.dart with limit 20000, prints the bottom 60 frames (never ran successfully)
- `…\scratchpad\attach.log`, `attach2.log`, `attach3.log`, `run.log` — flutter attach / run machine logs
- Screenshots from the user: `C:\Users\DatNT4\AppData\Local\Temp\claude\3a68c006f829fd00\d5cb6e92-743e-4c7d-b5ab-9ee36c0010f8\images\1.png` (ANR dialog over share sheet) and `2.png` (black splash)

## Code Analysis

- `DebugLog` (`lib/core/debug/debug_log.dart`): global `ChangeNotifier` singleton `DebugLog.instance`; lists `http`,
  `errors`, `live`, `fixes`; `max = 200`, `maxFixes = 1000`; entries newest first; `ErrorEntry(type, message)` cuts
  message at 400 chars. `hookErrors()` chains `FlutterError.onError` and `PlatformDispatcher.instance.onError`.
  Only active when `debugConsoleEnabled` (`appFlavor == 'dev' || bool.fromEnvironment('DEBUG_CONSOLE')`) → prod
  Android builds are not affected; iOS CI test .ipa with `DEBUG_CONSOLE=true` IS affected until the fix ships.
- New code (exact):
  ```dart
  bool _notifyQueued = false;
  void _changed() {
    if (_notifyQueued) return;
    _notifyQueued = true;
    scheduleMicrotask(() {
      notifyListeners();
      _notifyQueued = false;
    });
  }
  ```
- Only Flutter listener of DebugLog found: `ListenableBuilder(listenable: DebugLog.instance, …)` around the 🐞 Badge
  (`isLabelVisible: DebugLog.instance.errors.isNotEmpty`) in `debug_console.dart:85`. The debug sheet itself may
  listen elsewhere (not checked in detail).
- `main()` (`lib/main.dart`): `if (debugConsoleEnabled) DebugLog.instance.hookErrors();` before `runApp`; headless
  entrypoints `trackerBoot` and `tripCommand` do not call `hookErrors`.
- `MainActivity.provideFlutterEngine`: destroys the boot engine `findme.tracker` if present, then returns cached
  `findme.app` or creates it (`TripBridge.attach`, `cache.put`). Engine outlives Activities by design (so swiping
  from Recents doesn't kill GPS) — which is also why a hung isolate stays hung across reopen.
- `TripBridge.startHeadless` runs a Dart entrypoint without UI and caches it as `findme.tracker`.
- `BootReceiver` starts `trackerBoot` after reboot if `flutter.findme.tracking` pref is true.
- geolocator_android 5.2.1 `GeolocatorLocationService.onStartCommand` returns `START_STICKY` (line 57).
- tracker loops read (no bug found): `_flushPending` `while (ops.isNotEmpty)` (~line 307), `idle()` `while (true)`
  (~739, test helper), upload `while (force || shouldUpload(...))` (~838); all await I/O.

## Files Changed

### Source code
- `findme/lib/core/debug/debug_log.dart` — `import 'dart:async'`; `add()` → `_changed()`; new `_notifyQueued` +
  `_changed()` with doc comment explaining mid-build entries and the listener-error loop. **Uncommitted.**

### Tests
- `findme/test/core/debug/debug_log_test.dart` — two new tests (mid-build add; listener error not fed back).
  **Uncommitted.**

### Data & results
- Scratchpad scripts and logs listed under Evidence (not in repo).

### Config / git (no file edits)
- Branches pushed and `main` merged/pushed in all three repos (see table).
- Stash `claude-graphify-main-pre-merge-20261210` in findme's main checkout (shared stash stack).

## User Feedback & Preferences

- Writes in Vietnamese for bug reports; answer in Vietnamese for those. Asked for **English UI labels** when
  navigating phone settings ("where in english interface") — the phone runs in English.
- "merge main and push all" / "merge local all three and push" — wants git chores done fully, across all three repos,
  without step-by-step confirmation.
- "how to deploy the new travel-heatmap" — owner runs deploys; wants the ordered steps, not for me to run them.
- Bug report phrasing: "crash … màn đen … không có cách nào để tắt định vị" — the inability to stop location is a
  first-class complaint, not a side note.
- Sent screenshots instead of logs; could not get USB working ("không thấy thông báo USB") → wireless debugging works.
- Sent pairing info in pieces (connect address, then code, then pairing port) — ask for all three fields at once,
  explicitly naming which port is which.
- Reproduced the hang on request ("Đã treo lại") — willing to help reproduce on device.
- Chose "Install on phone" over "Commit first", then stopped mid-build: "thôi dừng", "để lúc khác" — do not resume
  the install unprompted; wait for them.
- Never answered whether to drop the graphify stash.
- Caveman + ponytail modes active: terse replies, smallest root-cause fix.

## Where We're Going

1. **Commit the DebugLog fix** in `D:\daste\findme` (branch `findme`): `fix(debug): DebugLog notifies in a microtask,
   so a build error can't loop` + attribution line. Update `docs/HANDOFF.md` in the same commit (CLAUDE.md rule):
   note the ANR, the fix, and that the original build error is unknown. Push only if the user asks.
2. **When the user is ready**, reconnect the phone (Wireless debugging; pairing again likely needed — ports change),
   then `flutter run --flavor dev --dart-define-from-file=config/dev.json -d <ip:port>` from `D:\daste\findme`.
3. **Reproduce** (running trip + open 🔗 Chia sẻ + whatever the user tapped) and open 🐞 → errors tab; or run
   `errs.dart` against the run's wsUri. That shows the ORIGINAL build-time FlutterError. Fix it (likely in
   `lib/features/shares/presentation/shares_sheet.dart` or something it renders — unconfirmed).
4. **Location kill switch when the UI is stuck** (separate task): options to evaluate — a "Dừng" action on the
   foreground notification, or a Quick Settings tile path that works without the UI engine. Needs design with user.
5. Ask again about the graphify stash (`7744a9c…`): drop or keep.
6. travel-heatmap deploy remains owner-run in the documented order; update `tracking/docs/HANDOFF.md` when they
   report it.

## Risks & Blockers

- The trigger error is still in the code: until the fix is installed, the dev build on the phone will keep freezing
  in the same flow. Prod flavor is unaffected (no hookErrors), but a real build error there would show a grey box.
- Wireless debugging pairing expires / ports change per session; the PC and phone must be on the same network
  (phone 10.6.66.33, PC 10.6.66.101).
- Auto-mode classifier blocks `am force-stop` on the user's phone — ask the user to do it.
- My background `flutter attach` processes were killed; the earlier ones used `timeout 1200/1800` and may already be
  gone. Gradle daemon from the aborted build may still be running (harmless).
- The second new test was never run against the old code (by design); it guards the re-entry path by reasoning +
  passing on new code.

## Open Questions

- What Flutter error first fired during a build in the share-sheet flow? (Unknown; evicted from the 200-entry log.)
- Did the user tap something specific (e.g., "Tạo link", a trip checkbox, "1 ngày") right before the freeze?
- Should the location notification get a stop action, or is Force stop acceptable for now?
- Drop or keep stash `claude-graphify-main-pre-merge-20261210`?
- Has the travel-heatmap broker with `e35cd44` been deployed yet?

## Quick Start for Next Session

```bash
# Reference docs
cat D:/daste/CLAUDE.md D:/daste/findme/CLAUDE.md

# Key files to read first
D:/daste/findme/lib/core/debug/debug_log.dart        # the fix (_changed, _notifyQueued)
D:/daste/findme/test/core/debug/debug_log_test.dart  # two new tests at the end
D:/daste/findme/lib/core/debug/debug_console.dart    # 🐞 ListenableBuilder (line ~85)
D:/daste/findme/lib/features/shares/presentation/shares_sheet.dart  # where the freeze happened
D:/daste/findme/android/app/src/main/kotlin/app/findme/findme/MainActivity.kt  # cached engine

# Evidence
C:/Users/DatNT4/AppData/Local/Temp/claude/s/881945369544/scratchpad/stack.dart
C:/Users/DatNT4/AppData/Local/Temp/claude/s/881945369544/scratchpad/errs.dart

# Verify current state
cd D:/daste/findme && git status -s && flutter analyze && flutter test   # expect +557

# Next action
Commit the DebugLog fix (with docs/HANDOFF.md note) on branch findme, then — when the user says so —
install the dev build on the phone and read the original build error from the 🐞 console.
```
