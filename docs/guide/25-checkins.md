# 25. Daily check-ins and streaks

Tap the round ✅ button above 📷 on the map: Find Me takes your position, sends it to your trail like one of the
tracker's points (`/ingest`), and counts today's check-in. A photo added to a pin counts too. Days in a row make a
streak (🔥 on a gold tab on the button), a missed day starts it again, and an evening push reminds you while today is
still open. The counting lives on Google Cloud, not AWS: travel-heatmap chapter 30 (`checkin/`).

## 1. Where the code is

| File | Does |
|---|---|
| `lib/features/checkin/domain/streak.dart` | `Streak` (streak, best, total, today, reminder hour) and `zoneOf`, the phone's offset (`+07:00`) |
| `lib/features/checkin/data/checkin_repository.dart` | the service's routes; `checkinRepositoryProvider` is null without `CHECKIN_URL` |
| `lib/features/checkin/data/checkin_point.dart` | the button's point: best one-shot position, then `/ingest` with the tracker's upload token |
| `lib/features/checkin/presentation/checkin_controller.dart` | reads the streak while signed in, `checkIn()`, `pinPicture()`, `setReminder()` |
| `lib/features/checkin/presentation/checkin_button.dart` | the map button and the failure texts |
| `lib/features/checkin/presentation/reminder_setting.dart` | in 👤: the streak line and Tắt / 19:00 / 20:00 / 21:00 / 22:00 |

Hooks elsewhere: `map_screen.dart` (the button, the cheer or the reason after a check-in, refresh when the app comes
back, the `checkin` push), `add_pin_sheet.dart` and `pin_sheet.dart` (a picture that uploaded counts),
`push_controller.dart` (the phone's FCM token also goes to the check-in service; sign-out drops it there),
`account_sheet.dart` (deleting the account deletes the check-ins first).

## 2. How a check-in goes

1. **The point.** `checkinFixProvider`: location on, permission, then up to 14 s of one-shot reads keeping the most
   accurate (stops at 20 m). `CheckinPoint.send()` uses the tracker's stored upload token when it belongs to this
   account, asks for one (`POST /me/ingest-token`) when there is none and keeps it for the tracker, and never sends
   while another account's tracking owns the phone. A refused token is replaced once.
2. **The count.** Only after the point is stored: `POST /v1/checkins {source: 'here'}`. The first of the day counts
   (the service's clock, your offset). A second one that day still saves the point and says you already checked in.
3. **A pin picture.** After `addFiles` or `uploadAll` with at least one file through, `pinPicture()` sends
   `source: 'pin'` in the background; a failure only leaves the streak as it was.

The service takes the zone as an offset (`+07:00`), so no time zone plugin is needed; summer time moves it and the
next call says so.

## 3. Config

`CHECKIN_URL` in `config/dev.json`, `config/prod.json` and the `FINDME_DEV_CONFIG` secret: the address the
travel-heatmap **Check-in** workflow prints. Empty or missing = no button, no reminder setting, no calls.

## 4. Check on a phone

- Tap ✅: "Đã check-in! Ngày đầu tiên…", the button turns gold, 🔥1. The trail gets a point where you are.
- Tap again: "Đã lưu vị trí. Hôm nay bạn đã check-in rồi…".
- Add a photo to a pin on a new day: 🔥 goes up without tapping ✅.
- 👤 → reminder 20:00; the next evening without a check-in, a push "Giữ chuỗi N ngày nhé".
