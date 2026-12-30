# 08. Replay

Files: `lib/features/replay/presentation/replay_controller.dart`, `replay_bar.dart`,
`lib/features/replay/domain/replay_math.dart`. Web twin: `ReplayBar.tsx` (`useReplay`) and `replayAll` in `App.tsx`.

## Three modes

| Mode | When | How it plays |
|---|---|---|
| Alone | no friends shown, or a past range | Print by print, 120 ms per print at 1× (at least 10 s), so long days don't rush |
| Together | friends shown **and** the range reaches today | By the clock, from the earliest print of anyone to the latest, in about a minute at 1×; you and every shown friend stand where you were at that moment |
| A friend's trip | **▶ Phát lại · n chuyến đi** on their row in 👥 | Print by print, in their colour; their marker walks (`startFriend`) |

One of **your trips** (🗂️ → a trip → **Phát lại**) plays Alone: the map's range becomes the trip's time, and stays after ✕.
A friend's trip is read with `GET /track?friends=<id>~<trip start>~` (the server sends only what they share) and cut to
the trip's window. The share page on the web has had its own replay button since links show trips.

While replaying, the top bar is replaced by the **replay bar**: ⏸/▶️, the current time, the span (`dd/MM HH:mm` when
it spans days), the speed (0,5× → 1× → 2× → 4× → 8×), ✕, and a slider to scrub. Ferr walks along the trail; the
map follows him when she nears the edge.

## The clock

The bar owns a **Ticker** (Flutter's per-frame callback, like `requestAnimationFrame`). Each frame it calls
`ReplayController.step(ms since last frame)`, which moves the position with `advance()`. If the phone's "remove
animations" accessibility setting is on, the replay jumps straight to the end (the web's `prefers-reduced-motion`).

Picking a new range or signing out stops the replay.

A frame must stay cheap: only the bar and one layer of the map (the walker and the friends, a `Consumer` in
`map_view.dart`) watch the position. `MapScreen` only watches whether a replay runs; `map_screen_test.dart` counts the
rebuilds.

Tests: `test/features/replay/`.

Next: [09. Share links and friends](09-shares-and-friends.md).
