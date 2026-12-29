import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/features/bag/presentation/bag_sheet.dart';
import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/look_file.dart';
import 'package:findme/features/looks/data/picture_sets.dart';
import 'package:findme/features/looks/presentation/own_picker.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/presentation/map_style_setting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// What a tap on a link in the templates page does.
enum GalleryLink {
  /// Another page of the templates site: open it here.
  stay,

  /// A template on the templates site, a map style (`/packs/<id>.json`) or a look file (`/looks/<id>.json`): download it
  /// and install it.
  install,

  /// Another https address: the phone's browser.
  outside,

  /// Anything else (http, other schemes): nothing.
  block,
}

final _packPath = RegExp(r'^/(packs|looks)/[a-z0-9-]+\.json$');

/// Sorts a link the page wants to open, against the templates site's address [home].
GalleryLink galleryLink(Uri home, String url) {
  final u = Uri.tryParse(url);
  if (u == null || u.scheme != 'https') return GalleryLink.block;
  if (u.host != home.host || u.hasPort != home.hasPort) {
    return GalleryLink.outside;
  }
  return _packPath.hasMatch(u.path) ? GalleryLink.install : GalleryLink.stay;
}

/// Downloads a pack file. Swapped in tests (tests never touch the network).
typedef PackFetcher = Future<Uint8List> Function(Uri);

/// Reads at most [maxPackBytes] (a bigger file throws [StylePackError] tooBig) and follows no redirect, so the file
/// comes from the templates site itself.
Future<Uint8List> fetchPack(Uri uri) async {
  final dio = appDio();
  try {
    final res = await dio.getUri<ResponseBody>(
      uri,
      options: Options(
        responseType: ResponseType.stream,
        followRedirects: false,
        receiveTimeout: const Duration(seconds: 30),
      ),
    );
    final body = res.data;
    if (res.statusCode != 200 || body == null) {
      throw StateError('pack ${res.statusCode}');
    }
    final out = BytesBuilder(copy: false);
    await for (final chunk in body.stream) {
      out.add(chunk);
      if (out.length > maxPackBytes) {
        throw const StylePackError(StylePackProblem.tooBig);
      }
    }
    return out.takeBytes();
  } finally {
    dio.close(force: true);
  }
}

final packFetcherProvider = Provider<PackFetcher>((_) => fetchPack);

/// What shows the templates page: a WebView. A provider so tests can put a stand-in there (a real WebView needs the
/// phone). The second argument is called with a pack file's address when its Download button is tapped.
final styleGalleryWebProvider =
    Provider<Widget Function(Uri, void Function(Uri))>(
      (_) =>
          (home, onPack) => StyleGalleryWebView(home: home, onPack: onPack),
    );

/// 👤 → Kho kiểu: the templates page inside the app. Download installs a template and picks it.
class StyleGalleryScreen extends ConsumerStatefulWidget {
  const StyleGalleryScreen({required this.home, super.key});

  final Uri home;

  static Future<void> open(BuildContext context, Uri home) {
    final route = MaterialPageRoute<void>(
      settings: Screen.styleGallery.route,
      builder: (_) => StyleGalleryScreen(home: home),
    );
    return Navigator.of(context).push(route);
  }

  @override
  ConsumerState<StyleGalleryScreen> createState() => _StyleGalleryScreenState();
}

class _StyleGalleryScreenState extends ConsumerState<StyleGalleryScreen> {
  bool _busy = false;

  Future<void> _install(Uri pack) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      final bytes = await ref.read(packFetcherProvider)(pack);
      final name = pack.path.startsWith('/looks/')
          ? await ref.read(lookFilesProvider).use(bytes)
          : await ref.read(mapStyleChoiceProvider.notifier).import(bytes);
      message = s.mapStyleInstalled(name);
    } on StylePackError catch (e) {
      message = s.mapStyleError(stylePackReason(e.problem));
    } on ImportError catch (e) {
      message = s.mapStyleError(importReason(e, PickKind.file, maxPackBytes));
    } on PictureSetError catch (e) {
      message = s.mapStyleError(importReason(e, PickKind.file, maxPackBytes));
    } on Object {
      message = s.mapStyleGalleryFailed;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(s.mapStyleGalleryTitle)),
    body: SafeArea(
      child: Stack(
        children: [
          ref.watch(styleGalleryWebProvider)(widget.home, _install),
          if (_busy) const Center(child: CircularProgressIndicator()),
        ],
      ),
    ),
  );
}

/// The WebView itself. It stays on the templates site; a pack link is handed to [onPack] instead of downloading, and
/// any other https link opens in the phone's browser. The page has no scripts, so none run here either.
class StyleGalleryWebView extends ConsumerStatefulWidget {
  const StyleGalleryWebView({
    required this.home,
    required this.onPack,
    super.key,
  });

  final Uri home;
  final void Function(Uri) onPack;

  @override
  ConsumerState<StyleGalleryWebView> createState() =>
      _StyleGalleryWebViewState();
}

class _StyleGalleryWebViewState extends ConsumerState<StyleGalleryWebView> {
  late final WebViewController _web;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final open = ref.read(linkOpenerProvider);
    _web = WebViewController();
    unawaited(_web.setJavaScriptMode(JavaScriptMode.disabled));
    unawaited(
      _web.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (r) {
            switch (galleryLink(widget.home, r.url)) {
              case GalleryLink.stay:
                return NavigationDecision.navigate;
              case GalleryLink.install:
                widget.onPack(Uri.parse(r.url));
              case GalleryLink.outside:
                unawaited(open(Uri.parse(r.url)));
              case GalleryLink.block:
                break;
            }
            return NavigationDecision.prevent;
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      ),
    );
    unawaited(_web.loadRequest(widget.home));
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      WebViewWidget(controller: _web),
      if (_loading) const Center(child: CircularProgressIndicator()),
    ],
  );
}
