# 30. Stores on the map

A store stands for a real place, like the shogi club on that street. A tap on its marker shows a card with its name and
website; **Mở** opens its web page inside the app. Only the admin places stores, on the web (`/admin` → **Cửa hàng**;
server side: travel-heatmap chapter 36). A new game or shop needs no app release.

## How it works

- `StoresController` shows the list kept on the phone (`findme.stores`), then reads `GET /stores`. Back in the app it
  reads again when the last good read is 10 minutes old. Any failure, also a server without stores, keeps the list and
  says nothing. Signing out clears it.
- `MapStore.tryParse` drops a store it can't use (a link that is not https, a spot off the map) without losing the rest.
- Markers lie under your stops, plans, photos, friends and Ferr, so those take the tap first. None during a replay.

## The page is someone else's

- It gets the store's link and nothing from Find Me: no token, id, position, extra header or JavaScript channel.
- The bar always shows the website the page is on **now**, so a page that sends you elsewhere can't pass for the store.
- `storeLink` decides each address: https stays, `tel:` and `mailto:` go to the phone, everything else is refused.
- Camera and microphone are refused (`onPermissionRequest`). Android also refuses location. **On iPhone, WebKit asks the
  person itself** when a page wants the location, and the plugin has no way to refuse for them.
- ← and Android back walk the page's history and then leave; ✕ always leaves. Leaving stops the page (its sound too).
- A file Android can only download (a PDF menu) opens in the phone's browser (`StorePage.decide`).
- Signing out clears the WebView's cookies, so the next person is not signed in to a shop as the last one.
- A game for iPhone must draw its own dialogs: `alert()` and `confirm()` do nothing there.

## Try it

1. `flutter test test/features/stores`
2. With a store shown at `/admin`: close the app fully, open it, tap the store, **Mở**.
