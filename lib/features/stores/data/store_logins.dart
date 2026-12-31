import 'dart:async';

import 'package:findme/core/crash/quiet_failures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// At sign-out: the next person must not be signed in to a shop as the last one. Best effort.
/// ponytail: cookies only; a page's localStorage stays, clear it per WebView if a store keeps logins there.
final forgetStoreLoginsProvider = Provider<Future<void> Function()>(
  (_) => () async {
    try {
      await WebViewCookieManager().clearCookies().timeout(
        const Duration(seconds: 5),
      );
    } on Object catch (e, st) {
      reportQuiet('sign-out: web cookies stayed', e, st);
    }
  },
);
