import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/features/bag/presentation/bag_sheet.dart';
import 'package:findme/features/stores/domain/map_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// What shows a store's page: a WebView. A provider so tests can put a stand-in there (a real WebView needs the phone).
/// `onUrl` tells which address it is on now.
final storeWebProvider =
    Provider<Widget Function(Uri url, {required ValueChanged<Uri> onUrl})>(
      (_) =>
          (url, {required onUrl}) => StoreWebView(url: url, onUrl: onUrl),
    );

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
        IconButton(
          icon: const Icon(Icons.open_in_browser),
          tooltip: s.openInBrowser,
          onPressed: () => unawaited(ref.read(linkOpenerProvider)(_at)),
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
  /// iPhone reports these when a page is left for another one or a link is refused: nothing failed.
  static const _notFailures = {-999, 102};

  late final WebViewController _web;
  late Uri _last = widget.url;
  bool _loading = true;
  bool _failed = false;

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
          final url = _page(c.url);
          if (url == null || !mounted) return;
          _last = url;
          widget.onUrl(url);
        },
        onPageStarted: (_) => _show(loading: true, failed: false),
        onPageFinished: (_) => _show(loading: false, failed: _failed),
        onWebResourceError: (e) {
          if (e.isForMainFrame != true || _notFailures.contains(e.errorCode)) {
            return;
          }
          _last = _page(e.url) ?? _last;
          _show(loading: false, failed: true);
        },
      ),
    );
    await _web.loadRequest(widget.url);
  }

  NavigationDecision _decide(NavigationRequest r) {
    switch (storeLink(r.url, mainFrame: r.isMainFrame)) {
      case StoreLink.stay:
        return NavigationDecision.navigate;
      case StoreLink.phone:
        unawaited(ref.read(linkOpenerProvider)(Uri.parse(r.url)));
        return NavigationDecision.prevent;
      case StoreLink.block:
        return NavigationDecision.prevent;
    }
  }

  /// [url] when it is one the page may be on.
  Uri? _page(String? url) =>
      url != null && storeLink(url, mainFrame: true) == StoreLink.stay
      ? Uri.parse(url)
      : null;

  void _show({required bool loading, required bool failed}) {
    if (!mounted) return;
    setState(() {
      _loading = loading;
      _failed = failed;
    });
  }

  void _again() {
    _show(loading: true, failed: false);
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
        if (_loading) const Center(child: CircularProgressIndicator()),
        // Over the WebView, which stays: its own error page is not for people.
        if (_failed)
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
