# Handoff: Find Me mobile (Flutter)

Written 2026-11-03, tracker added 2026-11-04. Read `CLAUDE.md` first; this file is only the current state.

## Where things stand

- **More accurate location: a switch** (2026-12-31, branch `claude/more-accurate`; chapter 15 "More accurate location"). Off by
  default, Android only, in the 📍 sheet. Android's activity detection, the step sensor and the air pressure sensor hold the
  spot while you stand, take a lift or stairs, or walk about upstairs. New permission: physical activity, so Play Console may
  ask for the Health apps declaration (play-store-location.md §4b). `play-services-location` is now named in
  `build.gradle.kts`; geolocator already brought it. **Not yet seen** on a phone: everything, above all whether Android says
  "still" with the phone in the hand, and what the numbers in 🐞 GPS read in a lift.
- **Stores on the map** (2026-12-31, branch `claude/map-stores`; guide 30, spec and plan in travel-heatmap
  `2026-12-31-map-stores`): places the admin puts on the map at `/admin`; a tap shows a card, **Mở** opens the store's web
  page inside the app. Needs the server's chapter 36 deployed; without it nothing shows. **Not yet seen** on a phone: sound
  and touch in a game, back inside a page, a page asking for location, camera or microphone, no signal then Thử lại, open in
  browser, a link to a PDF, ✕ while sound plays. On iPhone a page that wants the location makes WebKit ask the person; the plugin can't refuse for them. Next, as
  its own project: the shogi play house. Before a real shop or paid game: Apple's and Google's payment rules.
- **A friend's "Chia sẻ" is its own sheet** (2026-12-30), no longer a long list of checkboxes inside their card: live
  location, photos and bag on top, then the 3 newest trips with their dates and "Xem thêm" for the rest (`_FriendSetup` in `friends_sheet.dart`; `MenuSwitch`
  in `menu_row.dart` is the shared on/off row).
- **A call no longer takes the whole screen** (2026-12-30): a panel at the left edge (`CallPanel`), foldable to a gold tab
  (`CallLayer`; guide 29). Checked in tests and rendered pictures only, **not in a real call**.
- **🐞 Lag: the app or the phone?** (2026-12-30): a new tab in the console names each stutter as the app's or the phone's
  (guide 21 §14). **Not yet tried** on a real phone: an ordinary one should read about 100 %.
- **"Ghi lại vị trí" and "Bắt đầu chuyến đi" again on return** (2026-12-30): both names show for 4 s each time the app
  comes back from the background, unless you are recording or on a trip.
- **Replay a trip** (2026-12-30, branch `claude/smaller-markers`): **Phát lại** in a trip's sheet, and on a friend's row for
  the trips they share with you (guide 08). No server change: the web's share page already replays the trip it shows.
- **A ⚑ button adds a plan stop** (2026-12-30, branch `claude/smaller-markers`), above ⌖ bottom left; press and hold on
  the map is gone. The stop starts in the middle of the map; a tap on the map moves it, keeping what you typed. App only.
- **The ⌖ button always goes to you** (2026-12-30, branch `claude/smaller-markers`). A second tap for the same spot did
  nothing after you had moved the map; the same for the top bar's chip, diary rows, plan stops and notes (`FlyTo`). App
  only.
- **Photo bubbles and plan flags shrink as you zoom out** (2026-12-30, branch `claude/smaller-markers`). Whole from zoom 15 in;
  from 11 out photos are 35 % and flags 60 %, even in between (`markerScale`). Far out a bubble hides its count, 💗 and
  ▶. The area to tap stays whole. App only, the web keeps one size. **Not yet
  seen** on a phone.
- **The mascot is called Ferr** (2026-12-30, was Furr; both repos). Texts, comments and docs only: code names, file names
  and the saved `furr` stay, because phones and look files hold it.
- **The map froze after a while in the background** (2026-12-29; chapter 15, `MainActivity.kt`). Android destroys the hidden
  screen but our engine lives on, and Flutter then came back without `onShow`: MapLibre slept on and showed its last picture,
  and friends, pins and the trail stopped refreshing. `MainActivity` no longer tells Dart "detached". Android only. Reproduced
  and fixed on the emulator (leave with Back, open again, drag). **Not yet seen** on a phone after a long time away.
- **Plan overview** (2026-12-29, branch `claude/plan-overview`; chapter 24). A plan's sheet has one button that shows all
  its stops on the map at once. App only. Put off by the owner: joining trips and plans in one list, with stops on the
  running trip.
- **Who sees new trips, and a smaller trip panel** (2026-12-29, branch `claude/new-trips-switch`, on top of
  `claude/live-while-using`; chapter 19). **Cả chuyến đi mới** sits on each link and friend instead of in the form for a new
  trip; what was ticked before stays ticked. An expired link no longer makes the phone forget the others. The running
  trip's numbers on the map are one line until tapped. The red ⏺ is always on the map and works without live (the trail
  goes to `/ingest`, nothing to MQTT); 📍 off no longer stops recording. App only. **Not yet seen** on a phone: a trip
  running, and recording alone for a while with the screen off.
- **Kho kiểu downloads in dev builds** (2026-12-30). Every "Tải về" said "Couldn't download this style": the 🐞 console's
  HTTP log tried to write the download's stream as JSON, and its error failed the request. The offline map file downloads
  the same way. Only builds with the console (dev, CI's `.ipa`) had it. App only. **Not yet seen** on a phone.
- **Live position with "While using the app"** (2026-12-29, branch `claude/live-while-using`, on top of
  `claude/looks-gallery`; chapter 15 "Which permission for what"). Live alone asks once and never for "Always"; recording
  and trips still need it. App only. **Not yet seen** on a phone: live with the screen off for an hour, a restart with
  live on (nothing until the app is opened, no crash), and all of it on an iPhone.
- **Kho kiểu for every look, a calmer 👤, level boards** (2026-12-29, branch `claude/looks-gallery`, with travel-heatmap's
  branch of the same name; chapter 05). 👤 is one rounded card per category; a row shows a little picture of what is picked
  and opens its choices in a sheet of its own (`openSetting`). Kho kiểu moved to the top and installs any look: map styles
  from `/packs/`, look files from `/looks/`. Buttons, tiles and badges still lean; panels, sheets and dialogs are level with
  round corners in the whole app (`panelShape`, `sheetShape`). Every template was imported with the app's own code on a
  computer. 🗂️ got the same: a row per trip or plan, everything else in the sheet a tap opens, and making a trip in a sheet
  of its own (chapters 19 and 24). Seen on the emulator: 🗂️ and its sheets. **Not yet seen**: a trip running in the
  new list, a plan with stops, the other screens' panels, and the sounds playing in the templates page. The page needs travel-heatmap's branch on main (the Styles deploy workflow).
- **GPS stopped: the real reason** (2026-12-29, branch `claude/gps-start`; chapter 15 "When location is switched off").
  With the phone's location off the app said "Always" was missing. Now it names what is missing, with a button to that
  settings page, and GPS and live start again by themselves once location is on. App only. **Not yet seen** on a phone:
  location off and on from the quick settings with the app open, and with another app open.
- **Looks of your own** (2026-12-29, branch `claude/import-looks`; chapter 05). 👤 → Nhân vật (three new characters beside Ferr, or
  your own picture), Hình đánh dấu (stops, new pin, notes), a print of your own under Kiểu đường đi, Màu ứng dụng (a colour
  file; one that makes words hard to read is refused), Âm thanh (nearby and calls, Android), Toàn bộ giao diện (one file with
  the whole look) and a button back to the default. Kept on the phone and seen only there. `Palette`'s colours are getters
  now, so widgets that use them can't be `const`. No new package. The untouched app is as fast as before on a computer and
  about 0.4 MB larger. **Not yet seen** on a phone: everything, above all the sounds (nearby with the app closed, silent mode,
  Do Not Disturb), a call's own ring (calls are still hidden), sharing the look file, and the widget with a character of
  your own.
- **Map pictures** (2026-12-29, branch `claude/map-pictures`; chapter 05). 👤 → Hình trên bản đồ:
  round badges as before, or one of three drawn sets (Phố nhỏ, Phố cổ, Làng mèo) with houses, a hospital of its own and
  the other places as little buildings. Kept on the phone, seen only there. The sets come from
  `tool/map/picture_sets.py`. A set can also be imported from a file made by `tool/map/make_picture_pack.py`. **Not yet seen** on a phone: how smooth a crowded quarter stays at zoom 17 and 18, and how
  many buildings the real map file marks as 20 m or taller.
- **Ferr's outfits and trail styles** (2026-12-29, branch `claude/map-pictures`; chapter 05). 👤 has two new rows:
  Trang phục của Ferr (5 outfits) and Kiểu đường đi (shoe prints, arrows, stars, flowers, a line). Kept on the phone and
  seen only there: friends, links and the website still show plain Ferr and paws (the server would have to carry the
  choice). A profile picture still replaces Ferr on the map; the outfit then shows in the top bar and the widget.
  The pictures come from `tool/furr/outfits.py`. **Not yet seen** on a phone: the widget changing right after a pick.
- **Voice calls** (2026-12-28, branch `claude/voice-calls`; chapter 29, server: travel-heatmap chapter 35). Friends call each
  other; someone with a share link calls its owner (never the other way, the owner's words). Hidden until the server says
  `calls: true`. New package `flutter_webrtc`; new permissions for the microphone and its foreground service, so Play Console
  asks for a declaration (play-store-location.md §4a). The Dart call code was run for real on Linux against the server's own
  code, broker and relay: friend to friend, from the built share page, over TCP, with the relay restarted mid-call. **Not tried on a phone**:
  ringing with the app closed or locked, the call notification, earpiece and speaker, Bluetooth. iPhone: never built; no
  ringing when closed.
- **Impossible GPS jumps are held** (2026-12-26, branch `claude/gps-jumps`; chapter 15). `DriftGuard` let anything over
  300 m through; now a jump out of reach waits until the next fixes confirm it or are back. 🐞 GPS shows how far off a
  held fix was. Made-up recordings only; **not yet seen** on a phone.
- **Pin photos go up in the background** (2026-12-26, branch `claude/background-upload`; chapter 16 "Photos go
  up in the background"). The 📷 card closes as soon as the phone has the photo; the map shows it at once with a ring that
  fills up. A lost connection, a closed app or a restart only delays it: it goes on from the byte Look Back has. Android:
  `UploadWorker` (WorkManager, already in the app through home_widget) sends without the app; no new permission, no
  notification, nothing for Play Console. iPhone: only while the app is open, and again at the next start. The full
  original goes, as before. No server change. CI built the Android app.
  **Not yet seen** on a phone: the list at the end of chapter 16, above all swiping the app away in the middle.
- **No trail where you never walked** (2026-12-26, branch `claude/trail-drift`; chapter 15). A loop of
  paws near tall buildings came from the phone's own fixes. `DriftGuard` holds a step that the GPS's measured speed does
  not account for, and a phone lying still now holds good-rated fixes too; the marker, pins and check-ins follow
  (`heldSpotProvider`). 🐞 GPS shows speed and `held`. Tested on made-up recordings and one real list without speeds;
  **not yet seen** on a phone: standing between towers the speed should read near 0 (else hold by the motion sensor). Trails already stored keep their loops.
- **Google sign-in is never silent** (2026-12-26, branch `claude/google-message`; chapter 04). The Google button did
  nothing when no account came back: on the owner's phone, build 10081 from Play. Now the sign-in form and Mật khẩu say it
  did not finish, and `[16] Account reauth failed` goes to Sentry. App only. The likely cause is not in the code and is
  **owed by the owner:** Play's app signing SHA-1 in Firebase. **Not yet seen** on a phone.
- **Set or change your password** (2026-12-25, merged to main the same day; chapter 04 "Setting or
  changing your password"). 👤 → Mật khẩu: a Google account sets a first password and can then sign in with its email too;
  anyone with a password changes it with the current one; or a link by email. Firebase and Cognito. App only, no server
  change; the web has no such page yet. Tried against Firebase's local emulator, which does not check how recent the
  sign-in is. **Not yet seen** on a phone: set one more than 5 minutes after a Google sign-in (the picker should open), then
  sign out and in with the email.
- **Slow screens and hidden failures in Sentry** (2026-12-25, merged to main the same day; chapter 21
  §13). With `SENTRY_DSN`: slow and frozen frames per screen (`ScreenWatch`), app start and screen opening times, server
  calls (`ApiTiming`), failures the app swallows (`reportQuiet`, once a day each), and the labels `tracking`, `map_style`,
  `offline_map`. Spans have their own filter (`scrubSpan`, a list of allowed attributes). `main` uses Sentry's Flutter
  binding when the key is set; the headless entries time nothing. Without the key nothing changes. **Not yet seen** on a
  phone: open each sheet once, then look at Explore → Traces. **Owed by the owner:** the Data safety form (Crash logs,
  Diagnostics: `play-store-location.md` §6) and the privacy page (web repo), which do not mention Sentry yet.
- **Faster queue and map screen** (2026-12-25, on main; chapters 08, 15). The offline queue remembers how
  many fixes it holds instead of reading the whole file about three times per GPS fix, and sending a batch no longer
  parses the fixes that stay. Dragging the trail sheet moves only the round buttons above it, and a replay frame draws
  only the walker's layer again, not the whole screen. App only, nothing looks different. **Not yet seen** on a phone.
- **Notification icon** (2026-12-25, merged to main the same day; chapter 22). Ferr's face in one colour
  (`ic_notify.xml`) on every notification, navy behind it in the shade. Before: a plain dot (`ic_trip`, still the Quick
  Settings tile's) for reminders, trips and friends nearby, and the app icon as a blob for the location one. Android only.
  **Not yet seen** on a phone.
- **Bugs fixed: sign-out, trips, open sheets, midnight** (2026-12-24, merged to main 2026-12-25; chapters
  04, 06, 15, 19). Found by reading the code, each with a test that failed before its fix. App only, no server change;
  the web's half (login renewal, midnight, trip from the map) is on travel-heatmap's main, waiting for a web deploy.
  **Not yet seen** on a phone.
  - Sign-out: GPS and the running trip stop at once, the rest finishes behind the form or at the next start
    (`findme.leaving`); the next sign-in waits for it; a renewal still on its way no longer brings the login back.
  - Trips: GPS starts before the server answers; starts and ends go through one queue, so phone and server agree after a
    lost answer, an offline start or a reinstall. No presets in the 📍 sheet while a trip runs (its end cannot move).
  - Sheets closed or switched too early: account deletion, avatar, bag pictures, new and deleted pins, a trip's album and
    the reply box now finish what was asked, for the right person.
  - "Hôm nay" left open overnight becomes the new day; "Tạo từ hành trình đang xem" reaches now, not when it was picked.
  - Every request gives up after 15 s without a connection or 60 s without an answer (`appDio`).
  - Open: replying to a link's note fails on a phone that never had an upload token (`reply_sender.dart` only reads the
    saved one; `CheckinPoint` asks for one).
  - Check on two phones or a slow network: sign out in flight mode, close the app, open it: the sign-in form. Start a trip
    in flight mode, turn it off, end: 🗂️ shows it ended.
- **Clearer menu** (2026-12-24, branch `claude/menu-redesign`; chapters 03, 04, 06). Top bar: Ferr with
  "12 phút trước" under the name, a big gold Chia sẻ, three wide tiles for the pages, and the days in one track that
  also shows picked dates. Words are upright and never cut (checked at 320 px with 1.5× text). Tài khoản: rows that say
  how each setting is set and unfold one at a time (`menu_row.dart`), and the page scrolls: before, with the offline
  map and check-ins on, Xoá tài khoản ran off the bottom of a 360 × 760 phone. **Not yet seen** on a phone.
- **Trip speed and distance** (2026-12-24, branch `claude/trip-status`; chapter 19 "Speed and
  distance"). A panel under the top bar while a trip runs (speed now, distance, time, average on the move, top), the
  totals once when it ends, and **Thống kê** on finished trips in the trips list (one `GET /track` for the trip's
  window). Counted on the phone in `TripMeter`, kept in `findme.tripMeter`; no server change, nothing new is sent.
  **Not yet seen** on a phone: check the speed against a vehicle's on a real ride.
- **Three live (MQTT) gaps closed** (2026-12-24, branch `feat/one-phone`; chapter 20 §3, §5). (1) GPS
  dying (location off) stops live and clears the position instead of repeating it as "now"; `recover()` starts GPS and
  live again when location is back. (2) A ping unanswered for 20 s counts as a drop (`disconnectOnNoResponsePeriod`).
  (3) `/mqtt-pass` 401 (`TokenRefused`) gets a new ingest token, also with live only. App only, no server change.
  **Not yet seen** on a phone: with live on, switch Wi-Fi to mobile data, then turn location off and on.
- **Update prompt from Google Play** (2026-12-24, branch `claude/update-prompt`; chapter 28). New
  package `in_app_update` (Play's in-app updates). At start, and on coming back to the front at most every 6 h, the
  app asks Play; a newer build opens Play's own "Update available" box (flexible: downloads in the background), then
  a "Restart / Khởi động lại" bar installs it. Only full-screen allowed: Play's full-screen page. "No thanks" keeps
  that build quiet 2 days (`findme.updateDeclined`). Does nothing on a copy Play did not install, or on iPhone. Not
  tried on a phone yet; first needs a Play-installed build that has this code, then a newer Play build.
- **Photos go to Look Back as they are** (2026-12-23, local branch `claude/server-photos`, not pushed; chapter 16
  "Photos go as the phone has them"; Look Back branch `claude/findme-originals`). The phone no longer makes a photo's
  thumb, display or blur: `client_files.dart`, its tests and `flutter_image_compress` are gone, uploads carry no
  `clientFiles` flag and nothing is sent after the last chunk. Look Back's worker does all of it; the picture shows
  `processing` for a few seconds. `.heic` / `.heif` now go as `image/heic` / `image/heif` (Look Back must be deployed
  with its branch first, or those answer "type"). Still made on the phone: the avatar's square crop and the album's
  map pictures. Older app builds keep working: Look Back still takes their client files.
- **Hold rough fixes while still** (2026-12-23, branch `claude/hold-when-still`; chapter 15). Android only:
  `StillDetector.kt` (accelerometer, channel `findme/motion`) tells `GeolocatorSource` whether the phone has lain
  still since the last GPS fix; a fix rougher than 25 m then goes out as that GPS spot (`holdWhenStill`). Not tried on
  a phone yet: the 0.5 m/s² threshold may need tuning (a smooth car ride read as still would freeze the trail).
- **Nearby buzz and together moments** (2026-12-23, local branch `claude/nearby-together`, not pushed; chapter 27;
  travel-heatmap branch `claude/together`, chapter 32). 👥 → "Báo khi ở gần" per friend who shares live: while your
  Live is on, `LiveSender` also subscribes to their `live/<id>` (`WatchLink`, `FriendWatch`), `NearbyRule` buzzes once
  within 500 m (again only after 1 km apart and 3 h), shown by `NearbyBridge.kt` on channel `nearby`. 🐾 Đi cùng on a
  card: `POST /friends/{id}/together`; both tapping within 30 min keeps a moment, the card shows the count. 768 tests
  pass. Needs the server deploy for together (nearby needs nothing new on the server). Not tried on a phone.
- **Play signing key workflow** (2026-12-26, branch `claude/play-signing`; chapter 26, step 6). `play-signing.yml`, by hand:
  calls `thatwasmiu/ci-cd-template`, which reads the SHA-1 Play signs with and adds it to Firebase if it is missing.
  **Never run yet.** Owed by the owner first: the role from that repository's README,
  the variable `FIREBASE_PROJECT_ID`, and travel-heatmap's `ignore_changes` on the keys (its branch of the same name).
- **Play release workflow** (2026-12-23, local branch `claude/play-release`, not pushed; chapters 12, 26). The signed
  AAB and Play upload moved out of CI into `.github/workflows/play.yml`, started by hand or by a `v*` tag (tag names
  the version). Version code `10000 + run number × 10 + attempt` (above 2081, the first hand upload). Without
  `PLAY_RELEASE_STATUS`, a refused upload is retried as a draft, for while Play calls the app a draft. CI: pushes run
  only on `main` and `spike/`, newer runs cancel older ones, and iOS on `main` only when a merge changes `ios/`,
  `pubspec.*` or `ci.yml`. Not run yet.
- **Firebase sign-in** (2026-12-24, merged to main 2026-12-24; travel-heatmap chapter 33, same branch name).
  Off unless `FIREBASE_AUTH_KEY` is set; then password reset, and Google on Android with `GOOGLE_CLIENT_ID`
  (`google_sign_in`). Guide 04. Tested only against fakes: never with real Firebase, nor on a phone. Set the keys only
  once the server is switched. GitHub, Facebook and Discord (`SOCIAL_LOGINS`, `flutter_web_auth_2`) and Google on
  the iPhone (`GOOGLE_IOS_CLIENT_ID`) are in too, also only against fakes. The link back into the app was never tried on a
  phone. Open: Sign in with Apple before an App Store release.
- **One phone per account** (2026-12-23, merged to main 2026-12-24). Part 1 of the Firebase sign-in
  design (travel-heatmap `docs/superpowers/specs/2026-12-22-firebase-auth-one-phone-design.md`, its branch
  `feat/one-phone`). Signing in on a second phone needs an emailed code; the old phone stops recording, signs out and
  says why. Guide 04. **The server must be deployed before this app is installed**: without `POST /me/phone` nobody
  can sign in. The iPhone part (`AppDelegate.swift` `notice`) is compiled only by the iOS CI job. Owed, on two phones:
  1. A signed in and recording. Sign in on B: the card shows, A keeps recording. Send the code, enter it: map opens.
  2. Move with A, app in the background: at its next upload it shows the notice, stops and is signed out.
  3. The web stays signed in. Sign out and in on B: no code. Sign in on A: a code.
  4. `/admin` → Gỡ điện thoại: B stops, A signs in without a code.
- **Play internal testing from CI** (2026-12-23, local branch `claude/play-internal`, not pushed; chapter 26).
  `build.gradle.kts` signs release builds with the upload key from `ANDROID_UPLOAD_*` variables or
  `android/key.properties`, else the debug key as before. CI's new job "Signed AAB to Play internal testing" (after
  the Android job, on `main` or by hand; since moved to Play release, above) builds `flutter build appbundle --flavor dev --release` with version code
  `run number × 10 + attempt`, keeps `app-dev-release-aab`, and uploads it to the internal track of
  `app.findme.mobile.dev` with `r0adkll/upload-google-play` when `PLAY_SERVICE_ACCOUNT_JSON` is set. Skips itself
  without the key secrets. **Never run yet**: the first release AAB build is untested (code shrinking on), and the
  first upload must be done by hand in Play Console.
- **Share link PIN and 24-hour cap** (2026-12-24, local branch `claude/link-pin`, not pushed; travel-heatmap branch
  `claude/link-pin`, chapter 12 §9). `Share` gains `pin` and `locked`; the shares panel shows the PIN, and Sao chép /
  Gửi send `<link>\nMã PIN: …` (`linkWithPin`); a locked link offers only Thu hồi; renewals stop at 24 h after the
  link was made (`Share.lastEnd`, `_renewTo`). Needs the server deployed first (older links stop there).
- **Notes and live replies on share links** (2026-12-23, local branch `claude/link-notes`, not pushed; travel-heatmap
  branch `claude/link-notes`, chapter 31). A link can take notes (🔗 Chia sẻ → "Nhận lời nhắn", on for a new link, a
  switch per link). A viewer's note arrives as a push (`kind: note`, with the link's name, their name, their page's
  room); on screen it shows as a bar with Trả lời, tapped in the tray it opens the chat (`features/notes`). Replies go
  over the live broker on `chat/<sub>/<room>` from their own connection (`ReplySender`, `<sub>/reply-…`, closed
  after a quiet minute), only while the viewer's page is open. A note may carry the viewer's location (their choice, one reading): the
  chat shows "Xem trên bản đồ", which puts a 💬 pin with their name on the map (`noteSpotProvider`, a tap clears it). Chats live only in memory (`NotesController`, 30
  chats, 100 lines), never on the phone or the server; the Share sheet shows "Lời nhắn" while there are any. 751
  tests pass. Needs the server deploy and the broker redeploy; notes that arrive while the app is in the background
  only reach the chat when tapped.
- **Style templates in the app** (2026-12-22, local branch `claude/style-gallery`, not pushed). New optional config
  `STYLES_URL` (the templates page from travel-heatmap PR 24, live at `https://find-me-styles.vercel.app`). With it,
  👤 Kiểu bản đồ shows 🛍️ Kho kiểu: the page in a WebView; a tap on a pack's Download makes the app fetch that pack
  from the same site and import it like a file (same checks), then pick it. `style_gallery_screen.dart`, texts in
  vi and en, 730 tests pass. Needs the page's Download links without the `download` attribute (travel-heatmap
  change), because a WebView can hand those to its own download handler and skip the app. Not yet seen on a phone.
- **Map style import** (2026-12-22, merged as PR 35). The owner picked "allow
  imports": 👤 Kiểu bản đồ imports a style pack file (`map_styles.dart`, `file_picker` added), checks it (layers
  only, Find Me's own source, fonts and sprite, no addresses, no 3D, at most 300 layers and 3 MB), saves it and
  switches the map, album pictures and widget colours. `tool/map/make_style_pack.py` builds packs. Example night pack
  made for the owner to try. Not yet seen on a phone.
- **Charge-flush race** (2026-12-22, merged as PR 33). Main's CI after PR 32
  failed one tracker test ("plugged in: what waits goes at once"); the same tree had passed on the PR. The flush on
  plugging in ran outside `_work`, so `idle()` could return before its upload started when the queue's disk read was
  slow. It now runs in line with `_work` (the upload itself still runs on its own); with a 20 ms slower `count()` the
  old code fails the test and the new code passes.
- **Cute game map** (2026-12-22, merged as PR 32). After previews (red comic, pink,
  cream and coral, peach and yellow) the owner picked a cream and coral game map that keeps the real shapes:
  `tool/map/game_style.py` rewrote `assets/map/style.json` (tree and ripple patterns, outlined buildings with a hard
  shadow, chunky navy road edges, coral highways, slanted name boxes for towns and neighbourhoods, round place
  badges); `tool/map/game_sprite.py` drew the app's own sprite (`assets/map/sprite/`), copied to
  `<support>/map-sprite` and used through `file://`. Widget colours match. Style validated with `gl-style-validate`;
  703 tests. **Not yet seen** on real map data or a phone (the previews used sample streets).
- **Zoom 15 stream** (2026-12-22, PR 31 merged; travel-heatmap PR 22). Map publish also uploads
  `vietnam-<date>-z15.pmtiles` (named under `stream` in `latest.json`); the app streams it online, the zoom 14 file
  stays the offline download. Guide 05. The owner's first run made it: 525,582,750 bytes. A Cloudflare Cache Rule on
  `maps.daste.io.vn` (eligible, use cache-control) makes it cache (HIT checked); `.pmtiles` isn't cached by default.
- **RPG map look** (2026-12-21, PR 29). The owner asked for the map to look like a fantasy RPG map, then darker.
  `assets/map/style.json` recoloured (aged parchment, deep woods, dark blue water with shore line, gold and amber roads
  with dark brown edges, dashed trails, near-black labels); the widget painter's colours match. Colours and dashes
  only. With `MAP_URL` set the map never falls back to OSM: the last map file is remembered (`findme.mapFile`) and
  the map is parchment while it loads. Validated with `gl-style-validate`; 698 tests. **Not yet seen** on a phone.
- **More place names on the own map** (2026-12-21, local branch `claude/more-place-names`, not pushed). The owner
  saw many building names missing. `assets/map/style.json`'s `pois` layer now shows every kind of place in the file
  (icons only where the sprite has one, grey label otherwise). Places Protomaps keeps for zoom 15 are still missing:
  the file stops at 14 (a zoom-15 file would be about 911 MB). Style validated with `gl-style-validate`.
- **Own map in album pictures and the widget** (2026-12-21, merged as PR 25). With
  `MAP_URL` set, `MapCaptureScreen` takes the album pictures from the MapLibre map (credit line on screen adds
  Protomaps; settle 3 s), and the home screen widget paints its tiles from the PMTiles file itself
  (`pmtiles.dart`, `mvt.dart`, `vector_tiles.dart`: saved file first, else HTTP Range on `MAP_URL`; no labels;
  cached in `widget/map_tiles`). Guides 05 and 17. Reader checked against the Python pmtiles library on a file with
  leaf directories (300/300). `flutter analyze` clean, `flutter test` 695 pass (TZ Vietnam). **Not yet seen** on a
  phone; the album picture of a MapLibre texture is the part most worth checking.
- **Offline Vietnam map** (2026-12-21, merged as PR 24). The owner asked for the offline
  download next. 👤 → Bản đồ ngoại tuyến downloads `vietnam-<date>.pmtiles` (285 MB) to app support with pause and
  resume (HTTP Range), update when `latest.json` names a newer file, and delete; the map then reads
  `pmtiles://file://…` with no network. Labels and icons still need fonts and sprites fetched online once. Guide 05.
  `pubspec.lock` now resolved for the MapLibre packages. `dart format`, `flutter analyze` (no issues) and
  `flutter test` (689, TZ Vietnam) pass locally; no APK built (CI does). **Not yet seen** on a phone.
- **Own Vietnam map, MapLibre trial** (2026-12-21, branch `claude/maplibre-trial`). The owner asked to try MapLibre
  with the Vietnam map now on R2 (travel-heatmap Map publish workflow: `vietnam-20261221.pmtiles`, 285 MB, zoom 14,
  `latest.json` beside it at `https://maps.daste.io.vn`). New optional config `MAP_URL`; when set, the main map is a
  `MapLibreLayer` with `assets/map/style.json` (Protomaps light, pastel, Vietnamese labels); empty = OSM tiles as
  before. Guide 05. Not formatted, analysed or tested locally (no Flutter in that session): CI is the first check;
  `pubspec.lock` needs a local `flutter pub get`. **Not yet seen** on a phone. Left: offline download, bundled fonts
  and sprites, widget and album maps.
- **Daily check-ins and streaks** (2026-12-19, local branch `claude/daily-checkin`, not pushed; server side on
  travel-heatmap branch `claude/daily-checkin`, chapter 30, on Google Cloud). The owner asked for a daily check-in
  and streak with the data and work on Google Cloud's free tier, at $0. ✅ above 📷 sends one point to `/ingest`, then
  counts the day on the check-in service; a pin picture counts too (the app reports, the owner's pick); 🔥 streak tab;
  evening reminder hour in 👤; `checkin` push kind; account delete removes the check-ins first. New config
  `CHECKIN_URL` (empty = hidden). Guide 25. `dart format`, `flutter analyze` (no issues) and `flutter test` (676, TZ Vietnam) pass locally; no APK built (CI does).
  **Owed:** the owner's review, then push; set up and deploy the service (travel-heatmap `checkin/README.md`) before
  the app build. **Not yet seen** on a phone.
- **Plan pins** (2026-12-19, local branch `claude/plan-pins`, not pushed; server side on travel-heatmap branch
  `claude/plan-pins`). The owner picked "plan pins on the map" from five plan maker ideas, phone first. Long-press the
  map to add a stop (name filled in, plan, day, time, note); the open plan shows as numbered gold flags with dashed
  lines per day; tap a flag to edit or reorder; "📌 Kế hoạch" tab in the 🗂️ sheet. Plans are kept on the phone and
  synced (`lib/features/plans`). Guide 24. `dart format`, `flutter analyze` and `flutter test` (TZ Vietnam) pass
  locally. **Owed:** the owner's review, then push; deploy the server before the app build. **Not yet seen** on a phone.
- **English next to Vietnamese** (2026-12-19, local branch `claude/english`, not pushed). The owner asked for English
  in the app and the web. Every UI text moved to `lib/core/l10n` (`Strings`, `StringsVi` with the Vietnamese verbatim,
  `StringsEn`), read through the global `s` (`ponytail:` a language change rebuilds the app from the root). The app
  starts in Vietnamese on a Vietnamese phone and in English elsewhere; 👤 Tài khoản has *Theo điện thoại / Tiếng
  Việt / English* and the welcome card VI / EN (saved as `lang`). `lang` is sent in `POST /signup` and `PUT /me/push`
  (re-registered on a change), so the server can word the code mail and pushes; it is ignored until the server reads
  it. Android's widget, tile and reminders channel texts moved to `res/values(-vi)/strings.xml` (phone language).
  Guide 23. **Not done:** iOS `Info.plist` permission texts stay Vietnamese (needs `InfoPlist.strings` in the Xcode
  project). **Not compiled or tested locally** (no Flutter in that session): `dart format`, `flutter analyze`,
  `flutter test` and the APK build are left to CI. Two test expectations gained `'lang': 'vi'` (push and sign-up
  bodies); new `test/core/l10n_test.dart`. **Not yet seen** on a phone.
- **Trip album map pictures** (2026-12-19, branch `claude/trip-album-maps`, not pushed; Look Back side on a branch of
  the same name). The owner asked for map pictures of where photos were taken. A map of each place and of the whole
  route, captured on screen with the OSM credit (OSM's tile policy rules out drawing them on a server), uploaded as
  role `map`. Guide 19 "Trip albums". **Not yet seen** on a phone; format, analyze and tests pass locally.
- **Trip albums** (2026-12-19, branch `claude/trip-album`, not pushed; Look Back side on its own branch of the
  same name). The owner asked to make a Look Back album from a trip, viewed in the app in a WebView, per Find Me
  account, with location features untouched when Look Back is down. 📖 in "🗂️ Các chuyến đi" on a trip with
  pictures opens the album sheet; the viewer is a WebView on `LOOKBACK_URL`. New dependency `webview_flutter`;
  `pubspec.lock` not updated here (no Flutter in that session). Guide 19 "Trip albums". **Owed by the owner:**
  `LOOKBACK_URL` in `config/dev.json`, `config/prod.json` and the CI config; deploy Look Back first. **Not yet seen**
  on a phone; tests, format and analyze not run locally.
- **Trip gallery in Chia sẻ** (2026-12-16, merged to `main`, PR #10). The owner asked for trip sharing
  as one button that opens a gallery to pick from, to handle many trips. "Chuyến đi được xem" (new link and Sửa) is
  now a **Chọn chuyến đi** button that opens `TripPicker` (`lib/features/shares/presentation/trip_picker.dart`): trip
  cards, running first then newest, a search box past 6 trips, Xong / ✕. Guide 09. **Not yet seen** on a phone;
  CI passed.
- **CI steps on Node 24** (2026-12-16, merged to `main`, PR #8; Android check and the main build passed). `actions/checkout@v7`, `actions/setup-java@v6` and `actions/upload-artifact@v7` replace the v4 steps, which were built for Node 20 (removed from GitHub Actions) and printed a warning. No input changes: Java 17, Flutter 3.47.9 (`subosito/flutter-action@v2` runs no Node), the same artifact names.
- **Sentry crash reports** (2026-12-15, merged to `main`). `sentry_flutter` 10.8; on only when
  `SENTRY_DSN` is set in the config (`config/example.json` has it empty, so tests and CI without the key run without
  it). `withCrashReports` in `lib/core/crash/crash_reports.dart` wraps `main`, `trackerBoot` and `tripCommand`. No
  user, request, print breadcrumbs, screenshots or breadcrumb data; `scrub` masks emails, tokens, queries,
  coordinates, ids and friend codes in messages, exceptions and Flutter error details (`crash_reports_test.dart`).
  Guide 21 §12. **Owed by the owner:** make the Sentry project, put the DSN in `config/dev.json`, `config/prod.json`
  and the CI config secret. **Not yet seen** sending an event from a phone. Verified: analyze clean, 569 tests.
- **Top bar** (2026-12-15, branch `claude/top-bar`, not merged). The bar was a wrap of bare emoji (👥 🗂️ 👤) beside
  the name and "👀 x phút trước", which broke into a ragged block on a narrow phone. Now row 1: a blue pin, **Find Me**
  and your last point as a stone chip (crosshair, "12 phút trước", tap to fly there); row 2: four equal buttons, a
  Material icon over a word: **Chia sẻ** (filled; gold since the game panel look), **Bạn bè** (red count for requests), **Chuyến đi** (folder),
  **Tài khoản**; then the date filter, whose 📅 is now a calendar icon (`Pill` gained `icon`). **Not yet seen** on a
  phone; tests not run locally (CI runs them). The privacy page (web repo) still says "nút 👤" for account deletion.
- **Ferr follows the phone** (2026-12-16, branch `claude/furr-follows-gps`, not pushed). The owner saw Ferr stay at
  a spot from 23 hours earlier with live sharing on, while 📷 found where they were. Ferr stood on the last *saved*
  point, and only recording or a trip saves points; live positions go to friends and links and never come back to
  the app. Now Ferr (and the top chip and the left crosshair) uses the phone's GPS first, read by the map every 20 s
  while the app is open (`furr_spot.dart`, one-shot reads, never asks for permission), then the last saved point,
  the order the owner picked. Guide 05. **Not yet seen** on a phone.
- **Live waits less for its token** (2026-12-16, branch `claude/debug-sheet-text`, not pushed). The owner saw "no
  ingest token" for a while before live connected. Live's pass (`/mqtt-pass`) needs the ingest token, but only
  recording or a trip fetched one, so live alone on a phone with no saved token never connected, and a trip start
  missed it once and waited 2 s and more. Now turning live on fetches the token too, and a saved token makes
  `LiveSender.retryNow()` connect at once. Guide 20 §3. **Not yet seen** on a phone.
- **🐞 console readable again** (2026-12-16, branch `claude/debug-sheet-text`, not pushed). Since the dark game panel
  theme the white console sheet showed light text (near invisible; only red errors read). The sheet now keeps
  Flutter's light theme and text style (`debug_console.dart`), with a test that its text is dark under `buildTheme()`.
  **Not yet seen** on a phone.
- **Crosshair on the left** (2026-12-15, branch `claude/icon-and-trip-label`, not pushed). The owner asked for "the
  same button on the left": a round navy button with a gold crosshair at the bottom left of the map
  (`_LastPointButton`, `map_screen.dart`), level with 📷, that flies to your last point like the top bar's chip
  (which stays). Shown only with a last point; hidden like the right-hand buttons when the sheet is dragged high or a
  sheet or replay is open. Guide 05. **Not yet seen** on a phone.
- **ListTile warning on the phone fixed** (2026-12-15, branch `claude/icon-and-trip-label`, not pushed). The owner's
  debug log showed "ListTile background color or ink splashes may be invisible" (10 times) after the slanted look:
  `CardBox` became a `DecoratedBox`, so the checkbox rows inside it (Chia sẻ, Chuyến đi) had no Material of their
  own. `CardBox` now puts a see-through `Material` around its child (keeping the text style around it), and the
  Chia sẻ link's Sửa box is a `Material` with the `QuadBorder` shape instead of a `DecoratedBox`.
- **Link options under Sửa** (2026-12-15, branch `claude/icon-and-trip-label`, not pushed). On the owner's first
  phone look at the Chia sẻ panel, each link's row had its own 🎒 and 🖼️ buttons beside Sao chép, Gửi, Sửa and
  Thu hồi; the owner asked for them inside Sửa. The row is now Sao chép, Gửi, Sửa, Thu hồi, and Sửa adds "Cho xem
  thêm" with Túi đồ 🎒 and Ảnh chia sẻ 🖼️ boxes (same asks before turning on, same notes).
- **App icon in the slanted look** (2026-12-15, branch `claude/icon-and-trip-label`, not pushed). The owner asked for the icon
  in the new style: the same Ferr with the camera, now on a navy night map (navy roads), standing on an uneven gold
  panel with a dark rim and a hard shadow, with gold slashes in two corners. Updated `logo.png` (welcome screen), the
  five mipmaps, every iOS AppIcon size and both adaptive layers (`ic_launcher_background.png` map,
  `ic_launcher_foreground.png` panel and Ferr in the safe zone). Ferr was cut from the old 1024 icon, so the drawing
  is unchanged; the generator script lives outside the repo. **Not yet seen** on a phone's home screen.
- **Sheets tidy, app-wide** (2026-12-22, branch `claude/tidy-sheets`, not pushed). After the Share sheet the owner asked to
  tidy "any similar UI in app and web". `Pill(selected: true)` is now the quiet choice everywhere (gold rim and words
  on a navy tile; `PillStyle.chip` folded into it), so solid gold means the one button that acts. Friends, Account,
  Location, album and Share sheets share `SheetHeader` (gold badge + italic title + ✕). Friends, Trips and Plans
  cards put their actions on one row, icon over word, with Xoá / Thu hồi as red-rimmed `danger`; their cards drop the
  gold side tab; Friends and Trips sheets are 92% tall like Share. Emoji left the app's buttons, titles, check boxes
  and short notes (both languages); theme icons stand in where they carried meaning. Map content (paw prints, pins,
  📷, 🔥 streak chip, top-stop medals) keeps its emoji. **Not yet seen** on a phone.
- **Share sheet tidy** (2026-12-21, branch `claude/tidy-share-screen`, not pushed). The owner found Chia sẻ vị trí busy.
  Gold now marks the one action (Tạo link) and the name plates: chips use the new `PillStyle.chip` (selected = gold
  rim and words on a navy tile), Sao chép is a plain tile, captions are soft blue, and the sheet's panels drop
  the gold side tab (`CardBox(tab: false)`). The title row stays put while the form scrolls. A link's four actions sit on
  one row, icon over word (`Pill(compact: true)`), so Thu hồi no longer wraps. Túi đồ / Ảnh chia sẻ boxes carry the
  theme's icons on one line; the emoji on this sheet (🎒 🖼️ 💖 ✨ 🧳) became icons or were dropped, in both languages.
  The sheet is 92% tall (was 85%) so less of the map's bar shows above it. **Not yet seen** on a phone.
- **Trip and record names for a moment** (2026-12-15, branch `claude/icon-and-trip-label`, not pushed). The owner asked for the
  "Bắt đầu chuyến đi" label beside 🧳 to show only briefly: it shows for 4 s when the map opens and again when a trip
  starts or ends ("Kết thúc chuyến đi" while one runs), then only 🧳 stays. The round button keeps the name for screen
  readers. Undoes PR 4's always-on label. The red ⏺ gets the same: "Ghi lại vị trí" (the owner's words) beside it for
  4 s when it appears (live on, or the map opens with live on) and after recording stops; none while it records.
  **Not yet seen** on a phone.
- **Slanted shapes** (2026-12-15, PR 5, merged, after the game panel look). The owner asked for component shapes
  "like persona 5", then kept the round map buttons: panels are `QuadBorder` (uneven four-sided, a gold tab on the
  left edge, no rivets), pills, top-bar tiles, map chips, name plates and snack bars are `SlantBorder`
  parallelograms (`lib/core/widgets/shapes.dart`), words on buttons are bold italic, hard drops go down-right, sheets'
  top edge tips up, dialogs are `QuadBorder`, fields have 3 px corners. Colours unchanged (navy and gold). The 🧳,
  record, live and 📷 buttons stay round. **Not yet seen** on a phone; tests not run locally.
- **Game panel look** (2026-12-15, on PR 5's branch). At the owner's ask ("deep blue", "more like a game panel",
  not "a generic app"): navy panels (`#1E3A6E` to `#15294D`) with a 2 px dark outline, a bright inner edge and gold
  corner rivets (`CardBox`); raised navy tiles with a hard drop under them for buttons and pills; gold `#F5B83D` for
  the main action (Chia sẻ, selected pills, live sharing on, switches) with dark text on it; light text; a dark
  `buildTheme()`, so sheets and dialogs are navy too; Ferr's face in a gold frame beside the name on the top bar.
  The Chia sẻ sheet is laid out as panels too: a gold link badge, gold name plates ("Link mới", "Link đang chia sẻ"
  with the live count), the form in one panel, each link a panel with a status gem, gold Sao chép and a red-rimmed
  Thu hồi (`PillStyle.danger`); trip and option boxes are compact, the two options side by side. Same words and steps.
  The map, paw and friend colours, Ferr's pink and the bag drawings are unchanged; so is the home-screen widget's
  frame. See guide 03, "The look". **Not yet seen** on a phone; tests not run locally (CI runs them).
- **Clearer map buttons** (2026-12-15, PR 4, merged). The live button showed the
  usual "go to where I am" crosshair; it is now a share-location pin (`Icons.share_location_rounded`), and its chip
  says **Vị trí: tắt** instead of a bare **Đã tắt** (`trackerStatus`, also the 📍 sheet). Recording uses a red dot
  (`Palette.rec` `#D92D20`), red with a white ■ while it records, in place of ▶ / ■ that read as playback. The trip
  button keeps its name beside it (**Bắt đầu chuyến đi** / **Kết thúc chuyến đi**) instead of for 4 s, and the top
  bar's trip list is 🗂️ (**Các chuyến đi**) so it no longer looks like the map's 🧳 that starts one. **Not yet seen**
  on a phone.
- **Calmer colours** (2026-12-15, PR 3, merged). The pink, mint and sticker look
  (merged with PR 1) read too much like Discord and its pinks blended with OpenStreetMap's pink motorways and peach
  roads. Now: slate blue `#3F6390` for what you press (white text on it), `#2F4C70` for blue text, warm greys
  (ink `#2E2A28`, muted `#6B645E`, stone `#F1EEEA`), a 1 px `#E2DCD4` edge and a soft blurred shadow on cards, pills
  and buttons so they stay apart from the near-white map. Ferr's pink `#F48FB1` stays only on Ferr and face rings.
  The welcome map (`MapBackdrop`) uses OSM's own colours through the tiles' pastel tint; the home widget's frame and
  text match. Nunito, paw and friend colours unchanged. See guide 03, "The look". **Not yet seen** on a phone; tests
  not run locally (CI runs them).
- **Ferr replaces Hachiware** (2026-12-15, PR 1, merged). Hachiware belongs to Chiikawa's
  creator, so the mascot is now Ferr, an original white tiger: `assets/images/furr_tiger.webp` (map marker, replay
  walker, bag avatar fallback), `drawable-nodpi/widget_furr_tiger.webp` (home-screen widget), `FurrTiger` in
  `trail/presentation/furr_tiger.dart`. New app icon, Ferr taking a picture on a map: `logo.png`, mipmaps, iOS
  AppIcon, and a real adaptive icon (`ic_launcher_background.png` map + `ic_launcher_foreground.png` Ferr in the safe
  zone). Source SVGs live outside the repo. **Not yet seen** on a phone; tests not run locally (CI runs them).
- **Dev build froze ("isn't responding"), black screen on reopen** (2026-12-10, Galaxy A12, found with the Dart stack
  over the VM service). An error during a build went through `hookErrors` into `DebugLog.add`, whose
  `notifyListeners` made the 🐞 badge's `ListenableBuilder` rebuild mid-build; that threw, came back through
  `hookErrors`, and so on forever (CPU 100 %, 1.5 GB). Fix: `DebugLog` notifies in a microtask, once per burst, and
  an entry added while listeners run starts no new round (`debug_log_test.dart`, two tests). Prod builds never had
  the hook. **Still unknown:** the build error that started it (it was in the 🔗 Chia sẻ sheet with a trip running);
  with the fix installed it shows in 🐞 → Errors. **Open:** while the UI is stuck there is no way to stop location
  (the only switch is on screen; the geolocator service is `START_STICKY`): Force stop is the workaround.
  Session notes: `plans/handoffs/HANDOFF_anr-debuglog-loop_2026-12-10.md`.
- **Camera pins more accurate** (2026-12-11). A pin took the first fix, which with a cold GPS is a Wi-Fi/cell one
  (50-150 m off). `bestSpot` (`pins_controller.dart`) keeps the best of repeated one-shot reads until one is within
  20 m or 14 s pass (inside `currentFix`'s 20 s). Not a position stream: geolocator_android shares one stream with
  the first opener's settings and would take the tracker's foreground service. `best_spot_test.dart`. **Not yet
  seen** on a phone.
- **Guide chapter 21, debugging a real phone** (2026-12-11): adb over Wi-Fi, crash vs freeze, logs, memory,
  `tool/vm_stack.dart` (Dart stack or 🐞 errors of a running debug app), GPS and permissions.

- **Map location controls** (2026-12-08, branch `findme`, not merged; spec
  `docs/superpowers/specs/2026-12-08-location-button-design.md`). The round ▶ (trips only) read as "start
  recording". Now `track_button.dart` has 📍 = live on/off (no "Luôn luôn" after the prompt: the 📍 sheet opens; a
  second tap turns recording off, then live), ▶ / ■ above it = start / stop recording, shown while live (or recording) is on, and a
  round 🧳 on top for trips ("Bắt đầu chuyến đi" beside it for 4 s; pink on a trip, tap to end). Controller,
  sheet (two independent switches), tile and widget unchanged. **Verified:** 551 tests, analyze clean. **Not yet
  seen** on an emulator or phone.
- **Live pass renewal** (2026-12-08, branch `findme`, not merged). The broker hung up every 15 minutes when the
  pass ended, and the reconnect in the background could take Android minutes. `LiveSender` now publishes a new pass
  to the topic `pass` on the open connection a third of the way in (`live_policy.dart` `renewAfter`: 5 of 15 min),
  asks again every 60 s if no pass comes, and stops renewing until the next start if the connection drops within 3 s
  of one (a broker without renewal). Needs the broker from travel-heatmap (same date) deployed first. **Not yet
  seen** on a phone: expect `pass renewed` every 5 min in 🐞 → MQTT and no `dropped after ~897 s`.
- **Live heartbeat** (2026-12-02). Standing still published nothing, so friends saw the age grow (🐞 → MQTT: 10 min
  gaps). `LiveSender` now sends the last position again, stamped now, after 5 minutes without a publish (chapter 20 §4,
  `live_sender_test.dart`). **Not yet seen** on the phone: expect a `published` line every ~5 min while still.
  iPhone: while live is on, GPS no longer pauses when still (`keepWhenStill`; paused, iOS resumed only after the
  ~500 m wake, freezing live and the heartbeat); recording alone still pauses. Not tried on an iPhone.

- **Live positions stopped for good in the background** (2026-12-01, bug from an Android 12 phone). 🐞 → MQTT: the
  15-minute pass kick (`dropped after ~897 s`, expected) was followed by `retry in 2 s` and then nothing. The reconnect
  waited on `/mqtt-pass` (Dio has no connect timeout) or the broker socket, which never answer while Android cuts a
  background app's network (Doze / standby). Fix: `LiveSender` gives the token, the pass and the broker connect 20 s
  each, then retries (`live_sender_test.dart`, two tests). **Not yet seen** on the phone: expect `no pass` or
  `refused or unreachable` lines and a reconnect, never silence. If the gaps are long, exempt Find Me from battery
  optimisation (📍 sheet → Mở cài đặt).

- **Three switches and store texts** (2026-12-01, branch `findme`; follows travel-heatmap step 4, plan
  `travel-heatmap/docs/superpowers/plans/2026-12-01-three-switches.md`; chapters 15, 19, `play-store-location.md`).
  Live location (MQTT), recording (`/ingest`) and trips are independent: GPS iff any is on, MQTT iff live, uploads
  iff record or a trip; a trip no longer turns recording on. 📍 sheet has the two switches; the round button is
  trips only; chip texts per state. New iOS purpose strings, disclosure, notification "Find Me đang dùng vị trí",
  Play declaration drafts. **Verified:** 526 tests, analyze clean. **Not yet seen** on a device.

- **Per-friend setup** (2026-12-01, branch `findme`; follows travel-heatmap step 3, not deployed). 👥 rows show what
  each friend gives you and a Chia sẻ panel (live, trips, photos, bag); friends' prints are no longer cut at today;
  trips go to the friends ticked in 🧳. **Verified:** 512 tests, analyze clean. **Not yet seen** on a device.

- **Trips** (2026-12-01, branch `findme`, not deployed; follows travel-heatmap trips-and-sharing step 2; guide
  chapter 19 rewritten). The "Luôn bật / Chỉ khi đi" mode is gone: recording (📍 switch) and trips live side by side.
  ▶ / tile / widget start a named trip (`POST /trips`, auto name, the links ticked in 🧳); its end turns recording off
  only if the trip turned it on. 🧳 sheet: end, rename, delete, make from the range on the map. Share links pick trips,
  "Ảnh chia sẻ", "Túi đồ". **Verified:** 505 unit + widget tests, `flutter analyze` clean. **Not yet seen** on a
  device or against the deployed server.

- **Live positions stalled with the screen off** (2026-11-30, branch `findme`, own commit; bug from a real Android
  phone). 🐞 → MQTT showed one `published` per connection, then `dropped after 90 s`, every time. Cause: the
  tracker's foreground service held no wake lock, so the phone slept between GPS wakes. Fixes then arrive in a batch
  at the next wake (the drop), and Dart timers stop with the CPU, so `mqtt_client`'s 60 s PINGREQ never left and
  Aedes closed the link at 1.5 × keep-alive = 90 s (the 2 s retry also took 5–11 s). Fix: `enableWakeLock: true` in
  `GeolocatorSource` (Android) + `WAKE_LOCK` in the manifest; test in `geolocator_source_test.dart`. Broker, nginx
  (300 s), Cloudflare (~100 s idle) and the 15-minute pass ruled out, unchanged. Cost: the CPU stays on while
  recording (GPS already dominates). **Verified:** 501 tests (tracker_controller flake as below), `flutter analyze`
  clean. **Not yet seen** on the phone: expect `published` on each move and no 90 s drops with the screen off. If
  Wi-Fi still drops it, try `enableWifiLock`. iOS untouched (background location keeps the app running while moving).

- **Plans and limits** (2026-11-30, branch `findme`, not merged; follows travel-heatmap trips-and-sharing step 1,
  not deployed; guide chapter 09). Share links offer only 1 giờ / 1 ngày (custom ≤ 24 h), expired links can only be
  removed, and the link limit (409 `limit`) and friend limit show their messages. **Verified:** 497 unit + widget
  tests, `flutter analyze` clean. **Not yet seen** against the server (needs its deploy). Follow-up the same day: the date filter stops at
  the plan's history (`Me.historyDays` from `GET /me` `limits`), and every share expiry is capped at now + 24 h on the
  phone (`capExpiry`). Known flaky: `tracker_controller_test.dart` ("turning off sends what waits", "plugged in")
  fails now and then on a full run and passes alone; not from this change.

- **Track button on the map** (2026-11-26, on `main`, not committed yet; guide chapter 15). 🧭 left the top bar: a
  round ▶/■ sits above 📷 (`track_button.dart`). Always on: ▶ turns recording on, ■ off. Trip mode: ▶ asks for a
  preset, ■ ends the trip. A chip beside it shows the status ("Đang ghi", "Đang đi · còn 42 phút", problems in red)
  and opens the tracker sheet (so does a long press). Both buttons ride just above the trail sheet and fade out when
  it is dragged above 40 %. Disclosure and status text moved to `trackerDisclosed` / `trackerStatus` in
  `tracker_sheet.dart`. **Verified:** 488 unit + widget tests, `flutter analyze` clean. **Not yet seen** on a device.

- **Look Back media through the image host** (2026-11-25, checked, no code change; follows Look Back branch
  `claude/findme-media-cdn-174336` commit 412e722, **not deployed**; guide chapter 16, "Pictures and videos through
  the image host"). With `MEDIA_IMAGE_HOST` set, `/lb/media/…` answers 302 to a signed
  `https://<host>/s/<place>/<exp>/<sig>/<id>/<file>`; without it, 200 as before. `Image.network` follows it and drops
  the cookie across hosts; ExoPlayer follows it and resolves HLS segments under the signed prefix (signed per
  `<place>/<id>`); the image cache keys on the `/lb` address. Avatars and bag pictures are not affected (served by the
  api). **Not yet seen** (after Look Back is deployed): a pin picture, a pin video (Android and iPhone) and a
  friend's shared picture loading through the host.

- **MQTT pass** (2026-11-28, merged to `main`, pushed; follows travel-heatmap launch caps part 3, same
  branch name there). The live password is no longer the ingest token: `LiveSender` asks `POST /mqtt-pass`
  (`IngestClient.mqttPass`, Bearer ingest token) for a 15-minute pass on every connect and for the clear on stop; the
  broker closes the connection at the pass's end and the reconnect brings a new one; a start right after a stop waits for the clear. Needs the travel-heatmap AWS
  deploy and broker rebuild first (its chapter 25 §7); the old password stops working there.

- **Live positions over MQTT, phone side** (2026-11-24, merged to `main` and pushed 2026-11-24; follows
  `travel-heatmap` live MQTT (branch `worktree-live-mqtt-spec`, being merged there, not deployed); guide chapter 20,
  spec `docs/superpowers/specs/2026-11-24-live-mqtt-phone-design.md`). With `MQTT_URL` in the config, the tracker
  publishes each fix that moved max(5 m, acc/2) (≤ 1/s, acc ≤ 100 m) to `live/<sub>` on the owner's broker (MQTT
  3.1.1 over WSS, `mqtt_client`, password = ingest token, client id `<sub>/phone-…`), reconnects 2 s → 60 s, and
  clears the retained position on every stop (switch, trip end, sign-out). `/ingest` now uploads after 1 min moving /
  5 min still (+ 50 fixes, Gửi ngay) and flushes on background, stop and plug-in (`battery_plus`). **"Gửi mỗi"
  removed** (owner). New dependencies: `mqtt_client`, `battery_plus`. **Verified:** 480 unit + widget tests
  (fake broker), `flutter analyze` clean. **Not yet seen:** anything against the real broker (not deployed): a
  connect through nginx with the `mqtt` WebSocket subprotocol, a friend's web marker following, the empty clear on
  trip end, the broker kicking a trip-mode phone with no trip; the Android screen-off and iPhone background
  behaviour; `battery_plus` on a device. `config/dev.json` and the `FINDME_DEV_CONFIG` secret need
  `"MQTT_URL": "wss://mqtt.daste.io.vn"` to turn it on. Dev builds show the live channel in 🐞 → **MQTT**
  (connect / refused / published / dropped / retry / cleared; no ids or positions) and its address under Env.

- **Photos made ready on the phone** (2026-11-14, **removed 2026-12-23**, see "Photos go to Look Back as they are"; merged to `main` 2026-11-14, **not pushed**;
  follows Look Back's "client-made photo files", merged and deployed there the same day; guide chapter 16, section
  "Photos made ready on the phone"). While a photo uploads, the phone makes its thumb (400), display (2048) and blur
  as WebP (`lib/features/pins/data/client_files.dart`, new package `flutter_image_compress`) and hands them in when
  the upload ends (`PinsRepository.uploadTus`: `clientFiles=1`, `PUT …/client-files/{thumb,display}`,
  `POST …/client-result`), so Look Back has nothing to process and the picture is ready at once. Pins, avatar and
  bag pictures all go through it; videos do not. Anything not ready when the upload ends, refused, or failing is
  handed to Look Back with `skip`: the old behaviour. Two slow (150 ms per megapixel) or failed photos in a row
  switch it off until the next sign-in. A marked upload that gets `quota` (Look Back reserves 4.3 MB for the small
  files) is asked again unmarked. **Verified:** 456 unit + widget tests, `flutter analyze` clean; on the emulator
  (API 35) `integration_test/client_files_test.dart` passes: the real codecs give 4000×3000 → 2048×1536 and
  400×300, tall, 16:9, small and odd sizes right to the pixel, all WebP. **Not yet seen:** an upload against the
  real Look Back (the three calls, a 204 from `client-result`, the picture ready without a wait); a real camera JPEG
  with EXIF rotation (the sizing does not depend on it, but it has only run on generated PNGs); how long the
  encoder takes on a real phone (the first photo took ~7 s on the emulator, which would count as slow: two such in
  a row switch it off); iPhone, whose WebP encoder is a bundled third-party one and slower. Not built: gates for
  battery saver or a hot phone. Side effect of the emulator build: Gradle installed Android SDK Platform 34.

- **Trip mode, phone side** (2026-11-13, merged to `main` and pushed 2026-11-13; follows `travel-heatmap`
  trip mode, merged there but **not deployed**; guide chapter 19, plan
  `docs/superpowers/plans/2026-11-13-trip-mode-phone.md`). Trip-mode accounts: ▶ above 📷 → preset ("Bắt đầu chuyến đi" (15 phút ·
  1 giờ · đến tối nay · đến khi tắt) / "Kết thúc"; the tracker stops at the end (Android alarm, each fix, upload tick,
  resume/wake), on app open / return when `GET /me` says no trip, and on `/ingest`'s `trip: false`. Offline start
  retried before the next upload. Quick Settings tile "Chuyến đi" and a ⏺/⏹ chip on the home widget send `toggle`
  to the running engine or a screenless one (`tripCommand`). 👤 mode switch "Luôn bật" / "Chỉ khi đi"; friends
  "không trong chuyến đi"; friend prints cut at `visibleFrom`, cleared on `trip: false`. Always-on accounts and a
  server without `sharing` in `GET /me`: no change. **Verified:** 435 unit + widget tests, `flutter analyze` clean,
  dev debug APK builds; on the emulator (API 35): the tile installs and shows "Luôn bật" (unavailable) with no trip
  mode, "Bắt đầu" with `flutter.findme.sharing=trip` faked in prefs, and a tap without background location opens the
  app on the presets. **Not yet seen** (needs the server deployed and a trip-mode account): a real start/end, the
  headless start from the tile/widget (Android's limits on starting a location service from the background are the
  risk), the alarm stopping GPS, the widget chip, `trip: false` from `/ingest`. Not built: notification "Kết thúc"
  (deferred), iPhone controls. Also fixed on this branch: `FriendsController.refresh` threw a cast error when
  `/me` and `/friends` failed together (it cast to Riverpod's `AsyncError` instead of `dart:async`'s), so a 401/403
  on the first load was lost.

- **Account sheet + delete your account** (2026-11-13, follows `travel-heatmap` f17b5ea, guide chapter 04): 👋 on the top
  bar became 👤 → `AccountSheet` with 🎒 bag & avatar (moved out of 👥), 👋 Đăng xuất, 🗑️ Xoá tài khoản (type your
  name → `DELETE /me` → `signOut()`, which also stops the tracker); hidden for the owner (`Me.owner`). Needed for the
  App Store (5.1.1(v)). Pushed. `DELETE /me` is live (2026-11-25: the route answers 401 without a token); not yet
  tried from the app on a device.
- **iPhone widget: parked** (2026-11-13, spike `spike/ios-widget` merged to `main`): Sideloadly with a free Apple ID
  cannot give the app and its widget a shared App Group, so the real iPhone widget cannot get data and is not built.
  Tested on the owner's iPhone in three rounds (guide chapter 17, "iPhone spike"): round 3 shows "widget: no file"
  (no signing profile in the widget at all) and "app: no groups". What works: CI adds the `FindMeWidget` extension
  with `ios/scripts/add_widget_target.rb` (no Mac), the Swift compiles, the widget installs and runs. **Kept on
  purpose (owner's call):** the test widget ships in every iOS build ("Find Me" in the widget gallery, shows
  "group: MISSING" and diagnostics), and the app writes the time to the App Group on each start
  (`live_trail_widget.dart` `_iosSpike`). **To resume:** with the paid Apple account or SideStore/AltStore, sideload
  and check the widget shows `app: +group…`; if so, build the real widget as on Android (Dart draws into the App
  Group, Swift shows it, live age label), about a day. Declined: a widget that fetches a share link (`/public/{id}`)
  instead of the App Group.
- **Pins taken where you are, shared per photo** (2026-11-12, merged to `main` and pushed 2026-11-12, follows `travel-heatmap`
  24f0c21, guide chapter 16, plan `docs/superpowers/plans/2026-11-12-pins-here-and-shared.md`): 📷 needs a fresh fix
  (refused / off / silent → no pin, **Thử lại**), camera photos only, name from a stop or `GET /place-name`;
  "Chia sẻ" switch per photo; friends' shared photos on the map (`/pin-grant` + Look Back `shared/session`, every
  5 min, only for friends shown); share links get "Ảnh" (🖼️). Per-pin link removed. **Not ported (owner's call):**
  the public share page; links open the web. Unit + widget tested only: the server side is merged in both repos but
  **not deployed** (Look Back first, then Find Me), so nothing has run against a server or on a device.
- **Sign-up** (2026-11-12, from the web's `SignIn.tsx` / `auth.ts`, guide chapter 04; switched 2026-12-17 to the
  draft sign-up of travel-heatmap PR #9, branch `claude/draft-signup`): "Chưa có tài khoản? Đăng ký" → name, email,
  password → `POST /signup` emails a 6-digit code → code + password to `POST /signup/verify` → signed in. No invite
  code, no Cognito SignUp (`SignupApi`). Unit + widget tested only. **Needs the server deployed first:** until
  travel-heatmap's Deploy runs with the mail settings, `/signup` doesn't exist and sign-up fails.
- **Bag and avatar** (2026-11-11, follows `travel-heatmap` 233087b, guide chapter 18, on `main` and pushed 2026-11-12): 8-pocket bag
  (edit yours from 👥, open a friend's from their marker or row), avatar cropped on the phone replaces Ferr /
  the initial, share links get the 🎒 option behind a warning. Pictures go to Look Back with receipts. New
  dependencies: `flutter_svg` (pocket icons), `url_launcher` (tel:, mailto:, links). Unit + widget tested only:
  the server side is deployed (owner, 2026-11-25); not yet tried from the app on an emulator or a phone. Not ported: the web's public share page (links open in the browser).
- **Home-screen widget** on branch `feat/home-widget` (2026-11-10, not merged): Android 2x2 widget showing the tracker's
  latest spot and today's paws on a pastel map, with an age label. Spec/plan: `docs/superpowers/{specs,plans}/2026-11-09-home-widget*`,
  guide chapter 17. Also changes the tracker on Android: `MainActivity` now keeps one engine per process, because swiping
  the app from Recents used to stop recording. **Seen on the emulator** (Android 15, API blocked so nothing was uploaded):
  empty state, picture from moves, label counting while still, swipe from Recents, offline over cached and missing tiles,
  reboot with no screen, reopening on the kept engine, midnight, the credit, tapping the widget. **Not yet seen:** clearing on sign-out and on
  another account signing in (unit tested only; the emulator holds a real account), a real phone.
  **Not run:** the iOS CI job, so `home_widget` on iOS is unproven; it needs the branch pushed. The Kotlin age label has
  no automated test. `WidgetUpdater` takes a function that loads its parts, so nothing touches the platform until first use.

- **Tracker (Find Me replaces Overland)** on branch `feat/tracker` (2026-11-04, not merged): 🧭 on the map →
  "Ghi hành trình". Background GPS (geolocator), crash-safe queue file, uploads to `/ingest` in Overland's format,
  iOS significant-location relaunch (Swift in `AppDelegate`), Android reboot restart (`BootReceiver.kt`), Play
  disclosure dialog. The ingest token comes from `POST /me/ingest-token` (2026-11-04; the paste field is gone):
  asked for when tracking starts with none, or once after `/ingest` says 401; 403 → "Tài khoản này không ghi được
  hành trình"; 429/offline → backoff. `POST /me/ingest-token` is live (2026-11-25: answers 401 without a token). Guide chapter 15,
  Play drafts in `docs/guide/play-store-location.md`. Spec/plan: `docs/superpowers/{specs,plans}/2026-11-04-*`.
  A fresh whole-branch review's critical/important findings are fixed (two engines on one queue after an Android
  reboot; forget() racing uploads/appends; account switch with no token; sign-out surviving a tracker error; iOS
  background engine now runs `trackerBoot`). Recording with fake positions and the reboot restart were seen on the emulator (2026-11-10, widget work). Not yet seen on a device:
  anything on iPhone. The Swift has never compiled (iOS CI runs only on main / by hand).
- **Photo pins** (2026-11-10, follows `travel-heatmap` bcbbfdc, guide chapter 16): 📷 on the map, photo bubbles, add /
  reopen / share / delete, video by HLS. Files live on Look Back behind `<WEB_ORIGIN>/lb`; the cookie is kept by hand, in
  memory. Seen working on the Android emulator against the live server (a real account, 2026-11-10): bubble, pin card,
  full-size photo, the add sheet, Android back. **Not yet run on a device:** a real upload (camera, gallery), video
  playback, sharing, deleting, anything on iPhone. The friend's page stays on the web. Ferr logo (Ferr taking a picture on a map): launcher icons (Android adaptive, iOS) and the welcome card.
- All features of the design are implemented for normal users: sign-in, map with paw prints / stops / Ferr,
  date filter + live refresh with backoff, day diary / top places, replay alone and together, share links, friends.
  No admin screen (by design).
- Follows the web up to `travel-heatmap` e66386f (2026-11-03): one `/track` request a minute carries your trail
  (`have` → `unchanged`) and your shown friends (`friends=`); `/friends/live` and `/friends/{id}/today` are no longer
  called; "Hôm nay" is kept on the phone (`findme.today`) so reopening asks only for what is new. Also the web's
  build stamp (8c1254e): "Phiên bản <commit> <time UTC>" at the bottom of the 👥 sheet and printed at start-up, from
  `--dart-define=APP_VERSION=…` (CI sets it; chapter 02 has the command), "dev" without it.
- API on the app's own address (`travel-heatmap` b4929b0, live 2026-11-04): `API_URL` = `<WEB_ORIGIN>/api`. A
  relative `API_URL` (the web's `/api`) is refused with the config error screen. Update the `FINDME_DEV_CONFIG`
  secret if it still holds the `execute-api` address (that one keeps working until API Gateway is replaced).
- **Sign-in fixed on devices** (2026-11-04): Cognito speaks `application/x-amz-json-1.1`, which dio neither encodes
  (it sent the body form-encoded → `SerializationException`) nor decodes (every error read as "HTTP 400", and a
  right password failed too). `cognito_api.dart` now sends and reads JSON text itself; the auth tests use Cognito's
  real content type and check the bytes on the wire. A wrong login on the emulator says "Sai email hoặc mật khẩu.";
  a real account has not been tried yet.
- **Sparse and off prints on Android = power saving** (owner's Samsung, 2026-12-08, 🐞 GPS tab): with the screen off
  the phone gave tower fixes (acc 20-75 m, 300-400 m hops in 5 s) and nothing at all for 5-9 minutes; GPS-grade
  fixes (acc ~10 m) only with the screen on. Nothing in the app can override it. The tracker now warns
  ("Tiết kiệm pin: vị trí sẽ lệch" on the map chip and the 📍 sheet; `powerSavingProvider`, checked at GPS start
  and every minute). Android fixes every 5 s (was 10). **Not yet confirmed:** a screen-off walk with power saving
  off. Open: drop fixes that imply an impossible speed, so a tower hop becomes a gap instead of a wrong print.
- **🐞 debug console** in dev builds (`lib/core/debug/`, guide chapter 02): HTTP calls (masked paths, status, ms,
  error code; a tap shows the URL and both bodies, secrets as •••), Flutter / uncaught / map tile errors,
  the live broker's events, every GPS fix (accuracy, gap, distance, lateness; never the position; last 1000),
  environment. A second 🐞 tap closes it. In memory only, last 200; compiled out of prod. CI's `.ipa` has it too (`DEBUG_CONSOLE=true`, iOS has no flavors).
- **Map tiles on the owner's office network:** TLS to every `openstreetmap.org` host is reset (curl on the PC too;
  other tile hosts and the API work), so the map stays mostly grey there. Not an app bug; works elsewhere. Open
  question: a dev-only tile server override if the office network is where testing happens.
- 366 unit + widget tests pass (2026-11-11); `flutter analyze` is clean. Flutter 3.47.9 is installed at `C:\src\flutter`
  (not on PATH yet).
- **Runs on an Android emulator** (2026-11-04): SDK, NDK and emulator from zip files on `D:\Android` (no Android
  Studio, no admin; guide chapter 01 Step 3b). User env vars `ANDROID_HOME`, `ANDROID_AVD_HOME`,
  `GRADLE_USER_HOME` point there; virtual phone `findme` (API 35, WHPX acceleration). The dev debug APK built,
  installed and opened on the sign-in screen with `config/dev.json`. Not yet done: signing in and checking the map
  against the web, the integration test, any iPhone run.
- Pushed to https://github.com/thatwasmiu/findme (private) on 2026-11-03; first CI run not checked yet (Actions tab).

## Next steps

0. Tracker on devices (chapter 15 §5): emulator route + background, offline, `adb reboot`; then iOS CI (Actions →
   Run workflow on `feat/tracker`) to compile the Swift; then the iPhone relaunch test on a test account.
1. Owner: add `C:\src\flutter\bin` to PATH. Start the emulator (`D:\Android\Sdk\emulator\emulator.exe -avd findme`),
   then `flutter run --flavor dev --dart-define-from-file=config/dev.json` and sign in. Shortcut on the owner's PC:
   `dev.bat` in the repo root (gitignored, this PC's paths): `dev emu`, `dev run`, `dev build`, `dev install`,
   `dev check`, `dev test`, `dev gen`, `dev doctor`.
2. `config/dev.json` is filled in (from the web's `config.json`; `API_URL` = `WEB_ORIGIN` + `/api`).
3. Compare with the web on the same day: paw colours and sizes, stop sizes, tile tint, wording.
4. `flutter test integration_test --flavor dev --dart-define-from-file=config/example.json` on the emulator.
5. Check the first CI run on GitHub (Actions tab); the iOS job runs on pushes to main.
6. iPhone without a Mac: add the `FINDME_DEV_CONFIG` secret (chapter 12), run the iOS job, download
   `findme-unsigned-ipa`, install with Sideloadly using a second Apple ID (chapter 14 A2). The CI `.ipa` step
   (release build + packing) has never run yet; its first run is the test.

- Push notifications (chapter 22), 2026-12-18, merged 2026-12-19 (PR 12). Needs the server's
  `claude/fcm-push` (travel-heatmap) deployed and the Firebase values in `config/*.json` and `FINDME_DEV_CONFIG`.
  Not tried on a phone yet. iOS has no push until an APNs key and the capability exist.

## Known gaps / decisions left open

- The `flutter` wrapper hung in this shell on 2026-11-03 (a `git log` behind it waited on a pager). Workaround that
  worked: `C:\src\flutter\bin\cache\dart-sdk\bin\dart.exe` with `FLUTTER_ROOT=C:\src\flutter` for `pub get`,
  `run build_runner`, `analyze`, and `… flutter_tools.snapshot test` for tests.
- Viewing a past range, shown friends are not refreshed (same as the web); pick Hôm nay to follow them.
- iOS has no dev/prod schemes (needs a Mac) and has never been built; CI's macOS job is the first check.
- iPhone UI lag (2026-11-14): Ferr's endless hop repainted the whole map (tile colour filter + every paw
  print) each frame; now in its own `RepaintBoundary`. Still a bit laggy with him on screen (2026-11-24): Impeller has
  no raster cache, so each hop frame re-rasters the map anyway, and each paw's white glow was a `MaskFilter.blur`
  (one offscreen pass per print). Glow is now a white outline. Not yet checked on the iPhone. If still laggy: draw the
  prints with `drawAtlas` from one pre-rendered paw, or let Ferr rest between hops.
- iOS privacy manifest `ios/Runner/PrivacyInfo.xcprivacy` added (chapter 13; `feda214`, `271e535`, pushed 2026-11-12, so the
  iOS CI job on main is its first build); not yet seen in an Xcode privacy
  report. Privacy policy link under the welcome card opens `<WEB_ORIGIN>/privacy.html` (page lives in travel-heatmap
  `web/public/`, live 2026-11-25; only on the signed-out screen). Manifest now also lists other user content
  (pin notes, bag items); Play Data safety answers in `docs/guide/play-store-location.md` §6 match it. Store release
  still lacks: the upload key in CI secrets (chapter 26), signed iOS CI upload, a reviewer demo account.
- System font instead of the web's Nunito (chapter 13 says how to add it).
- Taps on stops / prints / friends show a SnackBar, not a map popup.
- In a widget test, the share sheet's ✕ was not found by its screen-reader label "Đóng" (found by text instead);
  worth checking with TalkBack on a device.
