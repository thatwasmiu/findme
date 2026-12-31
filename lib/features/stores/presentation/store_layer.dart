import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/zoom_sized.dart';
import 'package:findme/features/stores/domain/map_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

/// The stores on the map: each one's emoji on a navy tile. A tap tells which ([onStore]).
Widget storeLayer(List<MapStore> stores, {void Function(MapStore)? onStore}) =>
    MarkerLayer(
      markers: [
        for (final store in stores)
          Marker(
            point: LatLng(store.lat, store.lon),
            width: 44,
            height: 44,
            child: Semantics(
              button: true,
              label: s.storeLabel(store.name),
              excludeSemantics: true,
              onTap: onStore == null ? null : () => onStore(store),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onStore == null ? null : () => onStore(store),
                child: ZoomSized(
                  far: 0.6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Palette.panel,
                      borderRadius: BorderRadius.circular(boardRadius),
                      border: Border.fromBorderSide(softOutline),
                      boxShadow: [softShadow],
                    ),
                    child: Center(
                      child: Text(
                        store.icon,
                        // The tile does not grow with the phone's text size.
                        textScaler: TextScaler.noScaling,
                        style: const TextStyle(fontSize: 24, height: 1),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
