# 27. Nearby buzz and together moments

Two small friend features, ideas taken from location-sharing apps:

- **Nearby buzz.** In 👥, tick "Báo khi ở gần" on a friend who shares live location with you. While your own live
  location is on, Find Me also reads theirs on the same MQTT connection; when they come within 500 m, one
  notification: "🐾 Minh đang ở gần · cách bạn khoảng 300 m". All on the phone: no server sees anything new.
- **Together moments.** On a friend's card, tap 🐾 Đi cùng. They get a push asking them to tap it too; if they do
  within 30 minutes, one moment is kept for both of you. The card then shows "🐾 5 lần đi cùng · gần nhất 20/12".
  The server side is travel-heatmap chapter 32.

## 1. Where the code is

| File | Does |
|---|---|
| `lib/features/nearby/domain/nearby.dart` | `NearbyRule` (pure): who counts as near, when to tell again; `roundedM`, `readLive` |
| `lib/features/nearby/data/nearby_store.dart` | the ticked friends and their names, in shared preferences (`findme.nearby`) |
| `lib/features/nearby/data/nearby_notifier.dart` | shows the notification through `findme/notify` |
| `lib/features/nearby/presentation/nearby_watch.dart` | `NearbyWatch`: the 👥 switch, `sync` with the friend list, own fixes and friends' messages in, notifications out |
| `lib/features/tracker/data/live_sender.dart` | `WatchLink` (subscribe on the live connection) and `FriendWatch`; `LiveSender` subscribes after every connect |
| `android/.../NearbyBridge.kt` | the Android end: the "Bạn bè ở gần" notification channel, one notification per friend |
| `lib/features/together/` | `Moment`, `TogetherAsk`, `TogetherState`; the repository; `TogetherController` (load, tap) |
| `lib/features/friends/presentation/friends_sheet.dart` | the switch, the 🐾 Đi cùng button, the count line, the ask line, Furr's cheer |

Hooks elsewhere: `friends_controller.dart` (each refresh hands the friends who share live to `NearbyWatch.sync`),
`auth_controller.dart` (sign-out forgets the ticked list), `push_config.dart` + `map_screen.dart` (the `together`
push opens 👥 and reloads the moments).

## 2. Nearby: how it decides

The broker's pass already lets you read `live/<id>` for every friend who shares live with you (travel-heatmap chapter
23), so the phone just subscribes to the ticked ones. A friend who does not share live is refused by the broker:
nothing arrives, nothing breaks. `NearbyRule`:

- near = within **500 m**, both positions at most **10 minutes** old, neither blurrier than **200 m**;
- told once, a friend is told again only after going over **1 km** away **and** 3 hours later (walking along the
  edge of the circle never buzzes twice);
- an empty message (they turned Live off) forgets their position.

It works only while **your** live location is on (the live connection runs only then) and theirs is on. That is the
honest limit: without Live there is no position to compare. Battery: the connection is already open; reading a few
friends' messages costs next to nothing, and no extra GPS runs.

## 3. Together: how a moment is kept

`POST /friends/{id}/together` with your last known position (`Geolocator.getLastKnownPosition`: no prompt, no GPS
start; none = a moment without a place). If they asked you within 30 minutes, the answer is `200 {moment}` and Furr
cheers; otherwise `202 {asked}` and they get a push ("🐾 Minh nói hai bạn đang đi chơi cùng nhau…"). Tapping again
within 10 minutes sends no second push. `GET /friends/together` fills the cards when 👥 opens and when a together
push arrives: the count and last date per friend, and "Minh nói hai bạn đang đi cùng" on a friend whose ask is open
(their 🐾 button turns gold).

## 4. Trying it

1. Two phones (or a phone and the emulator), two friends who share live with each other, both with Live on.
2. Phone A: 👥 → tick "Báo khi ở gần" on B. Walk within 500 m (or, on the emulator, set the location next to B):
   one notification on A. Android 13+: notifications must be allowed (the app asks when push starts).
3. Phone A: 👥 → 🐾 Đi cùng on B. Phone B gets the push; tapping it opens 👥, B's card for A shows the ask; B taps
   🐾 Đi cùng: B sees Furr's cheer, A gets "🐾 Bạn và B".

ponytail: no iOS notification yet (`ChannelNearbyNotifier` does nothing off Android); tapping the nearby
notification opens the app, not 👥; the moments are listed only as a count and a date, not on the map.
