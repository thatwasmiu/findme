# Chapter 19: Trips

> Rewritten 2026-11-30 (travel-heatmap trips-and-sharing step 2; its guide chapter 22 has the server). The old
> "Luôn bật / Chỉ khi đi" mode is gone: recording and trips now live side by side. Step 4 (2026-12-01): live
> location, recording and trips are three independent switches (chapter 15); a trip no longer turns recording on.

## What it is

- **Vị trí trực tiếp** and **Ghi hành trình** (the map's 📍 and the red ⏺ / ■ above it, or the 📍 sheet switches, chapter 15): your live position for the friends you
  chose, and your own trail (no end; nobody else sees it as a route).
- **A trip**: a named window that others can be given. The round 🧳 above 📍 (or the Quick Settings tile, or the widget's ⏺)
  starts one with a preset (15 phút · 1 giờ · đến tối nay · đến khi tắt) and an automatic name like
  `Chuyến đi 30/11 14:05`. While it runs GPS is on and its fixes are uploaded, whatever the switches; when it ends,
  GPS keeps going only for live or record, uploads only for record. On the map: 📍 (a share-location pin) turns live on (a second tap turns recording and live off, never a trip); the
  red ⏺ appears while live is on and starts recording, red with a white ■ while it records (tap to stop); while it
  is off, "Ghi lại vị trí" shows beside it for 4 seconds when it appears and after recording stops; 🧳 shows
  its name beside it for 4 seconds when the map opens and when a trip starts or ends: "Bắt đầu chuyến đi", or
  "Kết thúc chuyến đi" while a trip runs (gold then; tap to end). Screen readers always hear the name.
- **Chuyến đi** (top bar, a folder icon; not 🧳, which on the map starts a trip; the sheet is "🗂️ Các chuyến đi"): your trips, a row each;
  the running one on a card of its own with Kết thúc. Tap a trip (⋮ on the running one) for its numbers, album, Đổi tên and
  Xoá. The yellow "Tạo từ hành trình đang xem" opens a sheet that makes a trip from the range on the map: its name, and
  a line that says who will see it.
- **Who sees new trips**: **Cả chuyến đi mới** on a link (new, or under Sửa) and in a friend's **Chia sẻ** panel. Ticked,
  they get every trip made from then on, also the ones started with 🧳, the tile or the widget. Kept on this phone
  (`TrackerStore.lastLinks` / `lastFriends`), where trips start. An expired link or a former friend drops out by itself;
  when the server refuses a trip because of one, only that one is forgotten.
- **Share links** (🔗): pick the trips a link shows, plus "Ảnh chia sẻ" and "Túi đồ".
- **Friends** (👥, step 3): each friend row shows what they give you (🧳 trips, 🖼️, 🎒) and a **Chia sẻ** panel for what
  they see of you: Vị trí trực tiếp, Chuyến đi được xem, Ảnh chia sẻ, Túi đồ (default: only the live position). **Cả
  chuyến đi mới** there gives them new trips too.

## How it works

- `lib/features/trips/`: `TripsRepository` (`GET/POST /trips`, `PATCH` end / rename, `DELETE`), `TripView`,
  `autoName`, and the 🧳 sheet.
- The tracker (`tracker_controller.dart`) keeps `tripId` and `tripUntil` beside the `live` / `record` switches;
  `_apply()` turns GPS, the live sender and the queue on or off after every change. The trip ends on its own end (alarm, each fix, upload tick), on `/ingest` answering
  `runningTrip: null` to points sent during it, on app open when `GET /trips` no longer lists it as running, on Kết thúc,
  or on signing out (on the server too).
- **GPS first, then the server.** A start or an end, online or not, goes into one queue (`findme.tripPending`), sent in
  order, one at a time: at once, else before a later upload or when the app opens. The trip is `pending` until the
  server gives its id; a start whose own end has passed meanwhile is dropped. Points do not wait for the queue: the
  server keeps them, trip or not.
- **A start whose answer was lost** may run on the server all the same. Sent again it is told `running`, and the phone
  takes that trip when the name is its own. Ended before that, the queued end finds it by its name. A running trip this
  phone knows nothing of (signed out, reinstalled) is ended, so the new one can start.
- **A running trip's end cannot move** (the server has no call for it): the 📍 sheet offers the presets only while no
  trip runs.
- **Tạo từ hành trình đang xem** takes a range that reaches today up to a minute ago: the server refuses an end in its
  future, and the phone's clock may run ahead.
- Android's tile and widget always offer trips (`TripBridge.tripMode` is always true).

## Speed and distance (2026-12-24)

While a trip runs, one short line under the top bar shows the speed now and how far, so a small phone keeps its map. A
tap opens it (`tripNumbersOpenProvider`): the speed on a gold plate, how far, how long, the average and the top speed;
another tap folds it. Ending the trip on the map says the totals once in the bar at the bottom. In "🗂️ Các chuyến đi" this
phone's running trip shows the same numbers by itself; any other trip shows them when you open it.

- **Counted on the phone** (`tracker/domain/trip_meter.dart`): `TrackerController._onFix` adds each fix of the running
  trip to `TrackerState.meter`. Nothing new is sent, and friends and links do not see it. `Fix.speed` is the GPS's
  own speed: used here only, neither queued nor uploaded.
- **What counts as a move**: at least 5 m and further than the fix's accuracy from the last counted spot, so standing
  still adds nothing. A rough fix (over 25 m, Wi-Fi) has to be twice its accuracy away, and one that would need over
  250 km/h is ignored; the next GPS fix then measures from the last good spot, so no distance is lost.
- **Speed now** is the GPS's, else distance over time. The GPS sends nothing while you stand still (10 m filter), so
  after 15 to 30 s with no fix it shows 0.
- **Average** is over the time on the move (1.8 km/h and up): a coffee stop does not pull it down. **Top** needs two
  fixes in a row at that speed, so one stray reading never makes it.
- **Kept** in `findme.tripMeter` after every move, so the numbers survive the app closing or the phone restarting. A
  trip that was already running when this version is installed starts counting at 0 km, with its clock right.
- **A finished trip** is worked out from `GET /track` for its window, with the same rules, when you open it (once while the sheet is open). The
  server's trail is smoothed and thinned, so it can come out a little shorter than what the phone showed on the way.

## Trip albums (📖, 2026-12-19)

A trip with photos or videos of yours gets **📖 Làm album** (or **📖 Album** once it has one, marked on its row) when you open it in "🗂️ Các chuyến
đi". The sheet (`lib/features/trip_albums/presentation/trip_album_sheet.dart`) sets the album's name (30 characters,
what the cover shows), its style (Scrapbook, Manga, Bức tường), which pictures go in (tap to leave one out, hold for
the cover ⭐), captions (each pin's name and note) and the journey page. **Tạo album** / **Cập nhật album** asks Look
Back to build it; it then opens in the app.

- **Where it lives**: Look Back (`look-back`, `findmeTripAlbums.ts`, spec
  `docs/superpowers/specs/2026-12-19-findme-trip-albums-design.md` there). One album per trip, per account; its
  pictures stay your pins' pictures, so deleting an album never deletes a picture. Deleting a trip deletes its album.
- **The calls**: `TripAlbumsRepository` on the pins session (`/lb/api/findme/trip-albums`): `GET` the list, `PUT
  /by-trip/<trip id>` with the trip's window and the settings, `DELETE`. The settings keep the pictures you **left
  out**, so "Cập nhật album" on a running trip takes in the new ones.
- **The viewer**: `TripAlbumScreen`, a WebView (`webview_flutter`) on Look Back's own address,
  `<LOOKBACK_URL>/fm/<album id>#t=<ticket>`: a fresh 60-second ticket from `/media-ticket` in the fragment (never sent
  in a request), which Look Back's page swaps for its cookie. It stays on that address; any other link opens in the
  browser.
- **If Look Back is down**: nothing in recording, live, the map, trips or shares calls it. The list is read on its
  own, with a 10-second limit, and any failure only hides 📖. The sheet says "Không kết nối được Look Back" if it
  fails there.
- **Config**: `LOOKBACK_URL` in `config/*.json` (https). Empty = no 📖 at all.
- **Map pictures** (on by default, "Bản đồ từng nơi và cả chuyến đi"): before Look Back builds the album,
  `MapCaptureScreen` shows each map on screen, one after the other (the whole route when the trip has two places or
  more, then each place, 12 at most), waits about 2 seconds for its tiles and keeps a picture of it. The picture has
  no credit drawn in (since 2026-12-21): Look Back puts "© OpenStreetMap contributors" at the foot of every album page
  that holds a map, and the capture screen shows the credit under the map while it is on screen. Ship Look Back's
  change first, or new albums have no credit. Taking the maps on the phone follows OpenStreetMap's tile policy: tiles someone is looking at are fine,
  fetching them elsewhere in bulk (for example on Look Back's server) is not. The pictures go up as role `map`
  (`TripAlbumsRepository.uploadMap`, the bag's upload path) and their ids go with the build; each place's map leads
  its pictures, the route map is the journey page. "Bỏ qua bản đồ" keeps what was taken so far. A rebuild takes new
  maps and Look Back drops the old ones. Taking the picture itself was not checked in tests (it needs the real
  engine).

