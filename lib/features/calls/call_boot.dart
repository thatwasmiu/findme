import 'dart:async';

import 'package:findme/core/storage/prefs.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/calls/data/call_channel.dart';
import 'package:findme/features/calls/data/call_media.dart';
import 'package:findme/features/calls/data/call_wire.dart';
import 'package:findme/features/calls/data/calls_repository.dart';
import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/domain/call_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// A phone that rings while the app is closed: Android's `RingService` runs the Dart entrypoint `callRing` (in
/// `main.dart`). It tells the caller that this phone rings, stops the ringing when they give up, and passes a Decline on.
/// Picking up opens the app, whose own engine takes the call over and ends this one. The microphone is never used here.
Future<ProviderContainer> ringHeadless(List<Override> overrides) async {
  final c = ProviderContainer(
    overrides: [
      ...overrides,
      signedInProvider.overrideWithValue(true), // checked below
    ],
  );
  final channel = c.read(callChannelProvider);
  final ring = (await channel.take())?.ring;
  if (ring == null) return c;
  final wire = c.read(callWireProvider);
  final signedIn =
      !await c.read(prefsProvider).leaving() &&
      await c.read(authRepositoryProvider).account() != null;
  if (wire == null || !signedIn) {
    await channel.over(ring, missed: false);
    return c;
  }
  late final CallSession call;
  call = CallSession.into(
    ring: ring,
    join: c.read(callsRepositoryProvider).join,
    wire: wire(),
    media: c.read(callMediaProvider)(),
    changed: () {
      // A Decline ends it too, but only once the caller has heard it (below).
      if (call.over && call.end != CallEnd.declined) {
        unawaited(channel.over(ring, missed: call.end == CallEnd.missed));
      }
    },
  );
  channel.listen((w) {
    if (w.act == CallAct.decline) {
      unawaited(call.refuse().then((_) => channel.over(ring, missed: false)));
    }
  });
  unawaited(call.start());
  return c;
}
