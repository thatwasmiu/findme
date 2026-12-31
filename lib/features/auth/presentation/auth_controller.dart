import 'dart:async';

import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/storage/prefs.dart';
import 'package:findme/core/widgets/picture.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/browser_login.dart';
import 'package:findme/features/auth/data/google_login.dart';
import 'package:findme/features/auth/data/idp_api.dart';
import 'package:findme/features/auth/data/phone_repository.dart';
import 'package:findme/features/auth/data/session_store.dart';
import 'package:findme/features/nearby/presentation/nearby_watch.dart';
import 'package:findme/features/plans/data/plan_store.dart';
import 'package:findme/features/push/presentation/push_controller.dart';
import 'package:findme/features/stores/data/store_logins.dart';
import 'package:findme/features/stores/data/stores_cache.dart';
import 'package:findme/features/tracker/data/notice_channel.dart';
import 'package:findme/features/tracker/data/tracker_store.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// noAccount: signed in, but this login has no map (e.g. the admin). otherPhone: signed in, but the account records
/// from another phone; a code moves it here (`PhoneSwitchCard`).
enum AuthPhase { loading, signedOut, signedIn, noAccount, otherPhone }

/// Which screen the app shows. Starts by checking the stored session.
class AuthController extends Notifier<AuthPhase> {
  /// In [AuthPhase.otherPhone]: where the code would go, masked by the server.
  String codeTo = '';

  /// In [AuthPhase.otherPhone]: a code was emailed, so the card asks for it.
  bool codeSent = false;

  /// Signed out because the account moved to another phone: the sign-in form says so.
  bool movedAway = false;

  /// The sign-out still going on, if any.
  Future<void>? _leaving;

  @override
  AuthPhase build() {
    unawaited(
      Future.microtask(() async {
        final auth = ref.read(authRepositoryProvider);
        final prefs = ref.read(prefsProvider);
        // Closed before its sign-out ended: finished now, not signed in again.
        if (await prefs.leaving()) return await _leave(upload: true);
        AuthPhase next;
        try {
          final t = await auth.getAccessToken();
          // Closed at the code step (to read the email, say): back to it, not to a map this phone may not open yet.
          final move = t == null ? null : await prefs.phoneMove();
          if (move != null) {
            codeTo = move.to;
            codeSent = move.sent;
          }
          next = t == null
              ? AuthPhase.signedOut
              : move == null
              ? AuthPhase.signedIn
              : AuthPhase.otherPhone;
        } on NetworkError {
          next = AuthPhase.signedIn; // a session exists but cannot be renewed offline: show the map, retry later
        }
        if (!ref.mounted || state != AuthPhase.loading) return;
        state = next;
        // No session: a trail kept from an earlier one must not wait for the next person on this phone.
        if (next == AuthPhase.signedOut) unawaited(prefs.clearToday());
      }),
    );
    return AuthPhase.loading;
  }

  /// Before a sign-in: the sign-out still going on ends first, else its last steps would wipe the new login.
  Future<void> _left() async {
    try {
      await _leaving;
    } on Object {
      // told to whoever signed out
    }
  }

  /// Rethrows the login error so the form can show it.
  Future<void> signIn(String email, String password) async {
    await _left();
    await ref.read(authRepositoryProvider).login(email, password);
    await _claimPhone();
  }

  /// With Google. False: it ended without an account (the picker was closed, or Google turned the app down; the phone
  /// cannot tell which), and nothing changed. Anything else that fails is rethrown.
  Future<bool> signInWithGoogle() async {
    await _left();
    final token = await ref.read(googleLoginProvider)!.idToken();
    if (token == null) return false;
    await ref.read(authRepositoryProvider).googleSignIn(token);
    await _claimPhone();
    return true;
  }

  /// A first password for an account that has only Google. When the sign-in is too old for that, Google's picker
  /// proves it is still the same person. False: it ended without an account, and nothing changed. Rethrows for the form.
  Future<bool> setPassword(PasswordInfo info, String password) async {
    final auth = ref.read(authRepositoryProvider);
    final google = ref.read(googleLoginProvider);
    try {
      await auth.setPassword(info, password);
    } on AuthError catch (e) {
      if (e.code != 'too-old' || google == null || info.googleId == null) {
        rethrow;
      }
      final token = await google.idToken();
      if (token == null) return false;
      await auth.setPassword(info, password, googleToken: token);
    }
    return true;
  }

  /// With GitHub, Facebook or Discord. Null: signed in, or the page was closed (nothing changes). A [SocialProof]: the
  /// server does not know this login yet, so an email must be proven first ([proveEmail]).
  Future<SocialProof?> signInWithSocial(String provider) async {
    final back = await ref.read(socialPageProvider).ask(provider);
    return back == null ? null : await proveEmail(back);
  }

  /// With `email`: sends a code there. With `code`: the right one signs in. Rethrows for the card to show.
  Future<SocialProof?> proveEmail(
    SocialProof proof, {
    String email = '',
    String code = '',
  }) async {
    await _left();
    final next = await ref
        .read(authRepositoryProvider)
        .socialSignIn(proof, email: email, code: code);
    if (next == null) await _claimPhone();
    return next;
  }

  /// Signed in at the provider; now this must be the account's one phone.
  Future<void> _claimPhone() async {
    final auth = ref.read(authRepositoryProvider);
    movedAway = false;
    // What a sign-out that failed left behind; its mark would sign this login out at the next start.
    await ref.read(prefsProvider).clear();
    final String? to;
    try {
      to = await ref.read(phoneRepositoryProvider).claim();
    } on AccountMissing {
      await _endOthersTracking();
      noAccount();
      return;
    } on Object {
      await auth.logout(); // not signed in until the server says this is the account's phone
      rethrow;
    }
    if (to != null) {
      codeTo = to;
      codeSent = false;
      await ref.read(prefsProvider).savePhoneMove((to: to, sent: false));
      state = AuthPhase.otherPhone;
      return;
    }
    await _enter();
  }

  /// Emails the code. Rethrows for the card to show.
  Future<void> sendCode() async {
    await ref.read(phoneRepositoryProvider).sendCode();
    codeSent = true;
    await ref.read(prefsProvider).savePhoneMove((to: codeTo, sent: true));
  }

  /// The emailed code: the account moves to this phone, the other one stops. Rethrows for the card to show.
  Future<void> switchPhone(String code) async {
    await ref.read(phoneRepositoryProvider).confirm(code);
    await _enter();
  }

  Future<void> _enter() async {
    await _endOthersTracking();
    await ref.read(prefsProvider).savePhoneMove(null);
    state = AuthPhase.signedIn;
  }

  Future<void> _endOthersTracking() async {
    // Another account on this phone: the previous one's tracking (its token, its unsent points) ends first, so
    // nobody's points go out under someone else's token.
    final auth = ref.read(authRepositoryProvider);
    final owner = await ref.read(trackerStoreProvider).owner();
    if (owner != null && owner != subOf(await auth.getAccessToken() ?? '')) {
      await ref.read(trackerControllerProvider.notifier).forget();
    }
  }

  /// A deliberate sign-out also ends tracking on this phone (a lapsed session, [expired], does not).
  Future<void> signOut() => _leave(upload: true);

  /// The server says the account records from another phone now: this one stops recording and signs out. Points not
  /// sent yet are dropped (the server takes none from here). Several calls can hear it at once; only the first acts,
  /// and while the account is being moved here it means nothing new.
  Future<void> otherPhone() async {
    if (state == AuthPhase.signedOut || state == AuthPhase.otherPhone) return;
    movedAway = true;
    unawaited(ref.read(noticeChannelProvider).show('Find Me', s.movedAway));
    await _leave(upload: false);
  }

  /// Signed out on screen at once; the rest can take seconds on a bad network. A second call joins the first.
  Future<void> _leave({required bool upload}) =>
      _leaving ??= _finishLeaving(upload: upload)
          .whenComplete(() => _leaving = null);

  Future<void> _finishLeaving({required bool upload}) async {
    final leavePush = ref.read(pushSignOutProvider);
    final prefs = ref.read(prefsProvider);
    state = AuthPhase.signedOut;
    try {
      await Future.wait([
        prefs.saveLeaving(),
        ref.read(trackerControllerProvider.notifier).forget(upload: upload),
        // Before logout: the server call needs the session. This phone stops getting the account's pushes.
        leavePush(),
      ]);
    } on Object catch (e, st) {
      // Storage or file trouble must not keep the session alive.
      reportQuiet('sign-out: cleaning up failed', e, st);
    }
    await Future.wait([
      ref.read(authRepositoryProvider).logout(),
      ref.read(planStoreProvider).clear(),
      ref.read(storesCacheProvider).clear(),
      ref.read(forgetStoreLoginsProvider)(),
      ref.read(nearbyWatchProvider).clear(),
      forgetPictures(ref.read(pictureCacheProvider)),
      _leaveGoogle(),
    ]);
    await prefs.clear(); // last: it says the sign-out is done
  }

  /// So the next person picks their own Google account. Best effort.
  Future<void> _leaveGoogle() async {
    try {
      await ref
          .read(googleLoginProvider)
          ?.signOut()
          .timeout(const Duration(seconds: 5));
    } on Object catch (e, st) {
      reportQuiet('sign-out: Google failed', e, st);
    }
  }

  /// The server said 401 (or the session is gone). Tracking carries on: its token is not the session's.
  void expired() {
    state = AuthPhase.signedOut;
    // The next login may be someone else: forget where this account's map was and whom it showed.
    unawaited(ref.read(prefsProvider).clear());
    unawaited(ref.read(planStoreProvider).clear());
    unawaited(ref.read(storesCacheProvider).clear());
    unawaited(ref.read(forgetStoreLoginsProvider)());
    unawaited(ref.read(nearbyWatchProvider).clear());
    forgetPicturesSoon(ref.read(pictureCacheProvider));
  }

  /// The server said 403. Like the web: a login without a map forgets today's trail kept on this phone.
  void noAccount() {
    state = AuthPhase.noAccount;
    unawaited(ref.read(prefsProvider).clearToday());
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthPhase>(
  AuthController.new,
);

/// True while signed in. Every account-scoped provider watches this, so leaving the signed-in phase rebuilds it
/// empty: the next person to sign in on this phone never sees the previous account's trail or friends.
final signedInProvider = Provider<bool>(
  (ref) => ref.watch(authControllerProvider) == AuthPhase.signedIn,
);
