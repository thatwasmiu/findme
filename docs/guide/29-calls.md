# 29. Voice calls

Two kinds of call, voice only, two people:

- **A friend**: 👥 → ☎ on their card. Both need a build with calls.
- **Someone with your share link** calls you from their browser, when you turned on **Gọi được cho tôi** for that link
  (🔗, off by default). You can't call them back: the app shows no button for it.

The server side, the relay on the VPS and how to switch it on are travel-heatmap `docs/guide/35-calls.md`. Until the server says
`calls: true` in `GET /me`, the app shows nothing of this.

## What you see

- **Calling**: "Đang gọi…", then "Đang đổ chuông…" once their phone really rings (with a tone), then the time.
- **Being called**: the phone rings like for a phone call, also with the app closed: a notification with **Từ chối** and
  **Nghe máy**. 45 seconds, then a quiet "Cuộc gọi nhỡ".
- **During a call**: mute, speaker, hang up. The call is a small panel at the left edge, so the app stays
  usable; ‹ folds it to a gold tab (with the time) and a tap brings it back. Ringing and the end always show whole. The
  notification hangs up from anywhere. Held to the ear, the screen goes dark.
- **A link's call** says which link, and has **Tắt cuộc gọi từ link này** right there.
- A second caller hears "busy".

On a **locked phone**, Nghe máy asks for the unlock first. A page over the lock screen needs a permission that Google Play gives
only to calling apps, and the app's first screen is a private map.

## How it works

```
push (FCM, data only) ─> CallPushReceiver ─> RingService rings ─> Dart: the app's engine, or `callRing` without a screen
Dart ─ POST /calls/join ─> passes ─ broker call/<id>/b: "ring" ─> the caller sees "Đang đổ chuông…"
Nghe máy ─> MainActivity ─> Dart: microphone ─> offer ─> broker ─> the caller answers ─> sound (WebRTC)
```

- **`CallSession`** (`domain/call_session.dart`) is the whole call as plain Dart: no Flutter, broker or WebRTC in it, so every
  turn (missed, declined, network change, two phones ringing) is a test without a phone.
- The one who is rung makes the offer. When the sound stops for 2.5 s, a new offer looks for a new way (Wi-Fi → 4G); after
  25 s without sound the call ends.
- **Link calls go through the relay only**, whatever the server says (`relayOnly`): the viewer never learns your network
  address. Friends connect directly when they can, so a friend may learn it.
- **With the app closed**, `callRing` (in `main.dart`) only tells the caller that it rings and passes a Decline on. It never
  touches the microphone. Nghe máy opens the app, whose engine takes the call over.
- The microphone is asked for with the first call. `TalkService` (foreground service, type `microphone`) keeps it on when you
  leave the app; Android allows it to start only while the app is on the screen.
- During a call `TalkService` also keeps Wi-Fi from napping between packets, which makes sound late and choppy. From Android 14 on
  that works only while the screen is on.
- Nothing about a call is written on the phone or logged.

## New in the app

| What | Why |
|---|---|
| package `flutter_webrtc` 1.8 (brings `dart_webrtc`, `webrtc_interface`) | the sound: microphone, echo removal, encryption, finding a way through networks. Adds several MB per phone type to the build |
| `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS` | the microphone; earpiece or speaker |
| `FOREGROUND_SERVICE_MICROPHONE` | the call goes on when the app is left. **Google Play asks for a declaration** ([play-store-location.md](play-store-location.md) §4a) |

## iPhone

Calling out works in code, never built or tried. **Being called on a closed iPhone does not ring**: it is an ordinary notification
once the app has push at all. A real ring needs, from you: a paid Apple Developer account, the push capability and an APNs key;
and in the app PushKit + CallKit, not written yet.

## How to try it

1. Two phones with this build, both signed in, friends, each opened once.
2. App open on both: ☎. Then close the app on one and call it. Then lock it and call it.
3. During a call: switch Wi-Fi off on one phone. The sound should come back within a few seconds.
4. A link with **Gọi được cho tôi**, opened in a private browser window on a computer: **Call**.

A lot of echo: two devices in one room hear each other, on any calling app. Try from two rooms. A call starts at the ear (or in
a headset), and the speaker button makes it loud. Up to build 10101 every Android call started on the loudspeaker while the button
said off (`CallSession._openMic`).

**"Mạng yếu, đang nối lại…"** means that one side has heard nothing for about 7 seconds, not just a crackle. The broker's log shows
it too: a clean link call is 9 or 10 `signals`, each reconnection adds about 6.

If a closed phone doesn't ring: battery settings that "restrict" the app hold back its pushes (Samsung: Sleeping apps).
`adb logcat -s FindMeCalls` says when Android refused a service.

## Where the code is

| File | What |
|---|---|
| `lib/features/calls/domain/` | the messages, the types, `CallSession` |
| `lib/features/calls/data/` | the API, the broker connection, WebRTC (`call_media.dart`), Android's channel |
| `lib/features/calls/presentation/` | `CallsController` (the one call), `CallPanel`, and `CallLayer` with its gold tab |
| `lib/features/calls/call_boot.dart` | ringing with the app closed |
| `android/…/CallBridge.kt`, `CallServices.kt` | the push, the ringing, the notifications, the services |

Tests: `flutter test test/features/calls`.
