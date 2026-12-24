# 28. Update prompt from Google Play

When a newer build of Find Me Dev is on Play (chapter 26), the app asks Play itself and Play shows its own small
**"Update available"** box over the app. One tap on **Update** downloads the new build in the background while the
app stays usable; when it is done the app shows **"A new version of Find Me is ready." / "Đã tải xong bản mới của Find
Me."** with **Restart / Khởi động lại**, and the restart installs it.

This is Google's [in-app updates](https://developer.android.com/guide/playcore/in-app-updates), reached through the
`in_app_update` plugin. No server and no code of ours on the Kotlin side: Play's library does the asking, the
download and the install.

## When it asks

- When the app starts (after the first frame, so Play's box opens over the app), signed in or not.
- When the app comes back to the front, at most every 6 hours (`UpdateController.recheckAfter`).
- "No thanks" / closing Play's box: that build is not asked again for 2 days (`quietAfterNo`), kept in the shared
  preference `findme.updateDeclined`. A newer build asks at once.
- A build downloaded earlier whose Restart was never tapped: no box, just Restart again (also each time the app comes
  back to the front).
- If Play only allows its full-screen update page (not the small box), that page opens instead.

## When it does nothing (on purpose, quietly)

In-app updates only work on a copy **that Play installed**, for an account that may get the update (a tester on the
internal testing list). Everything else reads as "no update" and shows nothing:

- `flutter run`, CI's `app-dev-debug-apk`, any APK installed by hand (Play answers "app not owned").
- iPhone (no Play), a phone without the Play Store, no network.

## How to try it

1. Install Find Me Dev from Play (the internal testing link, chapter 26 Step 4), not an APK.
2. Run **Play release** for a newer commit, so Play has a higher version code than the one on the phone.
3. Wait until the Play Store app knows about it: open Find Me Dev's page in the Play Store app; when it shows
   **Update**, go back without tapping it. (Play can take a while to notice a new internal build; that page is the
   quickest nudge.)
4. Close and reopen Find Me Dev: Play's box appears. Tap **Update**, keep using the app, then tap **Restart** on the
   bar at the bottom.

## Where the code is

| File | What |
|---|---|
| `lib/features/update/data/play_updates.dart` | `PlayUpdates`: the plugin behind one small interface; Android only, never throws |
| `lib/features/update/data/update_store.dart` | the declined build and when |
| `lib/features/update/presentation/update_controller.dart` | when to ask, which box, `idle` / `busy` / `ready` |
| `lib/app.dart` | asks at start and on coming back; the Restart bar |

Tests: `flutter test test/features/update` (a fake `PlayUpdates`; never the real plugin).
