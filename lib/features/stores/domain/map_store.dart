/// A store on the map (travel-heatmap chapter 36): a real place that opens a web page in the app. Only the admin places
/// them, on the web; the app reads the shown ones.
class MapStore {
  const MapStore({
    required this.id,
    required this.name,
    required this.icon,
    required this.lat,
    required this.lon,
    required this.url,
  });

  /// null for anything the map or the WebView could not take: a missing field, a spot off the map, a link that is not
  /// https. The server checks the same; this is for a kept copy or a newer server.
  static MapStore? tryParse(Object? json) {
    if (json
        case {
          'id': final String id,
          'name': final String name,
          'icon': final String icon,
          'lat': final num lat,
          'lon': final num lon,
          'url': final String link,
        }
        when lat.abs() <= 90 && lon.abs() <= 180) {
      final url = Uri.tryParse(link);
      if (url == null || url.scheme != 'https' || url.host.isEmpty) return null;
      return MapStore(
        id: id,
        name: name,
        icon: icon,
        lat: lat.toDouble(),
        lon: lon.toDouble(),
        url: url,
      );
    }
    return null;
  }

  final String id;
  final String name;

  /// One emoji.
  final String icon;
  final double lat;
  final double lon;
  final Uri url;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'icon': icon,
    'lat': lat,
    'lon': lon,
    'url': url.toString(),
  };
}

/// What a store's page may do with an address.
enum StoreLink { stay, phone, block }

/// [mainFrame]: the whole page, not a frame inside it.
StoreLink storeLink(String url, {required bool mainFrame}) {
  final uri = Uri.tryParse(url);
  return switch (uri?.scheme) {
    'https' when uri!.host.isNotEmpty => StoreLink.stay,
    'tel' || 'mailto' when mainFrame => StoreLink.phone,
    'about' || 'blob' || 'data' when !mainFrame => StoreLink.stay,
    _ => StoreLink.block,
  };
}

/// The good ones of a `{stores: [...]}` body: one bad store does not hide the others.
List<MapStore> parseStores(Object? body) => [
  if (body case {'stores': final List<dynamic> list})
    for (final j in list) ?MapStore.tryParse(j),
];
