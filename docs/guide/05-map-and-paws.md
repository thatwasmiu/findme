# 05. The map and paw prints

Files: `lib/features/trail/presentation/map_view.dart`, `furr_spot.dart`, `paw_layer.dart`, `lib/core/storage/prefs.dart`. Web twin:
`MapView.tsx`, `paws.ts`, `startView.ts`.

## flutter_map in one picture

`FlutterMap` is a stack of **layers** drawn on top of each other, bottom first:

```
FlutterMap
 ├─ TileLayer          OpenStreetMap tiles (pastel tint via ColorFiltered, like the web's CSS filter)
 ├─ PawLayer           your trail, in the style you picked (paw prints by default)
 ├─ PawLayer × N       each shown friend's paw prints, in their colour
 ├─ MarkerLayer        stops 🐾, friends' initials, Ferr
 └─ RichAttributionWidget  "© OpenStreetMap contributors" (required by OSM's rules)
```

Tiles need `userAgentPackageName: 'app.findme.mobile'` so OSM can identify the app (their usage policy).

## Paw prints: one painter, thousands of prints

A widget per print would be slow with thousands of prints. `PawLayer` uses a **CustomPainter**, Flutter's canvas
(the web's `<canvas>` in `paws.ts`):

- `MapCamera.of(context)` gives the current camera; `camera.latLngToScreenOffset()` turns lat/lon into pixels.
- Each print is rotated toward the next one (`bearing`) and shifted left/right alternately, like footsteps.
- Colour by local hour (`pawColor`): peach morning, pink afternoon, coral evening, lavender night. Friends: one colour each (`friendColor`, same hash as the web).
- Size by zoom (`pawSize`): 14 / 11 / 8 / 6 px.
- Prints more than 20 px off-screen are skipped.
- `shouldRepaint` skips redraws when a poll hands back the same trail (`samePoints`), saving battery.

## Ferr's outfit and the trail's style

👤 Tài khoản → **Trang phục của Ferr** and **Kiểu đường đi**. Both are kept on the phone (SharedPreferences
`findme.furrOutfit` and `findme.trailStyle`, the enum's name), change only what you see, and stay after a sign-out,
like the map style. Friends, share links and the website still show plain Ferr and paw prints: they would need the
server to carry the choice.

| File | Role |
|---|---|
| `lib/features/looks/domain/looks.dart` | `FurrOutfit` (each with its picture) and `TrailStyle`. The names are saved: add, never rename. |
| `lib/features/looks/data/looks.dart` | `looksProvider`: reads, saves, and has the home screen widget drawn again |
| `lib/features/looks/presentation/furr_picture.dart` | `FurrPicture`, used wherever the app shows Ferr |
| `lib/features/looks/presentation/looks_setting.dart` | The two pickers; the trail samples are painted by the map's own code |
| `trail_painting.dart`, `paintTrail` | Draws a trail in a style |
| `tool/furr/outfits.py` | Draws the outfits over Ferr's own picture |

- **Outfits** (Nón lá, Áo mưa, Phượt thủ, Nhà vua, Áo dài Tết) are finished pictures (about 25 KB each), not layers put
  together on the phone, so a dressed Ferr costs what plain Ferr does.
- **With a profile picture**, that picture stands on the map instead of Ferr, outfit or not. The picker says so; the
  outfit still shows in the top bar and in the home screen widget.
- **Trail styles**: paw prints, shoe prints, arrows, stars, flowers, a line. The colours stay the time of day in all of
  them. Friends' trails stay paw prints, one more way to tell yours apart.
- **The line** leaves a hole where nothing was recorded for over 10 minutes and you turn up over 200 m away; anything
  else would be a straight line through houses.
- **Speed**: every print is one path drawn twice, as the paws are, and the line is at most five strokes for the whole
  trail. Measured on a computer without a graphics chip (20,000 points on one screen), all of them drew faster than
  the paws: shoes 0.6×, flowers 0.7×, stars 0.4×, arrows 0.3×, the line 0.1×. Not measured on a phone.

A new outfit: a function in `tool/furr/outfits.py` (three small SVG drawings: behind him, on his body, on his head), a
line in `FurrOutfit`, a name in both `Strings`. A new trail style: a path in `trail_painting.dart`, a value in
`TrailStyle`, a name in both `Strings`.

## Looks of your own: characters, markers, prints, colours, sounds

👤 also has Nhân vật, Hình đánh dấu, Màu ứng dụng, Âm thanh (Android) and Toàn bộ giao diện. Like the outfit, all of it is
kept on the phone and seen only there; nothing is sent, and Android leaves `files/looks/` out of its cloud backup.

| File | What |
|---|---|
| `lib/features/looks/domain/looks.dart` | `Looks`: the character, outfit, trail and markers picked; imported ones by id and path |
| `lib/features/looks/data/import_store.dart` | The imported files, `files/looks/<kind>/<id>/`, and why a file is refused (`ImportProblem`) |
| `lib/features/looks/data/own_picture.dart` | Checks a picture and redraws it as a small square PNG |
| `lib/features/looks/data/print_sheet.dart` | An imported print as one image with a copy per colour of the day |
| `lib/core/theme/colours.dart`, `looks/data/colours.dart` | The app's colours, the check that words can be read, the colour file |
| `lib/features/looks/data/sounds.dart`, `SoundBridge.kt` | Own sounds for a friend nearby and for calls |
| `lib/features/looks/data/look_file.dart` | A whole look in one file: save, use, and back to the default |
| `tool/furr/characters.py` | Draws the buffalo calf, the duckling and the fox |

- **Characters** take Ferr's place on the map, in the top bar, the bag and the widget. He stays on the app icon and the
  welcome screen. His outfits only fit him, so that row is there only while he is picked.
- **A picture that comes in is never kept.** The app looks at its size first (a few KB can unpack to gigabytes), decodes it,
  and saves a drawing of its own: 390 px for a character, 144 for a marker, 72 for a print. A see-through picture fills the
  square whole; a photo is cut to its middle. So an odd file can't slow the map down, and nothing hidden in it is kept. A
  file that goes missing or bad later shows the app's own picture.
- **A print of your own** is drawn with one `canvas.drawAtlas` for the whole trail. The paws take two paths a print: with
  20,000 points on a computer the screen took 48 ms a frame with paws and 9 ms with a picture. The time of day is the edge
  around it.
- **Colours** are getters on `Palette`, over `Palette.now`. Nothing listens to a static, so FindMeApp marks every widget on the
  screen to be built again after a change (`_paintAgain`); a `const` widget must not use `Palette`, and a `static final`
  must not keep one of its colours. A colour file needs two colours, the rest is worked out:

  ```json
  { "findmeColours": 1, "name": "Pine forest", "colours": { "panel": "#1f4d3a", "gold": "#f2a65a" } }
  ```

  The other names are in `AppColours.names`. Every kind of words must have a contrast of 4.5 on what is behind it (WCAG AA),
  or the file is refused with the words that fail. The same check runs at each start, so a damaged file means navy and gold.
- **Sounds**: Android fixes a notification channel's sound when the channel is made and plays it from another app. So the
  app plays the file itself and puts the notification on a second, silent channel, only where the phone would have made a
  sound anyway (ringer on, no Do Not Disturb, the usual channel not muted). In any other case the usual channel does it all.
  A nearby sound stops after 8 seconds. ponytail: Android limits sound from apps in the background more with each version;
  if a phone stays silent there, make a channel per sound with a FileProvider address instead.
- **A look file** holds every row's pick, imported files included. All of it is checked before anything changes: it is taken
  whole or not at all.
- **Đưa giao diện về mặc định** is always in sight under the rows. It asks once, puts every row back (map style and map
  pictures too) and keeps what was imported in the lists.

A new character: a function in `tool/furr/characters.py`, a line in `Character`, a name in both `Strings`.

## Where Ferr stands

Ferr stands where your phone is now, and on your last saved point when the phone won't say (`furrSpotProvider`,
`furr_spot.dart`):

1. **The phone's GPS.** While the app is open and you are signed in, the map asks the phone where it is every 20 s
   (`PhoneSpot`, one-shot `getCurrentPosition` reads, never a position stream, which would take the tracker's
   foreground service away). It never asks for permission: with location off or not allowed it reads nothing. A
   rough answer (over 100 m) or a failed read keeps the last good reading for up to 2 minutes; older, it no longer
   counts. Nothing is read in the background, and a stale reading goes as soon as the app comes back. Ferr's label
   is "Đang ở đây", the chip reads "vừa xong".
2. **Your last saved point** (`last` from `GET /track`), saved only while recording or on a trip. Label "Lần cuối
   thấy ở đây".

Live sharing plays no part: the app sends live positions to friends and share links but never receives any.


- First time on this phone: Hà Nội (Hoàn Kiếm), zoom 13.
- When data arrives with a spot for Ferr: there, zoom 16, and that point is remembered (`Prefs.rememberStart`, 4
  decimals) so next time the map opens there at zoom 15. If it opened on your last saved point and the phone's
  position comes a moment later, it flies there once, unless you have moved the map since.
- No last point but some prints: the map fits all prints.

## Tapping things

- A stop 🐾 → its name (or "Một nơi xinh xinh"), times and duration.
- Near a paw print → its time and accuracy, "🐾 14:05 · ±8 m".
- A friend's pin → their name.

These show as a small bar at the bottom of the screen (a SnackBar) instead of Leaflet's popups.

## Flying

Tapping Ferr's spot on the top bar (the crosshair chip, "12 phút trước" or "vừa xong"), the round gold crosshair at the bottom left of the map ("Về vị trí của bạn", or "Về điểm cuối của bạn" on a saved point; shown once Ferr has a spot, hidden with the 📷 when the sheet is high), or a row in the diary sets `flyToProvider`; `MapView` animates there (zoom 17, 0.8 s).

## The app's own Vietnam map (trial)

Set `MAP_URL` in `config/dev.json` (for example `https://maps.daste.io.vn`, the R2 bucket's domain) and the map stops
asking OpenStreetMap for picture tiles. `vectorMapStyleProvider` (`lib/features/trail/data/vector_map.dart`) reads
`<MAP_URL>/latest.json`, which travel-heatmap's Map publish workflow writes next to each `vietnam-<date>.pmtiles`, fills
that file's address into `assets/map/style.json` and hands the style to a `MapLibreLayer`
(`flutter_map_maplibre`). MapLibre draws the map natively and fetches only the parts of the file it needs; the paw
prints, pins and Ferr stay `flutter_map` layers on top. MapLibre draws on its own thread, a frame or two behind `flutter_map`'s
camera, so those layers sit in the `MapLibreLayer`'s `children`, each wrapped in a `FlutterMapAdapter`: they are
then drawn at the camera of the map frame on screen and stay put during a drag instead of shaking above the map. Online the map streams the zoom 15 file that `latest.json` names under `stream` (`vietnam-<date>-z15.pmtiles`,
about 526 MB on R2, with the places and building names Protomaps keeps for zoom 15; Cloudflare caches it once a Cache Rule makes `maps.daste.io.vn` eligible, since it doesn't cache `.pmtiles` by default); the zoom 14 file
(`vietnam-<date>.pmtiles`, 285 MB) stays the offline download. With the offline map saved, the map opens on the
saved file at once and switches to the stream when `latest.json` answers (`onlineStreamFileProvider`, once per
start). Empty `MAP_URL` keeps the OSM tiles exactly as before. With `MAP_URL` set the map never shows OSM: the file name
from the last start is remembered (SharedPreferences `findme.mapFile`), so the map draws at once while
`latest.json` is asked in the background (a newer file switches the map over); until the first style loads, the
map is plain parchment (`ownMapLand`).

The style is Protomaps' light style with Vietnamese labels (made with `@protomaps/basemaps` 5.7.2, `layers()` with
`namedFlavor('light')`), turned into a cute game map at the owner's ask by `tool/map/game_style.py`, with images
from the app's own sprite (`assets/map/sprite/game[@2x].png` + `.json`, drawn by `tool/map/game_sprite.py`; both
scripts need Python and Pillow):

- **Land and parks:** cream land (`#fff1d6`), mint parks with a pattern of little trees from zoom 13
  (`landuse_park_trees`, `fill-pattern: trees`), soft pastels for the other land uses.
- **Water:** aqua (`#9fdbe6`) with white ripples from zoom 12 (`water_waves`) and a navy shore line (`water_shore`).
- **Buildings:** peach with a navy outline (`buildings_outline`) and a hard shadow down and to the right
  (`buildings_shadow`, `fill-translate`).
- **Roads:** white with chunky navy edges, coral highways, dashed navy paths, navy railways.
- **Names:** towns (from zoom 8) and neighbourhoods sit in slanted white boxes with a coral shadow (`label-box`,
  stretched around the text with `icon-text-fit`, turned 2°); places get round badges by kind (16 badges, `dot` for
  any other kind) with a bold navy name on a white halo; road numbers sit on a small yellow shield.

The shapes are the map file's own: the style sets only colours, patterns, outlines and images. Speed: the patterns
and badges cost about what the old icons did; the building outline and shadow are the only extra drawing (two more
passes over the buildings), which only an old phone might feel at street zoom. Names in boxes take more room, so a
few more labels hide where they would overlap. The sprite is copied out of the app to
`<app support>/map-sprite/` (`installMapSprite`, `mapSpriteProvider`) and the style points at it with `file://`,
so badges and boxes draw with no signal; label fonts still come from `protomaps.github.io/basemaps-assets` (MapLibre
keeps the ones it has fetched). To change the look, edit the two scripts and run them again (cheatsheet), or edit
`style.json` by hand or in Maputnik. Protomaps' own `pois` layer labelled only about 35 kinds of places; the filter
keeps every kind from its own `min_zoom` on. The album map pictures use the same map (`MapCaptureScreen` passes the
style to `ShotMap`; MapLibre draws into a texture, which the picture includes), and the home screen widget paints it
itself in the same colours (chapter 17).

### Map pictures (houses, hospitals and other places)

👤 Tài khoản → **Hình trên bản đồ** (shown only when `MAP_URL` is set) picks a set of little pictures: **Mặc định**
(the round badges, houses as plain shapes), **Phố nhỏ**, **Phố cổ** or **Làng mèo**. Kept on the phone
(SharedPreferences `findme.mapPictures`, the enum's name), seen only by you, and it stays after a sign-out.

| File | Role |
|---|---|
| `lib/features/looks/domain/map_pictures.dart` | `MapPictures`, and `withPictures`, which changes the style's layers for a set. The names are saved: add, never rename. |
| `lib/features/looks/data/map_pictures.dart` | `mapPicturesProvider`: reads and saves the pick, imports and deletes; `vectorMapStyleProvider` watches it |
| `lib/features/looks/data/picture_sets.dart` | Imported sets: checks the file, keeps it on the phone |
| `lib/features/looks/presentation/map_pictures_setting.dart` | The picker |
| `tool/map/picture_sets.py` | Draws the sets: `assets/map/sprite/<set>[@2x].png` + `.json` and the picker's previews |

- **A set is a whole sprite** with the badges' own names, so picking one swaps the sprite's address. It is in the app,
  so it works with no signal. The default changes nothing in the style.
- **Places:** the same 16 pictures as the badges have, as buildings, plus a hospital of its own (the badges share one with
  clinics, dentists and pharmacies).
- **Houses:** a new layer, `findme_homes`, puts one of three houses on each building from the app's zoom 17, or a block
  of flats where OpenStreetMap knows the building is 20 m or taller. The map file doesn't say what a building is for, so a
  factory or a school's back building gets a house too, unless a named place stands there.
- **Names win:** it is the lowest symbol layer, and MapLibre places that one last and drops what doesn't fit. A house never
  hides a street name, a place or a house number, and a crowded block shows as many houses as there is room for. The
  places' pictures are kept near the badges' size (25 px at the app's zoom 17, a badge is 22) for the same reason: larger
  ones pushed out the names of places next to them.
- **Offline map:** the zoom 14 file has neighbouring buildings merged into blocks, so there is one house per block, not
  per building.
- **With an imported map style:** one without its own sprite gets the set; one with its own keeps its pictures (they were
  drawn together), and the picker says so. The home screen widget draws no places or houses, so nothing changes there.
- **Speed**, measured with MapLibre Native on a computer without a graphics chip, 9,200 narrow houses in about 1.5 km²:
  at the app's zoom 17 a frame took about 33 ms instead of 30, at zoom 18 about 25 instead of 18; the map as it was takes
  45 at zoom 16, so the pictures never make the heaviest view heavier. To get there, zoom 17 tries only one building in
  three (all of them took 44). Not measured on a phone.

**Import a set** (**Nhập từ tệp**, the same file picker as the map styles). The file is JSON: `findmePictures: 1`, a
`name` and a `sprite` in the map styles' format. `tool/map/make_picture_pack.py` makes it from a folder of PNGs named
after the pictures (cheatsheet); any left out keep the round badge, and `picture_sets.py --png` writes a set of ours to
start from. The set is saved to `<app support>/map-pictures/<id>/`, picked at once, and drawn exactly like the app's own
sets, so it also goes with an imported map style that has no pictures of its own. Checked before it is saved
(`parsePictureSet`, each with its own message): at most 3 MB, no address anywhere, every picture the map's layers ask
for is there (a missing name box would take the names off the map), no place picture over 48 px on the map, and both
sheets open. It holds no layers, so it can't change the map's colours or call anyone.

A new set in the app: a `Look` in `tool/map/picture_sets.py` (roof, colours), a value in `MapPictures`, a name in both `Strings`.

### Offline map

👤 Tài khoản → **Bản đồ ngoại tuyến** (shown only when `MAP_URL` is set) downloads the whole Vietnam file to
`<app support>/maps/vietnam-<date>.pmtiles` (`lib/features/trail/data/offline_map.dart`). Once it is there,
`vectorMapStyleProvider` points the style at `pmtiles://file://<path>` and skips `latest.json`, so the land, roads,
water and buildings draw with no signal (MapLibre Native reads local PMTiles from 11.7 on), and so do the badges,
name boxes and patterns (the sprite is in the app). Label text draws only if MapLibre already fetched those fonts
once online; bundling them in the app is the next step.

- **Download:** the sheet shows the size from `latest.json` (`bytes`); the download writes `<file>.part` and renames
  it only when it has exactly that many bytes, so a half file is never used.
- **Pause / no signal:** the `.part` stays; the next tap asks only for the rest with an HTTP `Range` header (R2
  answers 206; a 200 starts over). The download is kept alive when the sheet closes but stops when the app closes.
- **Update:** when `latest.json` names a newer file than the saved one, an **Cập nhật** button appears; the new file
  replaces the old one once complete.
- **Delete:** removes the folder; the map goes back to streaming from `MAP_URL`.

### Map styles (import)

👤 Tài khoản → **Kiểu bản đồ** (shown only when `MAP_URL` is set) switches between the app's own style
(**Mặc định**) and styles imported from a file (**Nhập từ tệp**, the phone's file picker through `file_picker`).
`lib/features/trail/data/map_styles.dart` reads and checks the file, saves it to
`<app support>/map-styles/packs/<id>/` and remembers the pick (SharedPreferences `findme.mapStyle`);
`vectorMapStyleProvider` then swaps the layers of `assets/map/style.json` for the pack's, so the map and the album
pictures follow the pick, and the widget paints with the pack's widget colours.

A style pack is one JSON file: `findmeStyle: 1`, a `name`, a MapLibre `style` (only its `layers` are kept), an
optional `sprite` (`1x` and `2x`, each an `index` and a base64 `png`; without it the pack uses the app's own badges,
boxes and patterns by name) and optional `widget` colours (`earth`, `park`, `water`, `building`, `shadow`, `ink`,
`road`, `highway` as `#rrggbb`). `tool/map/make_style_pack.py` builds one from a style JSON, with `--recolour` to
turn a light style dark (cheatsheet).

What a pack can't do, checked before it is saved (`parseStylePack`, each with its own message):

- **Call another server:** sources, fonts and the sprite address are always Find Me's, and any string in a layer or
  the sprite index that holds an address (`://` or `//`) refuses the file. Otherwise a style could tell a stranger
  where people look on the map.
- **Read another map:** every layer except the background must use `source: protomaps`. Styles made for other data
  (OpenMapTiles, Mapbox) don't fit Protomaps' layer names and would draw an empty map anyway.
- **Weigh the phone down:** at most 300 layers, only `background`, `fill`, `line`, `symbol` and `circle` (no 3D
  buildings, terrain, heat maps or pictures), a file of at most 3 MB, sprite pictures PNG and at most 2048 px a side.

The same file imported twice is kept once (its id comes from its bytes). Deleting the picked style goes back to
**Mặc định**. A pack that passes the checks but still draws badly shows a mostly empty map until another style is
picked: MapLibre's style errors aren't reported back to the app yet.

### Style templates in the app (Kho kiểu)

With `STYLES_URL` set in `config/dev.json` (the templates page, `https://find-me-styles.vercel.app`, built from
travel-heatmap `styles/`), 👤 shows **Kho kiểu** under the preview of your look. It opens that page in a WebView
(`style_gallery_screen.dart`, JavaScript off: the page has none). The WebView never downloads anything itself:
`galleryLink` sorts each link the page opens. A pack file on the same site (`/packs/<id>.json`) is fetched by the
app (`fetchPack`: no redirects, stops past 3 MB), goes through the same `parseStylePack` checks as a file import,
is saved and picked, and a message says so. Every other
kind of look (characters, prints, markers, map pictures, colours, sounds, whole looks) is a *look file* at
`/looks/<id>.json` that says only what it changes; it goes through `LookFiles.use`, the same as Toàn bộ giao diện → Nhập
giao diện. Older builds don't know `/looks/`, so there it has to be imported from a file. Other pages of the site open in the WebView, other https links in the
phone's browser, anything else nowhere. Without `STYLES_URL` the button is hidden and file import works as before.

## Tests

`test/features/trail/presentation/paw_layer_test.dart` (sizes, same-trail check, nearest print) and
`map_view_test.dart` (markers, Ferr, replay walker; tiles switched off with `showTiles: false` so tests never
touch the network). `test/features/trail/data/vector_map_test.dart` checks `latest.json` parsing and the style
asset's source; `map_sprite_test.dart` checks that every image the style asks for is in both sprite sheets and that
the sprite is copied out once; `map_styles_test.dart` checks the pack checks (the app's own style passes, addresses,
3D, other maps and broken pictures don't) and the saved packs; `map_style_setting_test.dart` imports, picks and
deletes a style in the 👤 row; `offline_map_test.dart` checks the download (whole, resumed, Range ignored, short file refused, old
map replaced, delete) against a fake server.

Next: [06. Date filter and live refresh](06-date-filter-and-live-refresh.md).
