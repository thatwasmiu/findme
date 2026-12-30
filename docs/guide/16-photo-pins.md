# Chapter 16: Photo pins

The app's copy of the web's photo pins (`travel-heatmap`, chapter 20 of its guide, up to 24f0c21). Press the pink 📷
on the map: the app finds where you are, and you take a photo **there**. No location, no pin; no gallery, no video for
new pins. Pins show as photo bubbles whatever the date filter says. Tap one to reopen it, take more, or flip
**Chia sẻ** on a photo: then every friend sees it on their map, and every share link with **Ảnh** on shows it too
(on the web page the link opens).

The server side is **Look Back**, the separate album app, reached on Find Me's own address under `/lb`. Look Back
being away just means no bubbles on the map; a photo taken meanwhile waits on the phone.

## How the login works

The web browser keeps a cookie by itself. An app does not, so `PinsRepository` does it by hand:

1. `POST /media-ticket` with the normal Cognito token gives a ticket valid for 60 s.
2. `POST /lb/api/findme/session` with the ticket answers `Set-Cookie: fm_user=…`. The app keeps that value **in memory
   only**.
3. Every call to Look Back, every `Image.network` and the video player send it as a `Cookie` header.

The repository is rebuilt on every sign-in (`ref.watch(signedInProvider)`), so the next account starts with no cookie.
The cookie lives 12 hours; it is renewed after 6, or at once when Look Back answers 401.

If you know the web: this is what `credentials: 'same-origin'` was doing for you.

### Pictures and videos through the image host

Once Look Back has `MEDIA_IMAGE_HOST` set, `/lb/media/<id>/<file>` checks the cookie and answers **302** to a signed
link on another host, `https://<image host>/s/<place>/<exp>/<sig>/<id>/<file>` (videos: `MEDIA_VIDEO_HOST` if set),
valid 24–48 h. Without a host it answers 200 itself, as before. The app needs no code for either:

- `Image.network` (Dart's `HttpClient`) follows redirects and, crossing to another host, drops the `Cookie` header
  (`shouldCopyHeaderOnRedirect` in the Dart SDK's `http_impl.dart`). The signed link needs no cookie.
- The video player (ExoPlayer, `video_player_android`'s `HttpVideoAsset`; AVPlayer on iPhone) follows the 302 and
  reads segment names in the playlist against the **final** address. The signature covers `<place>/<id>`, every file
  under it, so `segment0.ts` under the signed prefix is allowed. ExoPlayer re-sends our headers, cookie included, to
  the image host; it ignores them.
- The picture cache is in memory and keyed by the `/lb/media/…` address we asked for, so the 24 h links never churn
  it. Nothing is cached on disk.
- Plain HTTPS to a new host: Android's default network rules and iOS's ATS allow it, there is no allowlist to edit.
- A 403 (link ran out) or 503 (traffic budget used up) from the host shows ⏳ / "Chưa mở được", like any failure.

Avatars (`/lb/api/findme/avatar/<id>`) and bag pictures (`/lb/api/findme/bag-image/<grant>`) are served by Look
Back's api directly and do not redirect.

## Where you are

`pinFixProvider` → `currentFix(GeoApi)` in `pins_controller.dart` (the web's `geo.ts`) answers one of three:

| `Fix` | When | The sheet says |
|---|---|---|
| `FixOk(lat, lon)` | a fresh high-accuracy reading | the name, the note, **📷 Chụp ảnh**; a 📍 on the map at the spot |
| `FixDenied` | permission refused (asked once if never asked) | "Cần quyền vị trí để ghim ảnh ở đây…" |
| `FixFailed('off' / 'error' / 'silent')` | location service off, GPS error, nothing within 20 s | "Chưa lấy được vị trí, thử lại nhé (…)" + **Thử lại** |

The name starts from a named stop within 100 m (`nameNear`). With none (tracking off), `GET /place-name?lat&lon`
asks Find Me: its cache, else its naming queue, so the app asks again every 3 s, 4 times. Typing first wins.

## Shared photos

- **The switch:** `PUT /lb/api/findme/media/<id>/shared {shared}` on your own photos (not videos). It flips at once and
  goes back with "Chưa làm được…" if refused. A bubble with a shared photo gets a 💗.
- **Friends' photos:** `FriendPinsController` asks `POST /pin-grant` (Find Me, a 15-minute pass naming your friends),
  then `POST /lb/api/findme/shared/session {grant}` (Look Back) which answers the pins with only their shared photos
  and a second cookie, `fm_shared_friends`. Pictures send both cookies. It asks every 5 minutes and when the app comes
  back, a new pass only when under a minute is left. No friends: nothing is asked. Bubbles show only for friends shown
  on the map, ringed in their colour; tapping opens a look-only card ("Ảnh của <tên> · …").
- **Share links:** "Cho xem ảnh đã chia sẻ 🖼️" when making a link, 🖼️ on an existing one; both ask first. The link
  opens the **web** share page (not ported to the app, owner's call 2026-11-12).

## Code

| File | Role |
|---|---|
| `lib/features/pins/domain/pin.dart` | Models (`Pin.sub` = a friend's), `Fix` + `geoMessage`, `mergePins` (64 px grid, nothing merges at zoom 19), `nameNear`. |
| `lib/features/pins/data/pins_repository.dart` | The cookies, calls to Look Back, `setShared`, `placeName`, `pinGrant`, `loadSharedPins`, tus uploads in 1 MiB chunks, going on from a saved address. |
| `lib/features/pins/domain/pending_photo.dart` | A photo not on Look Back yet; `Uploads.onto` puts them among the pins. |
| `lib/features/pins/data/upload_store.dart` | Those photos and their list on disk. |
| `lib/features/pins/data/upload_channel.dart`, `UploadWorker.kt` | Android's side: runs Dart when there is a connection. |
| `presentation/uploads_controller.dart`, `upload_boot.dart` | Sends them, on screen or without one. |
| `presentation/local_photo.dart` | How a photo on its way looks: ring, cloud or ❗. |
| `presentation/pins_controller.dart` | Your list. Polls every 5 s while a file is processing. Location (`pinFixProvider`) and camera as replaceable providers. |
| `presentation/friend_pins_controller.dart` | Friends' shared pins, every 5 min; `visibleFriendPins`, `grantDue`. |
| `presentation/pin_layer.dart` | Bubbles (friend ring, 💗). Reads `MapCamera.of(context)`, so it re-merges as you zoom. Bubbles shrink as you zoom out (`core/widgets/zoom_sized.dart`). |
| `presentation/add_pin_sheet.dart`, `pin_sheet.dart` | The two cards. Plain widgets in `MapScreen`'s `Stack`, not modal sheets: the map must stay draggable. |

**Why tus by hand?** It is three requests: `POST` to create, `PATCH` per chunk, `HEAD` to ask how far it got after a
dropped connection. A package would be more code to trust than the 40 lines it replaces.

**What the app does not have:** the public share page `/s/<id>`; a link opens in the browser. The per-pin link
(`/p/<code>`, `/lb/m/<code>`, "🔗 Gửi cho bạn") is gone from both apps.

## Packages

`image_picker` (the camera for pins, the gallery for the bag and avatar), `geolocator` (already there for the tracker) and `video_player` (HLS: ExoPlayer on Android, AVPlayer on iOS). iOS needs the three
`NS…UsageDescription` strings in `Info.plist`. Android needs no new permission: the camera opens through an intent.

## Photos go as the phone has them

The app does nothing to a photo before it uploads: no resizing, no converting, no thumbnail. The file from the camera
or the gallery goes to Look Back as it is (JPEG, PNG, WebP, or HEIC/HEIF from a gallery), and Look Back's worker turns
it upright, converts HEIC and makes the small versions people actually look at (a 400 px thumb, a 2048 px display
picture, an AVIF copy, a tiny blur). Until then the media reads `processing` and the pin card shows a placeholder; the
pins list asks again every few seconds while anything is processing (`pins_controller.dart`), so the picture appears
by itself, usually a few seconds after the upload ends.

Why: the phone stays quick and cool, there is one place that decides the sizes (Look Back's `processing/image.ts`),
and Look Back keeps the full original. The phone was already uploading the original anyway; the copies it used to make
(`client_files.dart`, removed) only added to what it sent.

Two pictures are still made on the phone, because they are not photos taken by the person: the avatar's square
crop (the framing they choose, `avatar_crop.dart`) and the trip album's map pictures (a capture of the map on screen).

## Photos go up in the background

A 3 MB photo took a minute and a half on a slow connection, with the 📷 card locked all that time. Now the card closes as
soon as the phone has the photo, and the sending goes on by itself.

1. **Kept.** `UploadsController.add` moves the camera's file out of the cache (which Android may empty) into the app's own
   `uploads/` folder and writes an entry in `queue.json`: where, name, note, whose. Both are left out of phone backups.
2. **Shown.** `Uploads.onto(pins)` puts it on the map from the phone's own file: a ring filling up (on its way), a cloud
   (waiting for a connection) or ❗ (refused). The pin card says which, with **Thử lại** and **Bỏ ảnh này**.
3. **Sent**, one photo at a time, each step written down before the next: the pin is made (`pinId`), the upload gets an
   address (`address`), the photo arrives (`mediaId`), the pins list shows it, and only then the phone's copy goes.
4. **Gone on with** after anything that stops it. `HEAD <address>` says how many bytes Look Back has; the rest follows.

| What happened | What the app does |
|---|---|
| No connection, server in trouble, 401 | Waits: 15 s, 30 s … 5 min while the app runs, and Android's worker beside it |
| The last answer got lost | Look Back has forgotten the address, so the pins list decides: photo there = done, else send again. No doubles |
| Half an upload older than 24 h | Look Back dropped it: starts over, same pin |
| Refused (quota, too big, type) | Stays with the reason until **Thử lại** or **Bỏ ảnh này** |
| The pin was deleted elsewhere | Says so; **Thử lại** makes a new pin in the same place |
| The pin is deleted here | Its waiting photos go with it, once Look Back deleted the pin |
| Sign-out, session lapsed | Stops. The photos stay on the phone for that account, the next person never sees them |
| Account deleted | They go too |

The day's check-in is counted when the photo **arrives**: a photo taken at 23:55 that arrives after midnight counts for the
new day.

### What runs when the app is closed

| | Android | iPhone |
|---|---|---|
| Another app in front, screen off | goes on | iOS stops it after a few seconds; goes on when the app is opened |
| Swiped away from Recents | the worker goes on, sometimes a little later | goes on at the next start |
| Phone restarted | the worker goes on once there is a connection | goes on at the next start |
| "Force stop" in Settings | nothing until the app is opened (Android's rule) | – |

**Android.** `UploadWorker` is a WorkManager job with one condition, a connection. It sends nothing itself. If the app's
engine is in memory it says `go`; otherwise it starts one without a screen on `photoUploads()` in `main.dart`. While the
job runs Android keeps the process awake, for 10 minutes at most, then stops it and runs it again later. Dart ends it with
`settled(left)`; `left: true` means "again later". That engine is not the tracker's: it has its own key in the cache, and
opening the app ends it, so there are never two senders.

Why not a foreground service? It would need a notification, a permission and a declaration with a video in Play Console
(`dataSync`). A job needs none of them, and a photo is small enough. Some phones (Xiaomi, Oppo…) hold jobs back to save
battery; the photo then goes when the app is opened.

**iPhone.** Uploads that iOS runs by itself (`URLSession` in the background) would need the sending rewritten in Swift.
Not done: there is no iPhone release yet.

If you know the web: this is what a service worker's Background Sync does.

## Test on a phone

**Photos in the background** (Android):

1. Take a photo: the card closes at once, the bubble shows the photo with a ring, then without.
2. Flight mode, take a photo: a cloud on the bubble. Flight mode off: it goes up within a minute or so.
3. Take a photo on 4G and swipe the app away at once. Two minutes later look on the website: the photo is there, once.
4. The same, but restart the phone instead.
5. With a trip recording: 3 again, and the trail has no gap.

**The rest:**

Needs Look Back (migrations 015–016) and Find Me (`/pin-grant`, `/place-name`, `pics`) deployed: neither is yet
(`travel-heatmap` HANDOFF).

1. Refuse location, tap 📷: the message, no camera, no pin. Allow it: a 📍 where you stand, **📷 Chụp ảnh**, a ⏳
   bubble, then the picture. With tracking off and no stop near, the name fills itself after a second or two.
2. Location service off: "Chưa lấy được vị trí… (off)", **Thử lại** after turning it on works.
3. Open the pin, flip **Chia sẻ** on: the bubble gets a 💗. On a friend's phone (you shown on their map): the bubble
   with your colour ring, look-only. Flip it off: gone for them within 5 minutes (on reopening the app at once).
4. Make a link with **Cho xem ảnh đã chia sẻ 🖼️**, open it in a browser: the shared photo. Turn 🖼️ off: gone within
   15 minutes.
5. Change the date filter: the bubbles stay. Zoom out: near ones merge and show a count; tap to zoom in.
6. Sign out and in as another account: none of the first account's bubbles, nor its friends'.

## Troubleshooting

| Symptom | Fix |
|---|---|
| No bubbles, no error | Look Back is away, the `/lb` route is not deployed, or the ticket secrets differ. Check `media-ticket` and `session` in the 🐞 console. |
| Bubbles stay ⏳ but the list loaded | The picture request failed; usually the `Cookie` did not reach `/lb/media`. |
| Pictures stopped after Look Back moved media to the image host | Open a `/lb/media/…` address with the cookie: a 302 to `https://<image host>/s/…` is right; a 403 from the host means its signing key differs from Look Back's `MEDIA_SIGN_KEY`. |
| Video spins for ever on iPhone | AVPlayer did not send the header with the segments. Not tested yet. |
| A photo still shows ⏳ for a while after uploading | The phone's small files were not used. 🐞 console: `client-result` 204 = used; 202 = Look Back refused them and made its own; no `client-files` calls at all = the phone gave up (slow, or switched off after two strikes). All three end in a ready picture. |
| `client-files` answers 413 | Something between the phone and Look Back caps bodies under 4 MB (CloudFront or the outer nginx). |
