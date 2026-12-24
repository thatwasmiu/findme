import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/update/data/play_updates.dart';
import 'package:findme/features/update/data/update_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the Play update stands for this run of the app.
enum UpdateState {
  /// Nothing to do (no update, or not asked yet).
  idle,

  /// Play's update box is up, or the download runs in the background.
  busy,

  /// Downloaded: the app shows "Restart" (guide 28).
  ready,
}

/// Asks Google Play for a newer build when the app starts and when it comes back to the front, and lets Play show
/// its own update box: one tap on Update downloads in the background, then a restart installs it. On a copy Play did
/// not install (debug build, sideloaded APK, iPhone) nothing happens.
class UpdateController extends Notifier<UpdateState> {
  /// Coming back to the front asks Play again at most this often (starting the app always asks).
  static const recheckAfter = Duration(hours: 6);

  /// "Not now" on a build: not asked again for that build for this long. A newer build asks at once.
  static const quietAfterNo = Duration(days: 2);

  DateTime? _lastCheck;

  @override
  UpdateState build() => UpdateState.idle;

  /// [resumed]: the app came back to the front (asks only if the last ask is [recheckAfter] old).
  Future<void> check({bool resumed = false}) async {
    if (state != UpdateState.idle) return;
    final now = ref.read(nowProvider)();
    final last = _lastCheck;
    if (resumed && last != null && now.difference(last) < recheckAfter) {
      return;
    }
    _lastCheck = now;
    state = UpdateState.busy; // one ask at a time
    final play = ref.read(playUpdatesProvider);
    final update = await play.check();
    if (!ref.mounted) return;
    if (update == null) {
      state = UpdateState.idle;
      return;
    }
    if (update.downloaded) {
      state =
          UpdateState.ready; // downloaded earlier, the restart was never tapped
      return;
    }
    final no = await ref.read(updateStoreProvider).declined();
    if (!ref.mounted) return;
    if (no != null &&
        no.versionCode >= update.versionCode &&
        now.difference(no.at) < quietAfterNo) {
      state = UpdateState.idle;
      return;
    }
    final UpdateAnswer answer;
    if (update.flexible) {
      answer = await play.startFlexible();
    } else if (update.immediate) {
      answer = await play.startImmediate();
    } else {
      state = UpdateState.idle; // Play allows neither now (e.g. low storage)
      return;
    }
    if (!ref.mounted) return;
    if (answer == UpdateAnswer.declined) {
      await ref
          .read(updateStoreProvider)
          .saveDeclined(update.versionCode, ref.read(nowProvider)());
    }
    if (!ref.mounted) return;
    state = answer == UpdateAnswer.done && update.flexible
        ? UpdateState.ready
        : UpdateState.idle;
  }

  /// "Restart": Play installs the downloaded build and reopens the app.
  Future<void> install() => ref.read(playUpdatesProvider).install();
}

final updateControllerProvider =
    NotifierProvider<UpdateController, UpdateState>(UpdateController.new);
