# Looks gallery and a calmer account screen

Approved by the owner 2026-12-29.

**Why.** The app can import eight kinds of look, but the templates page (`travel-heatmap/styles`, on Vercel) offered map
styles only, and the account screen looked rough: one block of nine rows, "Default" six times, long leaning edges.

**Account screen.** Dark navy, warm yellow as the accent. One rounded card (12 px) per category with many rows and thin
dividers: account, preview + Get styles, on the map, app, phone. No outline, no hard drop. 24 px between cards, 48 px rows. A
small picture of what is picked instead of its name (the name stays for screen readers). A row opens its choices in a
bottom sheet of its own, not in place.

**Templates.** Every new template is a *look file* (`findmeLook`, `look_file.dart`) that holds only its own part, so the
app needs no new format, and builds that already have Whole look can import one from a file. They live under `/looks/`; map
styles stay in `/packs/`, which older builds install as map styles. The page has a section per kind, two or three each.
Pictures and sounds are made by a script in `travel-heatmap/styles`, so nothing is borrowed.

**Approaches.** (1) A look file per template: picked. (2) A format per kind: more code for the same result. (3) Templates
inside the app: bigger, and a release for each new one.

**Changed while building (the owner's words, the same day).** The leaning edges look great on text boxes and small parts
but weird on a board or a menu. So buttons, tiles and badges keep their slant everywhere, and every board (panels, sheets,
dialogs) gets level edges with round corners across the app: `panelShape` and `sheetShape` in `card_box.dart`.

**Trips and plans (approved the same day).** Each trip had three or four big buttons, a red Xoá among them, and the form
for a new trip hung loose under the list. Now: a yellow button on top opens the form in a sheet; the running trip has a card
with its numbers and Kết thúc; the finished ones are rows on one card, and a tap opens one with its numbers, album, rename
and delete. The day is said once. Plans follow the same pattern. Cost: one more tap for numbers, rename and delete.
