import 'dart:async';

import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/together/data/together_repository.dart';
import 'package:findme/features/together/domain/together.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

/// Where this phone last was, without asking for anything (no permission prompt, no GPS start): null if unknown.
typedef LastSpot = Future<({double lat, double lon})?> Function();

Future<({double lat, double lon})?> _lastKnown() async {
  try {
    final p = await Geolocator.getLastKnownPosition().timeout(
      const Duration(seconds: 2),
    );
    return p == null ? null : (lat: p.latitude, lon: p.longitude);
  } on Object {
    return null; // no permission or no fix yet: the moment just has no place
  }
}

final lastSpotProvider = Provider<LastSpot>((_) => _lastKnown);

/// Your together moments and the asks waiting on you (👥 shows them on each friend's card). Read when 👥 opens and
/// when a together push arrives; signing out forgets them.
class TogetherController extends Notifier<TogetherState> {
  @override
  TogetherState build() {
    ref.watch(signedInProvider);
    return TogetherState.empty;
  }

  Future<void> refresh() async {
    try {
      final next = await ref.read(togetherRepositoryProvider).load();
      if (ref.mounted) state = next;
    } on Object catch (e, st) {
      // Offline, or an older server without the route: the cards just show no moments.
      reportQuiet('together: load failed', e, st);
    }
  }

  /// Your tap on a friend's Together. Throws like the friends API (the sheet shows why).
  Future<TapResult> tap(String id) async {
    final spot = await ref.read(lastSpotProvider)();
    final r = await ref
        .read(togetherRepositoryProvider)
        .tap(id, lat: spot?.lat, lon: spot?.lon);
    final m = r.moment;
    if (m != null && ref.mounted) state = state.kept(m);
    return r;
  }
}

final togetherControllerProvider =
    NotifierProvider<TogetherController, TogetherState>(TogetherController.new);
