import 'dart:async';
import 'dart:math';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/storage/prefs.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/time/format.dart';
import 'package:findme/features/bag/presentation/bag_widgets.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/data/print_sheet.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/looks/presentation/furr_picture.dart';
import 'package:findme/features/looks/presentation/spot_picture.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/pins/presentation/pin_layer.dart';
import 'package:findme/features/plans/domain/plan.dart';
import 'package:findme/features/plans/presentation/plan_layer.dart';
import 'package:findme/features/replay/presentation/replay_controller.dart';
import 'package:findme/features/stores/domain/map_store.dart';
import 'package:findme/features/stores/presentation/store_layer.dart';
import 'package:findme/features/trail/data/vector_map.dart';
import 'package:findme/features/trail/domain/models.dart';
import 'package:findme/features/trail/domain/trail_math.dart';
import 'package:findme/features/trail/presentation/furr_tiger.dart';
import 'package:findme/features/trail/presentation/paw_layer.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trail/presentation/trail_painting.dart';
import 'package:findme/features/trail/presentation/trail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_maplibre/flutter_map_maplibre.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:maplibre/maplibre.dart' as ml;

/// Hà Nội (Hoàn Kiếm): where the map opens until this phone has seen a last point.
const home = LatLng(21.0285, 105.8542);

/// A friend shown on your map: their colour, today's prints, where they are now.
class MapFriend {
  const MapFriend({
    required this.id,
    required this.name,
    required this.color,
    required this.points,
    this.last,
    this.avatar,
  });

  final String id;
  final String name;
  final Color color;
  final List<TrackPoint> points;
  final LastPoint? last;

  /// Look Back media id of their avatar.
  final String? avatar;
}

/// The map (port of the web's MapView.tsx): OSM tiles, paw prints, stops, friends, Ferr.
class MapView extends ConsumerStatefulWidget {
  const MapView({
    required this.points,
    required this.stops,
    super.key,
    this.last,
    this.lastIsNow = false,
    this.friends = const [],
    this.showTiles = true,
    this.pins = const [],
    this.onPin,
    this.pickAt,
    this.myAvatar,
    this.onFriend,
    this.plan,
    this.onPlanStop,
    this.controller,
    this.onPickAt,
    this.noteAt,
    this.onNoteAt,
    this.stores = const [],
    this.onStore,
  });

  /// The admin's stores (features/stores), under everything personal.
  final List<MapStore> stores;
  final void Function(MapStore)? onStore;

  /// A share link viewer's spot from their note (features/notes): a 💬 pin with their name; a tap calls [onNoteAt].
  final ({Spot at, String who})? noteAt;
  final VoidCallback? onNoteAt;

  /// The plan shown on the map (plan pins): its numbered flags and dashed lines.
  final Plan? plan;

  /// Tapping one of [plan]'s flags.
  final void Function(PlanStop)? onPlanStop;

  /// Lets the screen ask where the map is; without one the map makes its own.
  final MapController? controller;

  /// While set, a tap on the map moves [pickAt] there instead of telling a print's time.
  final void Function(double lat, double lon)? onPickAt;

  /// Your avatar (Look Back media id): replaces Ferr, live and in replay, once it has loaded.
  final String? myAvatar;

  /// Tapping a friend's marker (opens their bag) instead of showing their name.
  final void Function(MapFriend)? onFriend;

  final List<Pin> pins;
  final void Function(Pin)? onPin;

  /// Where a new pin (your fix) or plan stop will go: a 📍 there, not draggable.
  final Spot? pickAt;

  final List<TrackPoint> points;
  final List<Stop> stops;

  /// Where Ferr stands: the phone's position, else your last saved point.
  final LastPoint? last;

  /// [last] is where the phone is now, not a saved point.
  final bool lastIsNow;
  final List<MapFriend> friends;

  /// Tests switch the network tiles off.
  final bool showTiles;

  @override
  ConsumerState<MapView> createState() => _MapViewState();
}

class _MapViewState extends ConsumerState<MapView>
    with TickerProviderStateMixin {
  late final MapController _map = widget.controller ?? MapController();
  bool _ready = false;
  bool _fitted = false;

  /// Where the first data opened the map, until the phone's first position.
  LatLng? _openedOn;
  AnimationController? _flight;

  @override
  void initState() {
    super.initState();
    unawaited(_openWhereWeLeftOff());
  }

  Future<void> _openWhereWeLeftOff() async {
    final p = await ref.read(prefsProvider).startPoint();
    if (!mounted || p == null || _fitted || !_ready) return;
    _map.move(LatLng(p.$2, p.$1), 15);
  }

  @override
  void didUpdateWidget(MapView old) {
    super.didUpdateWidget(old);
    if (!_ready) return;
    _fitFirstData();
    _toFirstPhoneSpot(old);
  }

  /// Zooms so every place shows, clear of the top bar, the diary and the buttons on the right.
  // ponytail: room for the usual heights; measure them if the top bar or the diary grows.
  void _fitTo(List<(double, double)>? places) {
    if (!_ready || places == null) return;
    _fitted = true; // the first data must not take the map away again
    final view = MediaQuery.of(context);
    final to = CameraFit.coordinates(
      coordinates: [for (final (lon, lat) in places) LatLng(lat, lon)],
      padding: EdgeInsets.fromLTRB(
        40,
        view.padding.top + 230,
        90,
        view.size.height * TrailSheet.initialExtent + 24,
      ),
      maxZoom: 16,
    ).fit(_map.camera);
    _fly(to.center, to.zoom);
  }

  /// The replay starts: the map goes to its first print. Then it follows.
  void _onReplay(ReplayState? old, ReplayState? now) {
    if (!_ready || now == null) return;
    if (old == null && now.track.length >= 2) {
      final first = now.clock ? now.own.firstOrNull : now.track.first;
      if (first != null) {
        _map.move(LatLng(first.lat, first.lon), max(_map.camera.zoom, 16));
      }
    }
    _follow(now);
  }

  /// First data: open on the last point if known, else fit the prints.
  void _fitFirstData() {
    if (_fitted) return;
    final last = widget.last;
    if (last != null) {
      _fitted = true;
      _openedOn = LatLng(last.lat, last.lon);
      _map.move(LatLng(last.lat, last.lon), 16);
      unawaited(ref.read(prefsProvider).rememberStart(last.lon, last.lat));
    } else if (widget.points.isNotEmpty) {
      _fitted = true;
      _map.fitCamera(
        CameraFit.coordinates(
          coordinates: [for (final p in widget.points) LatLng(p.lat, p.lon)],
          padding: const EdgeInsets.all(60),
          maxZoom: 16,
        ),
      );
    }
  }

  /// The map opened on your last saved point and the phone's position came
  /// after: go there once, unless you have moved the map since.
  void _toFirstPhoneSpot(MapView old) {
    final at = _openedOn;
    final last = widget.last;
    if (at == null || last == null || !widget.lastIsNow || old.lastIsNow) {
      return;
    }
    _openedOn = null;
    bool near(LatLng a, LatLng b) =>
        (a.latitude - b.latitude).abs() < 1e-6 &&
        (a.longitude - b.longitude).abs() < 1e-6;
    final to = LatLng(last.lat, last.lon);
    if (!near(_map.camera.center, at) || near(at, to)) return;
    _fly(to, max(_map.camera.zoom, 16));
  }

  /// While replaying: the map follows when the walker nears the edge.
  void _follow(ReplayState replay) {
    final here = replay.here;
    if (here == null) return;
    final b = _map.camera.visibleBounds;
    final padLat = (b.north - b.south) * 0.2;
    final padLon = (b.east - b.west) * 0.2;
    final inside =
        here.$2 < b.north - padLat &&
        here.$2 > b.south + padLat &&
        here.$1 < b.east - padLon &&
        here.$1 > b.west + padLon;
    if (!inside) _map.move(LatLng(here.$2, here.$1), _map.camera.zoom);
  }

  void _fly(LatLng to, double zoom) {
    _flight?.dispose();
    final from = _map.camera.center;
    final z0 = _map.camera.zoom;
    final c = _flight = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    final curve = CurvedAnimation(parent: c, curve: Curves.easeInOut);
    c.addListener(() {
      final k = curve.value;
      _map.move(
        LatLng(
          from.latitude + (to.latitude - from.latitude) * k,
          from.longitude + (to.longitude - from.longitude) * k,
        ),
        z0 + (zoom - z0) * k,
      );
    });
    c.forward();
  }

  void _say(String text) => ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
    );

  void _onTap(TapPosition tap, LatLng at) {
    if (widget.onPickAt case final pick?) {
      return pick(at.latitude, at.longitude);
    }
    final camera = _map.camera;
    final p = nearestPrint(
      widget.points,
      tap.relative ?? Offset.zero,
      (q) => camera.latLngToScreenOffset(LatLng(q.lat, q.lon)),
    );
    if (p != null) {
      _say(
        '🐾 ${hhmmSec(p.t)}${p.acc != null ? ' · ±${p.acc!.round()} m' : ''}',
      );
    }
  }

  @override
  void dispose() {
    _flight?.dispose();
    if (widget.controller == null) _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ReplayState?>(replayControllerProvider, _onReplay);
    ref.listen(flyToProvider, (_, at) {
      if (_ready && at != null) _fly(LatLng(at.$2, at.$1), 17);
    });
    ref.listen(fitToProvider, (_, places) => _fitTo(places));
    final last = widget.last;
    // The app's own Vietnam map when MAP_URL is set; else OpenStreetMap's picture tiles. With MAP_URL set the map
    // never shows OpenStreetMap: while the style loads (or with no answer at all) it is plain parchment.
    final ownMap = ref.watch(appConfigProvider).map != null;
    final vector = widget.showTiles && ownMap
        ? ref.watch(vectorMapStyleProvider).value
        : null;
    // Everything that sits on the map and moves with it.
    final moving = <Widget>[
      PawLayer(
        points: widget.points,
        style: ref.watch(looksProvider.select((l) => l.trail)),
        print: ref.watch(printSheetProvider).value,
      ),
      for (final f in widget.friends)
        PawLayer(points: f.points, color: f.color),
      // A friend's trip being replayed: its prints, gone with the replay.
      Consumer(
        builder: (context, ref, _) {
          final f = ref.watch(
            replayControllerProvider.select((r) => r?.friend),
          );
          return f == null
              ? const SizedBox.shrink()
              : PawLayer(points: f.points, color: f.color);
        },
      ),
      storeLayer(widget.stores, onStore: widget.onStore),
      MarkerLayer(
        markers: [for (final stop in widget.stops) _stopMarker(stop)],
      ),
      if (widget.plan case final plan?)
        ...planLayers(plan, onStop: widget.onPlanStop),
      PinBubbles(
        pins: widget.pins,
        onOpen: (p) => widget.onPin?.call(p),
        onZoomIn: _fly,
      ),
      // Only this layer is built again for each replay frame, not the whole map.
      Consumer(
        builder: (context, ref, _) {
          final replay = ref.watch(replayControllerProvider);
          final here = replay?.here;
          final walker = replay?.friend;
          final clock = (replay?.clock ?? false) ? replay!.clockAt : null;
          return MarkerLayer(
            markers: [
              for (final f in widget.friends)
                if (f.id != walker?.id) ?_friendMarker(f, clock),
              if (walker != null) ?_friendMarker(walker, replay!.clockAt),
              if (replay == null && last != null)
                _furrTiger(
                  LatLng(last.lat, last.lon),
                  widget.lastIsNow ? s.hereNow : s.lastSeenHere,
                ),
              if (replay != null && walker == null && here != null)
                _furrTiger(LatLng(here.$2, here.$1), s.replay),
              if (widget.noteAt case final n?)
                Marker(
                  point: LatLng(n.at.lat, n.at.lon),
                  width: 140,
                  height: 64,
                  alignment: Alignment.topCenter, // the tip on the spot
                  child: GestureDetector(
                    onTap: widget.onNoteAt,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: Palette.panelDeep,
                            border: Border.all(color: Palette.gold, width: 2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: Text(
                              n.who,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: Palette.ink,
                              ),
                            ),
                          ),
                        ),
                        const SpotPicture(
                          MarkerSpot.note,
                          size: 34,
                          own: Text('💬', style: TextStyle(fontSize: 26)),
                        ),
                      ],
                    ),
                  ),
                ),
              if (widget.pickAt case final at?)
                Marker(
                  point: LatLng(at.lat, at.lon),
                  width: 40,
                  height: 40,
                  alignment: Alignment.topCenter, // the tip on the spot
                  child: const IgnorePointer(
                    child: SpotPicture(
                      MarkerSpot.pin,
                      size: 40,
                      own: Text('📍', style: TextStyle(fontSize: 34)),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ];
    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        initialCenter: home,
        // The own map's land colour (assets/map/style.json) while it loads; flutter_map's grey otherwise.
        backgroundColor: ownMap ? ownMapLand : const Color(0xFFE0E0E0),
        // MapLibre can't follow a camera past the poles.
        cameraConstraint: vector == null
            ? const CameraConstraint.unconstrained()
            : CameraConstraint.contain(
                bounds: LatLngBounds(
                  const LatLng(-85, -180),
                  const LatLng(85, 180),
                ),
              ),
        // OSM has no tiles past 19: beyond it the map would be grey. Leaflet (the web) caps this by itself.
        maxZoom: 19,
        onTap: _onTap,
        // A move can come from didUpdateWidget, in the middle of a build: tell the listeners right after it.
        onMapReady: () {
          _ready = true;
          unawaited(_openWhereWeLeftOff());
          _fitFirstData();
        },
      ),
      children: [
        if (vector != null)
          // MapLibre draws on its own thread, a frame or two behind flutter_map's camera: layers inside its children,
          // each in a FlutterMapAdapter, are drawn at the camera of the map frame on screen, so they don't float or
          // shake above the map during a drag (flutter_map_maplibre README).
          MapLibreLayer(
            style: ml.MapStyle.json(vector),
            children: [
              for (final layer in moving) FlutterMapAdapter(child: layer),
            ],
          )
        else ...[
          if (widget.showTiles && !ownMap)
            ColorFiltered(
              colorFilter: const ColorFilter.matrix(pastelMatrix),
              child: TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'app.findme.mobile',
                maxZoom: 19,
                errorTileCallback: debugConsoleEnabled
                    ? (_, error, _) => DebugLog.instance.tileFailed(error)
                    : null,
              ),
            ),
          ...moving,
        ],
        RichAttributionWidget(
          alignment: AttributionAlignment.bottomLeft,
          attributions: [
            const TextSourceAttribution('OpenStreetMap contributors'),
            if (vector != null) const TextSourceAttribution('Protomaps'),
          ],
        ),
      ],
    );
  }

  Marker _stopMarker(Stop stop) {
    final d = min(
      46,
      20 + sqrt(stop.seconds / 60) * 2.2,
    ).roundToDouble(); // bigger for longer stays
    return Marker(
      point: LatLng(stop.lat, stop.lon),
      width: d,
      height: d,
      child: GestureDetector(
        onTap: () => _say(
          '${stop.name ?? s.lovelySpot}\n${hhmmIso(stop.start)} – ${hhmmIso(stop.end)} · ${duration(stop.seconds)}',
        ),
        child: SpotPicture(
          MarkerSpot.stop,
          size: d,
          own: StopDot(size: d),
        ),
      ),
    );
  }

  Marker? _friendMarker(MapFriend f, double? clock) {
    // Replaying together: where they were at that moment (not drawn before their first print); else where they are now.
    final here = clock != null
        ? atTime(f.points, clock)
        : (f.last == null ? null : (f.last!.lon, f.last!.lat));
    if (here == null) return null;
    // With a picture the marker is the web's 44 px avatar; until it loads (or without one), the 34 px initial.
    final size = f.avatar == null ? 34.0 : 44.0;
    return Marker(
      point: LatLng(here.$2, here.$1),
      width: size,
      height: size,
      child: Semantics(
        button: true,
        label: f.name,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () =>
              widget.onFriend != null ? widget.onFriend!(f) : _say(f.name),
          child: AvatarCircle(
            media: f.avatar,
            size: size,
            border: f.color,
            fallback: Initial(f.name, f.color),
          ),
        ),
      ),
    );
  }

  /// Ferr stands with his feet on the point (bottom centre); your avatar, when you set one and it has
  /// loaded, is a circle centred on it.
  Marker _furrTiger(LatLng at, String label) {
    final furrTiger = FurrTiger(label: label);
    final avatar = widget.myAvatar;
    if (avatar == null) {
      return Marker(
        point: at,
        width: 56,
        height: 66,
        alignment: Alignment.topCenter,
        child: furrTiger,
      );
    }
    return Marker(
      point: at,
      width: 66,
      height: 66,
      child: Center(
        child: Semantics(
          label: label,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                // a soft shadow, then a white edge around a pink ring
                BoxShadow(
                  color: Palette.shadow,
                  spreadRadius: 5,
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
                const BoxShadow(color: Colors.white, spreadRadius: 5),
                const BoxShadow(color: Palette.pink, spreadRadius: 3),
              ],
            ),
            child: AvatarCircle(
              media: avatar,
              size: 56,
              border: Colors.white,
              borderWidth: 4,
              // until the picture loads: Ferr's face
              fallback: const FurrPicture(),
            ),
          ),
        ),
      ),
    );
  }
}
