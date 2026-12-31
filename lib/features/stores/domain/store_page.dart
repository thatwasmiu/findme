import 'package:findme/features/stores/domain/map_store.dart';

/// Where a store's page stands, from what the WebView reports: still loading, or failed.
class StorePage {
  bool loading = true;
  bool failed = false;
  bool _shown = false; // a page has been seen
  String? _asked;
  int _times = 0;

  /// What to do with an address. Android asks again for one that turned out to be a file it can only download, and
  /// would for ever: the third time without a page in between, it goes to the browser. Not the second, which may be a
  /// quick double tap.
  StoreLink decide(String url, {required bool mainFrame}) {
    final link = storeLink(url, mainFrame: mainFrame);
    if (!mainFrame || link != StoreLink.stay) return link;
    _times = url == _asked ? _times + 1 : 1;
    _asked = url;
    if (_times < 3) return link;
    moved();
    loading = false;
    return StoreLink.phone;
  }

  /// The WebView is on a new page (or a new address of the same one).
  void moved() {
    _asked = null;
    _times = 0;
  }

  void started() {
    loading = true;
    failed = false;
  }

  /// Android also says this after an error, so it doesn't clear [failed].
  void finished() {
    loading = false;
    if (!failed) _shown = true;
  }

  void error(int code, {required bool mainFrame}) {
    // -999 (iPhone): left for another page, which reports for itself.
    if (!mainFrame || code == -999) return;
    loading = false;
    // 102 (iPhone): the page sent us to an address we refuse. The one before it, if any, is still there.
    failed = code != 102 || !_shown;
  }
}
