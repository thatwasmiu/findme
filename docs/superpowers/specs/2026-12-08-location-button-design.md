# Map location button (📍) design

2026-12-08. Small change, `lib/features/tracker/presentation/track_button.dart` and its test only.

## Why

The round ▶ above 📷 starts a trip, but it reads as "start recording", and recording / live location are hidden in
the 📍 sheet (chip tap or long press). The owner wants one obvious "location on" button, then recording and trip as
two visible buttons.

## Behaviour

- The round button shows 📍 (`Icons.my_location_rounded`): white when live is off, pink when live is on.
- Tap, live off: disclosure (once, as today) then `setLive(on: true)`, which asks the OS for location. If the phone
  still lacks "Luôn luôn" afterwards (`TrackerProblem.needAlways`), the 📍 sheet opens: it shows the red status and
  "Mở cài đặt".
- Tap, live on: recording off, then live off (owner, 2026-12-08: recording is an option of live). A running trip
  keeps going.
- Record button (44 px, above 📍) shows while live is on: ▶ starts recording, ■ (pink) stops it (owner,
  2026-12-08). It also shows if the sheet left recording on without live, so it can be stopped from the map.
- A trip is a different thing (named, timed, runs without live, also started by the tile and the widget): a round
  🧳 on top, same style as 📍 (owner, 2026-12-08). White: opens the preset picker; pink: ends the running trip. With
  no trip, "Bắt đầu chuyến đi" shows in a chip beside it for 4 seconds (when the map opens and after a trip ends).
  The countdown stays in the status chip.
- The status chip and a long press on 📍 still open the 📍 sheet. The sheet itself does not change.

```
     (Bắt đầu chuyến đi) ( 🧳 )
                         ( ▶ )
 (● Đang chia sẻ vị trí) ( 📍 )
                         ( 📷 )
```

## Approaches

- **A. 📍 only opens a menu of three toggles.** Nothing gated, but one more tap for everything.
- **B. 📍 turns on live, then record + trip appear (picked by the owner).** One tap to be visible to friends.
  Trade-off: from the map, recording without live takes two taps (📍 on, ⏺ on, 📍 off) or the sheet.
- **C. 📍 turns GPS on with nothing sent.** Battery and a notification for nothing. Dropped.

## Non-goals

No controller, API, tile or widget change: live, record and trips stay independent (tile and widget still start a
trip without live). Recording and a trip can always be stopped from the map.

## Calls made by the builder, not the owner

- "Show menu" on missing permission = open the existing 📍 sheet.
- 📍 off leaves a trip running.
- The 📍 sheet keeps its two independent switches.
