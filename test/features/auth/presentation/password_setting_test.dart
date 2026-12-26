import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/auth/data/google_login.dart';
import 'package:findme/features/auth/data/idp_api.dart';
import 'package:findme/features/auth/presentation/account_sheet.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/auth/presentation/password_setting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import 'welcome_screen_test.dart' show FakeGoogle;

const _none = PasswordInfo(has: false, email: 'dat@x.vn', googleId: 'g1');
const _has = PasswordInfo(has: true, email: 'dat@x.vn', googleId: 'g1');

void main() {
  setUpAll(() => registerFallbackValue(_none));

  late MockAuth auth;
  late PasswordInfo? info;
  late FakeGoogle google;

  setUp(() {
    info = _none;
    google = FakeGoogle('G');
    auth = fakeAuth();
    when(auth.passwordInfo).thenAnswer((_) async => info);
    when(() => auth.canReset).thenReturn(true);
    when(() => auth.resetPassword(any())).thenAnswer((_) async {});
    when(() => auth.changePassword(any(), any(), any())).thenAnswer((_) async {
      info = _has;
    });
    when(
      () => auth.setPassword(
        any(),
        any(),
        googleToken: any(named: 'googleToken'),
      ),
    ).thenAnswer((_) async => info = _has);
  });

  Future<ProviderContainer> open(WidgetTester t, {bool unfold = true}) async {
    tallView(t);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(auth: auth),
          googleLoginProvider.overrideWithValue(google),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: AccountSheet()),
        ),
      ),
    );
    await t.pumpAndSettle();
    if (unfold) {
      await t.tap(find.text('Mật khẩu'));
      await t.pumpAndSettle();
    }
    return ProviderScope.containerOf(t.element(find.byType(AccountSheet)));
  }

  Future<void> type(WidgetTester t, {String? current, String? next}) async {
    if (current != null) {
      await t.enterText(find.byKey(const Key('current-password')), current);
    }
    if (next != null) {
      await t.enterText(find.byKey(const Key('new-password')), next);
    }
    await t.tap(find.text(s.savePassword));
    await t.pumpAndSettle();
  }

  VerificationResult sets(String next, [String? token]) =>
      verify(() => auth.setPassword(any(), next, googleToken: token));

  testWidgets('joined with Google: sets a first one, then it is a change', (
    t,
  ) async {
    await open(t);
    expect(find.text('Chưa đặt'), findsOneWidget);
    expect(find.textContaining('dat@x.vn'), findsOneWidget);
    expect(find.byKey(const Key('current-password')), findsNothing);
    await type(t, next: 'Abc-1234');
    sets('Abc-1234').called(1);
    expect(find.text('Đã đặt'), findsOneWidget);
    expect(find.text(s.passwordSavedElsewhere), findsOneWidget);
    expect(find.byKey(const Key('current-password')), findsOneWidget);
    // Nothing typed stays on screen.
    for (final f in t.widgetList<TextField>(find.byType(TextField))) {
      expect(f.controller!.text, isEmpty);
      expect(f.obscureText, isTrue);
    }
  });

  testWidgets('has one: the current one is needed, and a wrong one is said', (
    t,
  ) async {
    info = _has;
    await open(t);
    await type(t, next: 'New-1234');
    expect(find.text('Mật khẩu hiện tại chưa đúng.'), findsOneWidget);
    verifyNever(() => auth.changePassword(any(), any(), any()));

    when(() => auth.changePassword(any(), 'Old-1234', any()))
        .thenThrow(const AuthError('current-password'));
    await type(t, current: 'Old-1234');
    expect(find.text('Mật khẩu hiện tại chưa đúng.'), findsOneWidget);
    // What was typed stays, to be fixed.
    await type(t, current: 'Old-12345');
    verify(() => auth.changePassword(any(), 'Old-12345', 'New-1234')).called(1);
    expect(find.text(s.passwordSavedElsewhere), findsOneWidget);
  });

  testWidgets('a weak one never leaves the phone', (t) async {
    await open(t);
    for (final p in [
      '',
      'Ab-1',
      'abc-1234',
      'ABC-1234',
      'Abcdefg-',
      'Abcd1234',
    ]) {
      await type(t, next: p);
      expect(find.text(s.authBadPassword), findsOneWidget);
    }
    verifyNever(
      () => auth.setPassword(
        any(),
        any(),
        googleToken: any(named: 'googleToken'),
      ),
    );
  });

  testWidgets('signed in long ago: Google asks, then it is saved', (t) async {
    when(() => auth.setPassword(any(), any()))
        .thenThrow(const AuthError('too-old'));
    await open(t);
    // No account back: said, and nothing typed is lost.
    google.token = null;
    await type(t, next: 'Abc-1234');
    expect(find.text('Chưa đặt'), findsOneWidget);
    expect(find.text(s.passwordGoogleUnfinished), findsOneWidget);
    expect(find.text('Abc-1234'), findsOneWidget);
    google.token = 'G';
    await type(t);
    sets('Abc-1234', 'G').called(1);
    expect(find.text('Đã đặt'), findsOneWidget);
  });

  testWidgets('the link: mailed to the address of the account', (t) async {
    info = _has;
    await open(t);
    await t.tap(find.text(s.passwordLink));
    await t.pumpAndSettle();
    verify(() => auth.resetPassword('dat@x.vn')).called(1);
    expect(find.text(s.passwordLinkSent('dat@x.vn')), findsOneWidget);
  });

  testWidgets('the eye shows what is typed', (t) async {
    await open(t);
    bool hidden() =>
        t.widget<TextField>(find.byKey(const Key('new-password'))).obscureText;
    expect(hidden(), isTrue);
    await t.tap(find.byTooltip('Hiện mật khẩu'));
    await t.pump();
    expect(hidden(), isFalse);
  });

  testWidgets('Cognito: no link, and no word about other places', (t) async {
    info = const PasswordInfo(has: true);
    when(() => auth.canReset).thenReturn(false);
    await open(t);
    expect(find.text(s.passwordLink), findsNothing);
    await type(t, current: 'Old-1234', next: 'New-1234');
    expect(find.text('Đã lưu mật khẩu mới.'), findsOneWidget);
  });

  testWidgets('an unproven address: no row at all', (t) async {
    info = const PasswordInfo(has: false, email: 'dat@x.vn', proven: false);
    await open(t, unfold: false);
    expect(find.text('Mật khẩu'), findsNothing);
  });

  testWidgets('GitHub and the like: told about the link', (t) async {
    info = const PasswordInfo(has: true, email: 'dat@x.vn', social: true);
    await open(t);
    expect(find.text(s.passwordSocial), findsOneWidget);
  });

  testWidgets('could not ask: says so, and asks again', (t) async {
    when(auth.passwordInfo).thenThrow(const NetworkError());
    await open(t);
    expect(find.text(s.cantConnect), findsOneWidget);
    when(auth.passwordInfo).thenAnswer((_) async => info);
    await t.tap(find.text(s.tryAgain));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('new-password')), findsOneWidget);
  });

  testWidgets('no longer signed in: the sign-in form', (t) async {
    info = _has;
    when(() => auth.changePassword(any(), any(), any()))
        .thenThrow(const AuthExpired());
    final c = await open(t);
    await type(t, current: 'Old-1234', next: 'New-1234');
    expect(c.read(authControllerProvider), AuthPhase.signedOut);
  });

  testWidgets('a small phone with large text shows it all', (t) async {
    info = const PasswordInfo(has: true, email: 'dat@x.vn', social: true);
    await open(t);
    t.view.physicalSize = const Size(320, 640);
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pump();
    expect(t.takeException(), isNull);
    await t.ensureVisible(find.text(s.passwordLink));
    await t.pump();
    expect(t.takeException(), isNull);
  });

  test('the rules', () {
    expect(strongPassword('Abc-1234'), isTrue);
    expect(strongPassword('Abc-123'), isFalse);
  });
}
