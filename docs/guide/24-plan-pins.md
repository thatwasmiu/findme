# 24 — Plan pins

> Added 2026-12-19. The server side is travel-heatmap chapter 29 (table Itineraries, `GET /itineraries`,
> `PUT` / `DELETE /itineraries/{id}`).

## What you see

- **⚑ on the map** (bottom left, above ⌖): a card opens with a 📍 in the middle of the map; tap the map to move it. The
  place's name is filled in (a named stop close by, else the server's `/place-name`). Pick the plan (or ➕ a new one), the day (− / +), an optional time and a note, then
  **Thêm vào kế hoạch / Add to plan**.
- **The open plan on the map**: numbered gold flags (`PlanFlag`, slanted like the pills) joined by dashed lines, one
  line and one shade of gold per day. Straight lines: no road directions.
- **Tap a flag**: the same card for that stop: rename, change day, time or note, move it earlier or later among its
  day's stops, or remove it.
- **🗂️ sheet, second tab "📌 Kế hoạch / Plans"**: a row for every plan, **Tạo kế hoạch** above them. Tap one
  for its stops by day. **Xem tất cả điểm trên bản đồ / See all stops on the map** closes the sheet, shows the plan (one
  at a time) and zooms so every stop is in view (`fitToProvider`, `MapView._fitTo`). Also here: take it off the map,
  reorder, rename, delete; tap a stop to fly there.

## The code (`lib/features/plans`)

| File | What |
|---|---|
| `domain/plan.dart` | `Plan`, `PlanStop`, `byDay`, `route` (the order flags are numbered), `moveStop`, `newPlanId()`, `dayGold()` |
| `data/plans_repository.dart` | The three routes; 400 / 409 → `PlanError` (`limit`, `name`, `stops`, `id`) |
| `data/plan_store.dart` | The copy on the phone (`findme.plans`), for one account only; cleared at sign-out |
| `presentation/plans_controller.dart` | State + sync: every change shows at once, is saved on the phone, marked `dirty`, then sent; offline it waits for the next sync (app back in front, the next change). The server's list wins for plans not changed here |
| `presentation/plan_layer.dart` | `planLayers()`: the dashed lines and flags for `MapView`. Flags shrink as you zoom out (`core/widgets/zoom_sized.dart`) |
| `presentation/plan_stop_sheet.dart` | The map's card: `.add` (⚑) and `.edit` (flag) |
| `presentation/plans_tab.dart` | The Kế hoạch tab |

The phone makes plan and stop ids, so a plan made offline keeps its id when it reaches the server. Caps come from the
server: 5 plans on a free account (`limit`), 40 stops, days 1 to 14.

`ponytail:` last write wins. The same plan edited on two phones at once keeps the later save only.

## Tests

`test/features/plans`: the model (`plan_test.dart`), the controller with a fake server and phone store
(`plans_controller_test.dart`), and the flags, the add card and the tab (`plans_ui_test.dart`). Run with
`TZ=Asia/Ho_Chi_Minh flutter test test/features/plans`.
