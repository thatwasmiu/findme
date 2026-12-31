import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/features/bag/presentation/bag_sheet.dart';
import 'package:findme/features/stores/domain/map_store.dart';
import 'package:findme/features/stores/domain/store_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// What shows a store's page: a WebView. A provider so tests can put a stand-in there (a real WebView needs the phone).
/// `onUrl` tells which address it is on now.
final storeWebProvider =
    Provider<Widget Function(Uri url, {required ValueChanged<Uri> onUrl})>(
      (_) =>
          (url, {required onUrl}) => StoreWebView(url: url, onUrl: onUrl),
    );

/// Hands [uri] to the phone. No app for it: nothing happens (the error would carry the address to the crash reports).
Future<void> _outside(WidgetRef ref, Uri uri) async {
  try {
    await ref.read(linkOpenerProvider)(uri);
  } on PlatformException {
    // Nothing to open it with.
  }
}

/// A store's web page inside the app, under a bar with the store's name and the website shown now. The page is someone
/// else's: it gets the store's own link and nothing from Find Me.
class StoreScreen extends ConsumerStatefulWidget {
  const StoreScreen({required this.store, super.key});

  final MapStore store;

  static Future<void> open(BuildContext context, MapStore store) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          settings: Screen.store.route,
          builder: (_) => StoreScreen(store: store),
        ),
      );

  @override
  ConsumerState<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends ConsumerState<StoreScreen> {
  late Uri _at = widget.store.url;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      // pop, not maybePop: back walks the page's history, ✕ always leaves.
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: s.close,
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.store.name, overflow: TextOverflow.ellipsis),
          Text(
            _at.host,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        // iPhone has no back button of its own. maybePop: the page answers (its PopScope).
        IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: s.storeBack,
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        IconButton(
          icon: const Icon(Icons.open_in_browser),
          tooltip: s.openInBrowser,
          onPressed: () => unawaited(_outside(ref, _at)),
        ),
      ],
    ),
    body: SafeArea(
      child: ref.watch(storeWebProvider)(
        widget.store.url,
        onUrl: (url) {
          if (mounted) setState(() => _at = url);
        },
      ),
    ),
  );
}

/// The WebView itself. No JavaScript channel, no extra headers, no camera, microphone or (Android) location.
class StoreWebView extends ConsumerStatefulWidget {
  const StoreWebView({required this.url, required this.onUrl, super.key});

  final Uri url;
  final ValueChanged<Uri> onUrl;

  @override
  ConsumerState<StoreWebView> createState() => _StoreWebViewState();
}

class _StoreWebViewState extends ConsumerState<StoreWebView> {
  late final WebViewController _web;
  late Uri _last = widget.url;
  final _page = StorePage();

  @override
  void initState() {
    super.initState();
    // Without this the iPhone plugin asks for camera and microphone in Find Me's name.
    _web = WebViewController(onPermissionRequest: (r) => unawaited(r.deny()));
    unawaited(_start());
  }

  /// In order: the rules are in place before the page loads.
  Future<void> _start() async {
    await _web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await _web.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: _decide,
        onUrlChange: (c) {
          _page.moved();
          final url = _https(c.url);
          if (url == null || !mounted) return;
          _last = url;
          widget.onUrl(url);
        },
        onPageStarted: (_) => _tell(_page.started),
        onPageFinished: (_) => _tell(_page.finished),
        onWebResourceError: (e) {
          final main = e.isForMainFrame ?? false;
          _tell(() => _page.error(e.errorCode, mainFrame: main));
          if (main && _page.failed) _last = _https(e.url) ?? _last;
        },
      ),
    );
    if (mounted) await _web.loadRequest(widget.url);
  }

  /// The page goes with the screen: the WebView itself lives on for a while, and a game's music with it.
  @override
  void dispose() {
    unawaited(_stop(_web));
    super.dispose();
  }

  static Future<void> _stop(WebViewController web) async {
    await web.setNavigationDelegate(
      NavigationDelegate(),
    ); // ours refuses about:blank
    await web.loadRequest(Uri.parse('about:blank'));
  }

  NavigationDecision _decide(NavigationRequest r) {
    if (!mounted) return NavigationDecision.prevent;
    late final StoreLink link;
    _tell(() => link = _page.decide(r.url, mainFrame: r.isMainFrame));
    switch (link) {
      case StoreLink.stay:
        return NavigationDecision.navigate;
      case StoreLink.phone:
        unawaited(_outside(ref, Uri.parse(r.url)));
        return NavigationDecision.prevent;
      case StoreLink.block:
        return NavigationDecision.prevent;
    }
  }

  /// [url] when it is one the page may be on.
  Uri? _https(String? url) =>
      url != null && storeLink(url, mainFrame: true) == StoreLink.stay
      ? Uri.parse(url)
      : null;

  void _tell(void Function() change) {
    if (mounted) setState(change);
  }

  void _again() {
    _tell(_page.started);
    unawaited(_web.loadRequest(_last));
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false, // Android back: the page before, and out of the first one
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_back());
    },
    child: Stack(
      children: [
        WebViewWidget(controller: _web),
        if (_page.loading) const Center(child: CircularProgressIndicator()),
        // Over the WebView, which stays: its own error page is not for people.
        if (_page.failed)
          Positioned.fill(
            child: ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Notice(s.storeCantOpen, error: true),
                    TextButton(onPressed: _again, child: Text(s.tryAgain)),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
