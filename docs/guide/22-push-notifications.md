# 22. Push notifications

The server sends a notification when a trip reaches the end you set, and when one of your share links expires
(chapter 27 of the server guide, `travel-heatmap/docs/guide/27-push.md`). This chapter is the phone's side.

## What happens

1. After sign-in, `PushController` (`lib/features/push/presentation/push_controller.dart`) starts Firebase and asks
   for permission once (Android 13+ and iOS show the system prompt).
2. With permission, it gets this phone's FCM token and sends it to the server: `PUT /me/push {token, platform}`.
   When FCM replaces the token, it sends the new one. The token is never logged.
3. Sign-out calls `DELETE /me/push` first (while the session still works), then drops the token at FCM. It waits at
   most a few seconds, so sign-out never hangs offline.
4. A tapped notification opens the right sheet on the map: **Chuyến đi** for a trip, **Chia sẻ** (the share links) for a link.
   One that arrives while the app is open shows a SnackBar with **Xem**.

On Android the notifications use the channel **Nhắc nhở** (made in `MainActivity.kt`), so you can turn them off in
the phone's settings without turning off the trip notification.

Every notification has the same small icon, Furr's face (`res/drawable/ic_notify.xml`). Android draws that icon from its
shape alone, in one colour, so it is a white face with holes for the eyes and stripes; the full-colour app icon would be
a solid blob. The colour behind it in the shade is `notify` in `res/values/colors.xml`. It is set in four places: the
manifest (pushes that arrive while the app is closed), `TripBridge.kt`, `NearbyBridge.kt` and `geolocator_source.dart`
(the location notification).

## Config: no google-services.json

The Firebase values come in through `config/*.json` like the API URL, so nothing secret or generated is committed.
They are made on the server side (travel-heatmap `firebase/README.md`): after the one-time Cloud Shell script, the
hand-started **Firebase** workflow in travel-heatmap, run with **apply** ticked, shows them on its run's **Summary**
page under **Firebase values**. The block for `config/prod.json` has the prod values; the block for `config/dev.json`
has the dev ones.

Add the six keys of each block to the matching file, next to the keys already there (mind the comma after the key
before them):

```json
  "LOOKBACK_URL": "…",
  "FIREBASE_PROJECT_ID": "findme-push-7k2q",
  "FIREBASE_SENDER_ID": "…",
  "FIREBASE_ANDROID_APP_ID": "…",
  "FIREBASE_ANDROID_API_KEY": "…",
  "FIREBASE_IOS_APP_ID": "…",
  "FIREBASE_IOS_API_KEY": "…"
```

These are public app identifiers, not secrets (the Firebase docs say the same). If any key for the platform is empty,
push is off and the app works exactly as before. `config/example.json` (used by CI when no secret is set) has them
empty.

For CI's dev APK, paste the whole new `config/dev.json` into the **repository** secret `FINDME_DEV_CONFIG` (findme →
Settings → Secrets and variables → Actions; it is not an environment secret here). Without it, CI builds without push.

Then build and install the app, sign in, and allow notifications when the phone asks. To try it, start a 1-hour trip
or make a share link that expires soon: the push arrives within about a minute of the end time (once the server side
is deployed with its `fcm` config).

## iOS

iOS push needs a paid Apple developer account: an APNs key uploaded to Firebase, and the Push Notifications
capability (an `aps-environment` entitlement) in Xcode. Neither is set up yet, so a sideloaded iPhone build gets no
token and simply has no push. Nothing else breaks.

## Tests

`test/features/push/` covers the config, the API calls, registering on sign-in and on token refresh, taps, and
sign-out (including a token that never comes). `test/helpers/push_fakes.dart` has a `FakePushService`; every test
gets `NoPushService` through `baseOverrides`, so no test touches Firebase.
