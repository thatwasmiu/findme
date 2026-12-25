import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/features/trail/data/vector_map.dart';
import 'package:findme/features/trail/presentation/trail_painting.dart';
import 'package:findme/features/trip_albums/domain/trip_album.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_maplibre/flutter_map_maplibre.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:maplibre/maplibre.dart' as ml;

/// Takes the album's map pictures and gives back PNG bytes by [MapShot.key] (null or fewer when skipped). A provider
/// so tests can stand in for it: a real capture needs the map's tiles and the screen.
typedef MapCapture = Future<Map<String, Uint8List>?> Function(
  BuildContext context,
  List<MapShot> shots,
);

final mapCaptureProvider = Provider<MapCapture>((_) => MapCaptureScreen.open);

/// 🗺️ Shows each map on screen, one after the other, and keeps a picture of each. The picture has no credit of its own:
/// Look Back puts "© OpenStreetMap contributors" on every album page that holds a map. The credit shows here, under
/// the map, while it is on screen.
///
/// OpenStreetMap's tile policy allows the tiles someone is looking at and forbids fetching them in bulk elsewhere,
/// so the maps are taken here, from what the phone shows, and never drawn by Look Back's server.
///
/// With the app's own Vietnam map (MAP_URL, vector_map.dart) the pictures use it, as the main map does: the same
/// style, read from the phone when the offline map is saved. Its data is OpenStreetMap's too, so the album
/// credit stays the same.
class MapCaptureScreen extends StatefulWidget {
  const MapCaptureScreen({
    required this.shots,
    this.style,
    this.settle = const Duration(milliseconds: 1800),
    this.showTiles = true,
    super.key,
  });

  final List<MapShot> shots;

  /// The app's own map style (JSON), or null for OpenStreetMap's tiles.
  final String? style;

  /// Off in tests only: tiles need the network and a cache folder.
  final bool showTiles;

  /// How long a map gets to load its tiles before its picture is taken.
  // ponytail: a fixed wait, not a "tiles loaded" signal; a slow network can leave grey squares in a picture.
  final Duration settle;

  static Future<Map<String, Uint8List>?> open(
    BuildContext context,
    List<MapShot> shots,
  ) async {
    final navigator = Navigator.of(context);
    final style = await ProviderScope.containerOf(
      context,
      listen: false,
    ).read(vectorMapStyleProvider.future);
    final route = MaterialPageRoute<Map<String, Uint8List>>(
      settings: Screen.mapCapture.route,
      builder: (_) => MapCaptureScreen(
        shots: shots,
        style: style,
        // MapLibre loads the style, fonts and tiles before its first full frame.
        settle: style == null
            ? const Duration(milliseconds: 1800)
            : const Duration(seconds: 3),
      ),
    );
    return await navigator.push(route);
  }

  @override
  State<MapCaptureScreen> createState() => _MapCaptureScreenState();
}

class _MapCaptureScreenState extends State<MapCaptureScreen> {
  final GlobalKey _frame = GlobalKey();
  final Map<String, Uint8List> _taken = {};
  int _i = 0;
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    for (var i = 0; i < widget.shots.length; i++) {
      if (!mounted || _stopped) return;
      setState(() => _i = i);
      await Future<void>.delayed(widget.settle);
      if (!mounted || _stopped) return;
      final png = await _grab();
      if (png != null) _taken[widget.shots[i].key] = png;
    }
    if (mounted && !_stopped) Navigator.pop(context, _taken);
  }

  Future<Uint8List?> _grab() async {
    final box = _frame.currentContext?.findRenderObject();
    if (box is! RenderRepaintBoundary) return null;
    try {
      final img = await box.toImage(pixelRatio: 2);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      return data?.buffer.asUint8List();
    } on Object {
      return null; // this map is left out; the album is made all the same
    }
  }

  void _skip() {
    _stopped = true;
    Navigator.pop(context, _taken);
  }

  @override
  Widget build(BuildContext context) {
    final shot = widget.shots[_i];
    return Scaffold(
      appBar: AppBar(title: Text(s.mapNofM(_i + 1, widget.shots.length))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              shot.label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            AspectRatio(
              aspectRatio: 4 / 3,
              child: RepaintBoundary(
                key: _frame,
                child: ShotMap(
                  key: ValueKey(shot.key),
                  shot: shot,
                  style: widget.style,
                  showTiles: widget.showTiles,
                ),
              ),
            ),
            // Outside the RepaintBoundary: on screen, not in the picture.
            Text(
              widget.style == null
                  ? '© OpenStreetMap contributors'
                  : '© OpenStreetMap contributors · Protomaps',
              style: const TextStyle(fontSize: 11),
            ),
            const SizedBox(height: 8),
            Text(s.takingMaps),
            TextButton(onPressed: _skip, child: Text(s.skipMaps)),
          ],
        ),
      ),
    );
  }
}

/// One map as it goes into the album: still, pastel like the app's map, the pins numbered in trip order, the route
/// between them. No credit: Look Back adds it to the album page. [style] = the app's own map (MapLibre draws into a
/// texture, which the RepaintBoundary's picture includes), else OpenStreetMap's tiles.
class ShotMap extends StatelessWidget {
  const ShotMap({
    required this.shot,
    this.style,
    this.showTiles = true,
    super.key,
  });

  final MapShot shot;
  final String? style;
  final bool showTiles;

  @override
  Widget build(BuildContext context) {
    final points = [for (final p in shot.points) LatLng(p.lat, p.lon)];
    final ink = Theme.of(context).colorScheme.primary;
    final one = points.length == 1;
    return FlutterMap(
      options: MapOptions(
        initialCenter: points.first,
        initialZoom: 15,
        initialCameraFit: one
            ? null
            : CameraFit.coordinates(
                coordinates: points,
                padding: const EdgeInsets.all(36),
                maxZoom: 16,
              ),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.none,
        ),
      ),
      children: [
        if (showTiles && style != null)
          MapLibreLayer(style: ml.MapStyle.json(style!))
        else if (showTiles)
          ColorFiltered(
            colorFilter: const ColorFilter.matrix(pastelMatrix),
            child: TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'app.findme.mobile',
              maxZoom: 19,
            ),
          ),
        if (!one)
          PolylineLayer(
            polylines: [Polyline(points: points, strokeWidth: 3, color: ink)],
          ),
        MarkerLayer(
          markers: [
            for (var i = 0; i < points.length; i++)
              Marker(
                point: points[i],
                width: 26,
                height: 26,
                child: _Dot(one ? '📍' : '${i + 1}', ink),
              ),
          ],
        ),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: Center(
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}
