# Google Play: background location (drafts)

What Play Console asks for because Find Me reads location in the background (chapter 15). These are **drafts**:
read them, adjust to how you actually run the service, host the privacy policy yourself, and submit. Play's rules
change; check the current pages in Play Console before submitting.

## 1. In-app prominent disclosure (done in the app)

Shown once, before any location prompt, the first time one of the three is turned on (the map's 📍 for live, its 🧳 for a trip, or a
switch in the 📍 sheet; `trackerDisclosed` in `lib/features/tracker/presentation/tracker_sheet.dart`):

> Find Me sẽ dùng vị trí của bạn ở chế độ nền, kể cả khi bạn đóng ứng dụng, chỉ cho những gì bạn bật: Vị trí trực
> tiếp (bạn bè bạn chọn thấy bạn đang ở đâu), Ghi hành trình (hành trình chỉ bạn xem) và Chuyến đi (bạn bè và link
> bạn chọn xem đường đi của chuyến đó). Khi đang dùng luôn có thông báo, và bạn tắt được bất cứ lúc nào.

Buttons **Không** (nothing is asked, everything stays off) and **Đồng ý** (then the system prompts follow).

The iOS purpose strings (`ios/Runner/Info.plist`) say the same: *When in use* names the three things; *Always* says
"chỉ cho những gì bạn bật" and that it can be turned off any time.

## 2. Background location declaration (Play Console → App content → Sensitive permissions)

**Core feature that uses background location (draft):**

> Find Me uses the user's location in the background, while the app is closed, only for the features the user
> turns on, each with its own switch: "Vị trí trực tiếp" shows their current position to the friends they choose
> (like a family locator); "Ghi hành trình" keeps their travel trail for themselves only; a "Chuyến đi" (trip) is a
> time-limited window whose route the friends and links they choose can follow. Nothing runs until the user turns
> one on, after an in-app explanation; each stops when turned off, a trip at its end, everything at sign-out. A
> notification is shown the whole time location is in use.

**Why foreground use is not enough:** friends see where you are now while the phone is in a pocket, and a trail or
a trip is a journey of hours; both must keep going with the app closed. Location is not used for ads or analytics.

## 3. Demo video (≤ 30 s, unlisted YouTube link)

Record on a phone or the emulator, in this order:

1. Open Find Me, tap the status chip above 📷: the **📍 Vị trí** sheet with its two switches and the trip presets.
2. Turn **Vị trí trực tiếp** on: the disclosure dialog appears; tap **Đồng ý**.
3. The system location prompt; then Settings → **Allow all the time**.
4. Back in the app: status **Đang chia sẻ vị trí**; leave the app; the notification **Find Me đang dùng vị trí** is
   visible; on a second phone signed in as a friend, the marker moves.
5. Turn it off: the notification goes away and the friend's marker clears.

## 4. Foreground service type (Play Console → App content → Foreground service permissions)

Type **location**. Draft: "Continuous location that the user turned on: sharing their current location with
chosen friends, recording their own trail, or a trip they share. The user sees a notification the whole time and
can stop it in the app."

## 4a. Microphone foreground service (voice calls, chapter 29)

The first build with calls adds the type **Microphone** to the same page. Play may hold the release until it is filled in.

- **What it does:** "Voice calls between two users. The microphone is used only during a call the user started or answered; a
  notification with Hang up is shown the whole time."
- **If it were interrupted:** "The other person would stop hearing the user when they leave the app."
- **Video:** call a friend, answer, press Home, show the notification, hang up from it.

Data safety: the sound is encrypted between the two devices and never stored, so no "Voice or sound recordings" are collected.

## 4b. Physical activity ("More accurate location", chapter 15)

The first build with this switch adds the permission `ACTIVITY_RECOGNITION`. Play's health policy names it among the permissions
that can carry health data, so Play Console may ask for the **Health apps** declaration (App content) before the release goes on.
Read the form as it stands then. Draft:

- **What it does:** "An optional switch, off by default. The app reads whether the phone is still, on foot or in a vehicle, and
  when the last step was, only to tell GPS drift from real movement. It has no health or fitness features."
- **Where the data goes:** "Read on the phone, kept in memory, never stored, sent or shared."

Data safety: nothing changes, because data that never leaves the phone is not "collected".

## 5. Privacy policy (done)

Live page: `travel-heatmap/web/public/privacy.html`, served at `<WEB_ORIGIN>/privacy.html` with the web deploy
(Vietnamese, covers location, account, pins/photos, bag, friends, share links). Linked from the web sign-in form and
the app's welcome screen. Paste that URL into Play Console → App content → Privacy policy and into App Store Connect.
When the app starts sending a new kind of data, update the page, `ios/Runner/PrivacyInfo.xcprivacy` and §6.

## 6. Data safety form (answers)

| Question | Answer |
|---|---|
| Does the app collect or share user data? | Yes, collects |
| Data types | **Location → Precise location**; **Personal info → Email address, Name, User IDs**; **Photos and videos → Photos, Videos**; **App activity → Other user-generated content** (pin notes, bag items); **App info and performance → Crash logs, Diagnostics** (Sentry, chapter 21 §12, §13; only in builds with `SENTRY_DSN`) |
| Shared with third parties? | No (AWS, Look Back and Sentry are service providers, which Play does not count as sharing; friends and link holders the user picks are the app's function, not sharing) |
| Processed ephemerally? | No (stored) |
| Required or optional? | Email, name, user ID: required (account). Crash logs, diagnostics: required (no switch in the app). Location, photos/videos, user content: optional (only when the user turns on live location, recording or a trip, pins, or fills the bag) |
| Purpose | App functionality (all); Analytics (crash logs, diagnostics); Account management (email, name, user ID) |
| Encrypted in transit? | Yes (HTTPS) |
| Can users request deletion? | Yes: in the app (👤 → 🗑️ Xoá tài khoản) or by email |
| Delete account URL (Data deletion section) | `<WEB_ORIGIN>/privacy.html` (its "Bạn có thể" list gives the in-app steps and the email) |

Keep this table, `ios/Runner/PrivacyInfo.xcprivacy` and the App Store Connect privacy answers saying the same thing.
