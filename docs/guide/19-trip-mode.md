# Chapter 19: Trips

> Rewritten 2026-11-30 (travel-heatmap trips-and-sharing step 2; its guide chapter 22 has the server). The old
> "Luôn bật / Chỉ khi đi" mode is gone: recording and trips now live side by side.

## What it is

- **Recording** (📍 sheet switch): the phone records your trail for you, no end. Nobody else sees it as a route.
- **A trip**: a named window that others can be given. ▶ above 📷 (or the Quick Settings tile, or the widget's ⏺)
  starts one with a preset (15 phút · 1 giờ · đến tối nay · đến khi tắt) and an automatic name like
  `Chuyến đi 30/11 14:05`. If recording was off, the trip turns it on, and turns it off again when it ends.
- **🧳 Chuyến đi** (top bar): your trips — Kết thúc, Đổi tên, Xoá — and "Tạo từ hành trình đang xem" to make a trip
  from the range on the map. The links ticked there ("Link được xem chuyến đi này") get every new trip, also the ones
  started with ▶, the tile or the widget.
- **Share links** (🔗): pick the trips a link shows, plus "Ảnh chia sẻ" and "Túi đồ".
- **Friends** (👥, step 3): each friend row shows what they give you (🧳 trips, 🖼️, 🎒) and a **Chia sẻ** panel for what
  they see of you: Vị trí trực tiếp, Chuyến đi được xem, Ảnh chia sẻ, Túi đồ (default: only the live position). The
  🧳 sheet's "Bạn được xem chuyến đi này" picks friends for new trips, remembered like the links.

## How it works

- `lib/features/trips/`: `TripsRepository` (`GET/POST /trips`, `PATCH` end / rename, `DELETE`), `TripView`,
  `autoName`, and the 🧳 sheet.
- The tracker (`tracker_controller.dart`) keeps `tripId`, `tripUntil` and whether the trip started recording
  (`tripStartedTracking`). The trip ends on its own end (alarm, each fix, upload tick), on `/ingest` answering
  `runningTrip: null`, on app open when `GET /trips` no longer lists it as running, or on Kết thúc.
- Offline start: GPS starts with the end worked out on the phone; the `POST` is sent before the next upload, and
  dropped if the trip's own end has passed meanwhile. Offline end: retried the same way.
- Android's tile and widget always offer trips (`TripBridge.tripMode` is always true).
