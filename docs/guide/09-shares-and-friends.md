# 09. Share links and friends

## 🔗 Share links

Files: `lib/features/shares/` (`data/shares_repository.dart`, `presentation/shares_sheet.dart`). Web twin:
`SharePanel.tsx` and the share functions in `api.ts`.

The sheet opens from the top bar's gold **Chia sẻ** button. It has the game panel look (guide 03): the new-link form
in one panel under a "Link mới" plate, then each link as its own panel under "Link đang chia sẻ", with a green gem
while the link works, gold **Sao chép** and a red-rimmed **Thu hồi**.

- **Create:** a name (1–40 characters), an expiry (1 giờ / 1 ngày / 7 ngày / Chọn ngày), and optionally "Cho xem cả
  đường đi 🐾" from a chosen day until today.
- **Trips a link shows** ("Chuyến đi được xem", for a new link and under Sửa): one button, **Chọn chuyến đi** (or
  "Đã chọn 2 chuyến"), with the picked names under it. It opens a gallery (`trip_picker.dart`, `TripPicker`): a card
  per trip, the running one first, then the newest; tap a card to pick or drop it, **Xong** to keep the pick, ✕ to
  change nothing. More than 6 trips add a search box. Under Sửa the pick saves when Xong changes it. This replaced
  one checkbox per trip, which grew into a long list.
- **Each link:** remaining time ("còn 25 phút"), **Sao chép** (copies the link), **Gửi** (opens Android's / iOS's
  share sheet), **Sửa** (opens the link's settings: Hết hạn sau, the trips it shows, and Cho xem thêm with
  Túi đồ 🎒 and Ảnh chia sẻ 🖼️, each asking first when turned on), **Thu hồi** (asks first).
- **Expired links** show "đã hết hạn", lose Sao chép/Gửi, and offer **Gia hạn** and **Xoá**.

The link is `WEB_ORIGIN/s/<id>` and opens the **web** share page: the person you send it to does not need the app.
That is why `WEB_ORIGIN` is in the config ([chapter 02](02-running-the-app.md)).

### PIN and the 24-hour cap (2026-12-24)

Every link has a 6-digit PIN the server makes (`Share.pin`). The link's panel shows "Mã PIN: 042917" under its
times; **Sao chép** and **Gửi** put that line under the link, so whoever you send it to gets both. The web page asks
for the PIN before it shows anything (travel-heatmap chapter 12 §9). Ten wrong PINs lock the link for good
(`Share.locked`): the panel says so and offers only **Thu hồi**.

A link now ends 24 hours after it was **made**, renewals included (`Share.lastEnd`). Under Sửa, Hết hạn sau shows
only the choices that still add time, else "Link này đã dùng hết 24 giờ…". Links made before PINs stopped working
when the server was deployed; make a new one.

### Limits (2026-11-30)

A link lives at most 24 hours (1 giờ / 1 ngày, or a time within a day); an expired link is gone on the server, so the
app only offers Xoá. A free account has at most 3 live links and 10 friends (pending requests count); over that the
server answers 409 `limit` and the sheets say so.

## 👥 Friends

Files: `lib/features/friends/` (`data/friends_repository.dart`, `presentation/friends_controller.dart`,
`presentation/friends_sheet.dart`). Web twin: `useFriends.ts`, `FriendsPanel.tsx`, `friendsApi.ts`.

- Your **friend code** with Sao chép; type someone's code to send a request (if they already asked you, you become
  friends at once).
- **Lời mời đến:** Đồng ý / Từ chối. **Đang chờ:** Huỷ. **Bạn bè:** last seen ("thấy 3 giờ trước" or "chưa thấy hôm
  nay"), **Hiện trên bản đồ**, **Xoá bạn** (asks first).
- The 👥 button shows a badge with the number of incoming requests.

Refresh rhythm (same as the web): the list every 60 s. Shown friends' prints and positions come with your own trail in
the one `/track` request a minute (chapter 06), and right away when you switch a friend on; a friend the server leaves
out of the answer (no longer a friend) drops off. Paused while the app is in the background. Which friends are
shown is remembered on the phone (`shared_preferences`); a removed friend disappears from the map by itself.

Tests: `test/features/shares/` and `test/features/friends/`.

Next: [10. Testing](10-testing.md).
