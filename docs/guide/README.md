# Find Me mobile: learning guide

A step-by-step guide to the Find Me Flutter app (Android + iOS), written for someone who knows the web app
(`travel-heatmap/web`) but has never built a mobile app. Read the chapters in order the first time.

| # | Chapter |
|---|---|
| 00 | [Flutter for web developers](00-flutter-for-web-devs.md): what Flutter is, how it maps to React |
| 01 | [Install the tools on Windows](01-install-tools-windows.md): Flutter, Android Studio, emulator, VS Code |
| 02 | [Running the app](02-running-the-app.md): config files, dev/prod builds, hot reload, debugging |
| 03 | [Project structure](03-project-structure.md): folders, layers, Riverpod, how a request travels |
| 04 | [Sign-in](04-auth.md): Cognito or Firebase, Google, and secure storage |
| 05 | [The map and paw prints](05-map-and-paws.md): layers, Ferr's outfits, trail styles, looks of your own, map pictures, map styles |
| 06 | [Date filter and live refresh](06-date-filter-and-live-refresh.md) |
| 07 | [Trail panel](07-trail-panel.md): day diary, top places |
| 08 | [Replay](08-replay.md) |
| 09 | [Share links and friends](09-shares-and-friends.md) |
| 10 | [Testing](10-testing.md): unit, widget, integration |
| 11 | [Code generation, lints, formatting](11-codegen-lints-format.md) |
| 12 | [CI with GitHub Actions](12-ci.md) |
| 13 | [Later: iOS without a Mac, signing, App Store and Play Store](13-later-ios-and-store-release.md) |
| 14 | [Store accounts and app IDs](14-store-accounts-and-app-ids.md): free Apple ID, free 7-day iPhone install (Mac or Sideloadly), Apple Developer Program, APK, Google Play |
| 15 | [Background tracking](15-background-tracking.md): Find Me replaces Overland; foreground service, significant location change, the upload queue, first Swift/Kotlin code, Google Play's location rules |
| 16 | [Photo pins](16-photo-pins.md): pictures and videos on the map, kept by Look Back; a cookie by hand, tus uploads, HLS video |
| 17 | [Home-screen widget](17-home-screen-widget.md): widgets, RemoteViews, drawing a map picture in Dart |
| 18 | [The bag and your avatar](18-bag-and-avatar.md): 8 pockets friends open, pictures with Look Back receipts, cropping in `dart:ui` |
| 19 | [Trips](19-trip-mode.md): named, timed trips beside recording; the 🧳 sheet; a Quick Settings tile, a widget button and an alarm talking to Dart |
| 20 | [Live positions over MQTT](20-live-mqtt.md): publish each new fix to the owner's broker; `/ingest` every 1 min moving, 5 min still |
| 21 | [Debugging a real phone](21-debugging-a-real-phone.md): adb over Wi-Fi, logs, crash vs freeze, memory, the Dart stack of a frozen app, GPS and permissions, Sentry: crashes, slow screens, hidden failures |
| 22 | [Push notifications](22-push-notifications.md): trip ended and link expired notices through FCM; config without google-services.json; sign-out order |
| 23 | [Languages](23-languages.md): Vietnamese and English; `Strings` in `lib/core/l10n`, the global `s`, the account sheet's switch, Android's `strings.xml` |
| 24 | [Plan pins](24-plan-pins.md): ⚑ on the map plans stops by day; gold flags, the Kế hoạch tab, offline edits sent later |
| 25 | [Check-ins](25-checkins.md): the ✅ button (a point in your trail, then today's count), pin pictures count, 🔥 streak, evening reminder; the service is on Google Cloud |
| 26 | [Updates through Google Play](26-play-internal-testing.md): CI signs a release `.aab` of Find Me Dev and uploads it to internal testing; upload key, secrets, service account, testers |
| 27 | [Nearby buzz and together moments](27-nearby-and-together.md): a notification when a ticked friend comes within 500 m (read on the live connection, all on the phone); 🐾 Đi cùng keeps a moment when both tap |
| 28 | [Update prompt from Google Play](28-in-app-updates.md): Play's own "Update available" box when a newer Play build is out; download in the background, then Restart |
| 29 | [Voice calls](29-calls.md): friends call each other, and someone with your share link can call you; WebRTC, ringing with the app closed, what Play Console asks for |
| 30 | [Stores on the map](30-map-stores.md): places the admin puts on the map; a card, then the store's web page inside the app, which gets nothing from Find Me |

Every command and config key in one place: [cheatsheet.md](cheatsheet.md).
