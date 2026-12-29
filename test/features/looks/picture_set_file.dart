import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:findme/features/trail/data/vector_map.dart';

/// A set's file made from one of the app's own sprites, as tool/map/make_picture_pack.py writes it. [edit] changes both
/// indexes, [png] replaces both sheets.
Uint8List pictureSetFile({
  String name = 'Kẹo ngọt',
  String sprite = 'town',
  void Function(Map<String, dynamic> index)? edit,
  List<int>? png,
}) => utf8.encode(
  jsonEncode({
    'findmePictures': 1,
    'name': name,
    'sprite': {
      for (final (key, suffix) in [('1x', ''), ('2x', '@2x')])
        key: {
          'index': () {
            final index = jsonDecode(
              File('$mapSpriteFolder/$sprite$suffix.json').readAsStringSync(),
            ) as Map<String, dynamic>;
            edit?.call(index);
            return index;
          }(),
          'png': base64Encode(
            png ??
                File('$mapSpriteFolder/$sprite$suffix.png').readAsBytesSync(),
          ),
        },
    },
  }),
);
