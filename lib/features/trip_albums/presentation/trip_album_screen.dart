import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/features/bag/presentation/bag_sheet.dart';
import 'package:findme/features/trip_albums/data/trip_albums_repository.dart';
import 'package:findme/features/trip_albums/domain/trip_album.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// What shows the album page: a WebView on Look Back's own address. A provider so tests can put a stand-in there
/// (a real WebView needs the phone).
final tripAlbumWebProvider = Provider<Widget Function(Uri)>(
  (_) =>
      (uri) => AlbumWebView(uri: uri),
);

/// 📖 A trip album, read-only, as Look Back draws it (page flips, videos), inside the app.
class TripAlbumScreen extends ConsumerStatefulWidget {
  const TripAlbumScreen({required this.album, super.key});

  final TripAlbum album;

  static Future<void> open(BuildContext context, TripAlbum album) {
    final route = MaterialPageRoute<void>(
      settings: Screen.tripAlbum.route,
      builder: (_) => TripAlbumScreen(album: album),
    );
    return Navigator.of(context).push(route);
  }

  @override
  ConsumerState<TripAlbumScreen> createState() => _TripAlbumScreenState();
}

class _TripAlbumScreenState extends ConsumerState<TripAlbumScreen> {
  Uri? _uri;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final repo = ref.read(tripAlbumsRepositoryProvider);
    final uri = await repo.viewer(widget.album.id);
    if (!mounted) return;
    setState(() {
      _uri = uri;
      _failed = uri == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final uri = _uri;
    final Widget body;
    if (uri != null) {
      body = ref.watch(tripAlbumWebProvider)(uri);
    } else if (_failed) {
      body = Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Notice(s.albumCantOpen, error: true),
            TextButton(
              onPressed: () => unawaited(_load()),
              child: Text(s.tryAgain),
            ),
          ],
        ),
      );
    } else {
      body = const Center(child: CircularProgressIndicator());
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.album.title)),
      body: SafeArea(child: body),
    );
  }
}

/// The WebView itself. It stays on Look Back's address; any other link opens in the phone's browser.
class AlbumWebView extends ConsumerStatefulWidget {
  const AlbumWebView({required this.uri, super.key});

  final Uri uri;

  @override
  ConsumerState<AlbumWebView> createState() => _AlbumWebViewState();
}

class _AlbumWebViewState extends ConsumerState<AlbumWebView> {
  late final WebViewController _web;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final host = widget.uri.host;
    final open = ref.read(linkOpenerProvider);
    _web = WebViewController();
    unawaited(_web.setJavaScriptMode(JavaScriptMode.unrestricted));
    unawaited(
      _web.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (r) {
            final u = Uri.tryParse(r.url);
            if (u != null && u.scheme == 'https' && u.host == host) {
              return NavigationDecision.navigate;
            }
            if (u != null && u.scheme == 'https') unawaited(open(u));
            return NavigationDecision.prevent;
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      ),
    );
    unawaited(_web.loadRequest(widget.uri));
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      WebViewWidget(controller: _web),
      if (_loading) const Center(child: CircularProgressIndicator()),
    ],
  );
}
