import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the app talks to: the same stack outputs as the web's `config.json`, passed at build time with
/// `--dart-define-from-file=config/dev.json`.
@immutable
class AppConfig {
  const AppConfig({
    required this.apiUrl,
    required this.authority,
    required this.clientId,
    required this.webOrigin,
    this.mqttUrl,
    this.lookBackUrl,
    this.checkinUrl,
    this.mapUrl,
    this.stylesUrl,
    this.firebaseAuthKey,
    this.googleClientId,
    this.googleIosClientId,
    this.socialLogins = const [],
  });

  factory AppConfig.fromEnvironment() => AppConfig.fromMap(const {
    'API_URL': String.fromEnvironment('API_URL'),
    'AUTHORITY': String.fromEnvironment('AUTHORITY'),
    'CLIENT_ID': String.fromEnvironment('CLIENT_ID'),
    'WEB_ORIGIN': String.fromEnvironment('WEB_ORIGIN'),
    'MQTT_URL': String.fromEnvironment('MQTT_URL'),
    'LOOKBACK_URL': String.fromEnvironment('LOOKBACK_URL'),
    'CHECKIN_URL': String.fromEnvironment('CHECKIN_URL'),
    'MAP_URL': String.fromEnvironment('MAP_URL'),
    'STYLES_URL': String.fromEnvironment('STYLES_URL'),
    'FIREBASE_AUTH_KEY': String.fromEnvironment('FIREBASE_AUTH_KEY'),
    'GOOGLE_CLIENT_ID': String.fromEnvironment('GOOGLE_CLIENT_ID'),
    'GOOGLE_IOS_CLIENT_ID': String.fromEnvironment('GOOGLE_IOS_CLIENT_ID'),
    'SOCIAL_LOGINS': String.fromEnvironment('SOCIAL_LOGINS'),
  });

  factory AppConfig.fromMap(Map<String, String?> m) {
    String need(String k) {
      final v = m[k];
      if (v == null || v.isEmpty) throw StateError(bad);
      return v;
    }

    // The web's config.json now says "/api" (same origin); the app needs the full address.
    final api = need('API_URL');
    if (!api.startsWith('https://') && !api.startsWith('http://')) {
      throw StateError(bad);
    }
    final mqtt = m['MQTT_URL'];
    final live = mqtt == null || mqtt.isEmpty ? null : mqtt;
    if (live != null &&
        !live.startsWith('wss://') &&
        !live.startsWith('ws://')) {
      throw StateError(bad);
    }
    final lb = m['LOOKBACK_URL'];
    final album = lb == null || lb.isEmpty ? null : lb;
    if (album != null && !album.startsWith('https://')) throw StateError(bad);
    final ci = m['CHECKIN_URL'];
    final checkin = ci == null || ci.isEmpty ? null : ci;
    if (checkin != null && !checkin.startsWith('https://')) {
      throw StateError(bad);
    }
    final mu = m['MAP_URL'];
    final map = mu == null || mu.isEmpty ? null : mu;
    if (map != null && !map.startsWith('https://')) throw StateError(bad);
    final su = m['STYLES_URL'];
    final styles = su == null || su.isEmpty ? null : su;
    if (styles != null && !styles.startsWith('https://')) {
      throw StateError(bad);
    }
    final fk = m['FIREBASE_AUTH_KEY'];
    final firebase = fk == null || fk.isEmpty ? null : fk;
    // The Google and social buttons need Firebase.
    String? extra(String k) =>
        firebase == null || (m[k] ?? '').isEmpty ? null : m[k];
    const names = {'github', 'facebook', 'discord'};
    final social = [
      for (final n in (extra('SOCIAL_LOGINS') ?? '').split(','))
        if (n.trim().isNotEmpty) n.trim(),
    ];
    if (!names.containsAll(social)) throw StateError(bad);
    return AppConfig(
      apiUrl: api,
      authority: need('AUTHORITY'),
      clientId: need('CLIENT_ID'),
      webOrigin: need('WEB_ORIGIN'),
      mqttUrl: live,
      lookBackUrl: album,
      checkinUrl: checkin,
      mapUrl: map,
      stylesUrl: styles,
      firebaseAuthKey: firebase,
      googleClientId: extra('GOOGLE_CLIENT_ID'),
      googleIosClientId: extra('GOOGLE_IOS_CLIENT_ID'),
      socialLogins: social,
    );
  }

  static const bad =
      'Config missing or invalid - copy config/example.json to config/dev.json, fill in the stack '
      'outputs, and run with --dart-define-from-file=config/dev.json';

  final String apiUrl;

  /// Cognito issuer: `https://cognito-idp.<region>.amazonaws.com/<pool id>`.
  final String authority;
  final String clientId;

  /// The web app's origin; share links are `<webOrigin>/s/<id>` and open the web share page.
  final String webOrigin;

  /// [apiUrl] without trailing slashes.
  String get api => apiUrl.replaceFirst(RegExp(r'/+$'), '');

  /// The Firebase web app's API key (public, it only names the project). Set = Firebase signs people in
  /// (travel-heatmap chapter 33); null = Cognito. Must match the server's `auth`: it takes one kind of token.
  final String? firebaseAuthKey;

  /// The Google provider's web client id; null = no Google button on Android. Only with [firebaseAuthKey].
  final String? googleClientId;

  /// The iOS client id of the same Google project; null = no Google button on the iPhone. Only with [firebaseAuthKey].
  final String? googleIosClientId;

  /// Which of github, facebook and discord get a button (`SOCIAL_LOGINS`, separated by commas): the ones the server has
  /// (`firebaseAuth.social`). Only with [firebaseAuthKey].
  final List<String> socialLogins;

  /// The user pool's API lives on the issuer's host.
  String get cognitoHost => Uri.parse(authority).host;

  /// The live broker (`wss://mqtt.daste.io.vn`); null = no live channel, `/ingest` alone, as before.
  final String? mqttUrl;

  String get web => webOrigin.replaceFirst(RegExp(r'/+$'), '');

  /// Look Back's own address (`https://album.example.com`), where trip albums open in a WebView; null = no albums.
  final String? lookBackUrl;

  /// [lookBackUrl] without trailing slashes.
  String? get lookBack => lookBackUrl?.replaceFirst(RegExp(r'/+$'), '');

  /// The check-in service on Google Cloud (`https://checkin-<n>.asia-east1.run.app`, travel-heatmap chapter 30); null =
  /// no check-ins: the button, the streak and the reminder setting are hidden.
  final String? checkinUrl;

  /// [checkinUrl] without trailing slashes.
  String? get checkin => checkinUrl?.replaceFirst(RegExp(r'/+$'), '');

  /// Where the app's own Vietnam map lives (`https://maps.daste.io.vn`, the R2 bucket's domain: `latest.json` and the
  /// `vietnam-<date>.pmtiles` it names); null = OpenStreetMap's picture tiles, as before.
  final String? mapUrl;

  /// [mapUrl] without trailing slashes.
  String? get map => mapUrl?.replaceFirst(RegExp(r'/+$'), '');

  /// The map style templates page (`https://find-me-styles.vercel.app`, travel-heatmap `styles/site`), opened in a
  /// WebView from 👤 Kiểu bản đồ; its Download buttons install a style. Null = no button (a file import still works).
  final String? stylesUrl;

  /// [stylesUrl] without trailing slashes.
  String? get styles => stylesUrl?.replaceFirst(RegExp(r'/+$'), '');
}

/// Overridden in `main.dart` (and in tests).
final appConfigProvider = Provider<AppConfig>(
  (_) => throw UnimplementedError('override appConfigProvider'),
);
