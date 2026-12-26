import 'dart:async';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/features/auth/data/browser_login.dart';
import 'package:findme/features/auth/data/google_login.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/auth/presentation/welcome_screen.dart';
import 'package:findme/features/bag/presentation/bag_sheet.dart'
    show linkOpenerProvider;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';

class FakeGoogle implements GoogleLogin {
  FakeGoogle(this.token);
  String? token;
  int outs = 0;
  @override
  Future<String?> idToken() async => token;
  @override
  Future<void> signOut() async => outs++;
}

Widget app(MockAuth auth, {FakePhone? phone, FakeGoogle? google}) =>
    ProviderScope(
      overrides: [
        ...baseOverrides(auth: auth, phone: phone),
        if (google != null) googleLoginProvider.overrideWithValue(google),
      ],
      child: MaterialApp(theme: buildTheme(), home: const WelcomeScreen()),
    );

void main() {
  testWidgets('loading, then the welcome line and the form', (t) async {
    final gate = Completer<String?>();
    final auth = fakeAuth();
    when(auth.getAccessToken).thenAnswer((_) => gate.future);
    await t.pumpWidget(app(auth));
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == 'assets/images/logo.png',
      ),
      findsOneWidget,
    );
    expect(find.text('Find Me'), findsOneWidget);
    expect(find.text('Đang khởi động…'), findsOneWidget);
    gate.complete(null);
    await t.pumpAndSettle();
    expect(
      find.text(
        'Mọi nơi bạn đã đi qua, gói gọn trong một tấm bản đồ xinh xắn.',
      ),
      findsOneWidget,
    );
    expect(find.text('Đăng nhập'), findsOneWidget);
  });

  testWidgets(
    'wrong password shows the web message; busy label while waiting',
    (t) async {
      final auth = fakeAuth(token: null);
      final gate = Completer<void>();
      when(() => auth.login(any(), any())).thenAnswer((_) => gate.future);
      await t.pumpWidget(app(auth));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('email')), 'me@x.vn');
      await t.enterText(find.byKey(const Key('password')), 'pw');
      await t.tap(find.text('Đăng nhập'));
      await t.pump();
      expect(find.text('Đợi chút…'), findsOneWidget);
      gate.completeError(const AuthError('NotAuthorizedException'));
      await t.pumpAndSettle();
      expect(find.text('Sai email hoặc mật khẩu.'), findsOneWidget);
      verify(() => auth.login('me@x.vn', 'pw')).called(1);
    },
  );

  testWidgets('no account: points to the web admin page and offers sign out', (
    t,
  ) async {
    final auth = fakeAuth();
    await t.pumpWidget(app(auth));
    await t.pumpAndSettle();
    final c = ProviderScope.containerOf(t.element(find.byType(WelcomeScreen)));
    c.read(authControllerProvider.notifier).noAccount();
    await t.pumpAndSettle();
    expect(find.text(noAccountText), findsOneWidget);
    await t.tap(find.text('Đăng xuất'));
    await t.pumpAndSettle();
    expect(c.read(authControllerProvider), AuthPhase.signedOut);
  });

  testWidgets('the account is on another phone: explains, emails a code only '
      'when asked, then lets this phone in', (t) async {
    final auth = fakeAuth(token: null);
    when(() => auth.login(any(), any())).thenAnswer((_) async {});
    final phone = FakePhone()..other = 'b•••@x.vn';
    await t.pumpWidget(app(auth, phone: phone));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('email')), 'bo@x.vn');
    await t.enterText(find.byKey(const Key('password')), 'pw');
    await t.tap(find.text('Đăng nhập'));
    await t.pumpAndSettle();
    expect(
      find.text(
        'Tài khoản này đang dùng trên một điện thoại khác. Chuyển sang máy này thì máy kia sẽ bị đăng xuất và ngừng ghi vị trí.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('phone-code')), findsNothing);
    expect(phone.calls, ['claim']);
    await t.tap(find.text('Gửi mã tới b•••@x.vn'));
    await t.pumpAndSettle();
    expect(phone.calls.last, 'send');
    phone.fail = const AuthError('code');
    await t.enterText(find.byKey(const Key('phone-code')), '000000');
    await t.tap(find.text('Chuyển sang máy này'));
    await t.pumpAndSettle();
    expect(find.text('Mã không đúng hoặc đã hết hạn.'), findsOneWidget);
    phone.fail = null;
    await t.enterText(find.byKey(const Key('phone-code')), '123456');
    await t.tap(find.text('Chuyển sang máy này'));
    await t.pumpAndSettle();
    final c = ProviderScope.containerOf(t.element(find.byType(WelcomeScreen)));
    expect(c.read(authControllerProvider), AuthPhase.signedIn);
  });

  testWidgets('the account moved to another phone: the form says why; signing '
      'out of the switch step goes back to the form', (t) async {
    final auth = fakeAuth();
    final phone = FakePhone()..other = 'x';
    when(() => auth.login(any(), any())).thenAnswer((_) async {});
    await t.pumpWidget(app(auth, phone: phone));
    await t.pumpAndSettle();
    final c = ProviderScope.containerOf(t.element(find.byType(WelcomeScreen)));
    final ctl = c.read(authControllerProvider.notifier);
    await ctl.otherPhone();
    await t.pumpAndSettle();
    const why =
        'Tài khoản này đang dùng trên một điện thoại khác, nên máy này đã đăng xuất và ngừng ghi vị trí.';
    expect(find.text(why), findsOneWidget);
    await ctl.signIn('a', 'b');
    await t.pumpAndSettle();
    await t.tap(find.text('Đăng xuất'));
    await t.pumpAndSettle();
    expect(find.text('Đăng nhập'), findsOneWidget);
    expect(find.text(why), findsNothing);
  });

  testWidgets('sign-up: register, then the emailed code, then signed in', (
    t,
  ) async {
    final auth = fakeAuth(token: null);
    when(() => auth.signUp(any(), any())).thenAnswer((_) async {});
    when(() => auth.confirmSignUp(any(), any(), any()))
        .thenAnswer((_) async {});
    when(() => auth.login(any(), any())).thenAnswer((_) async {});
    await t.pumpWidget(app(auth));
    await t.pumpAndSettle();
    await t.tap(find.text('Chưa có tài khoản? Đăng ký'));
    await t.pumpAndSettle();
    expect(find.text('Mã mời'), findsNothing); // no invite code any more
    await t.enterText(find.byKey(const Key('name')), 'Bơ');
    await t.enterText(find.byKey(const Key('email')), 'me@x.vn');
    await t.enterText(find.byKey(const Key('password')), 'pw');
    await t.tap(find.text('Tạo tài khoản'));
    await t.pumpAndSettle();
    verify(() => auth.signUp('me@x.vn', 'Bơ')).called(1);
    expect(find.text('Đã gửi mã 6 số tới email của bạn.'), findsOneWidget);
    // The password stays on the form: it goes with the code.
    expect(find.byKey(const Key('password')), findsOneWidget);

    await t.tap(find.text('Gửi lại mã'));
    await t.pumpAndSettle();
    verify(() => auth.signUp('me@x.vn', 'Bơ')).called(1); // a new code
    expect(find.text('Đã gửi lại mã.'), findsOneWidget);

    await t.enterText(find.byKey(const Key('code')), '123456');
    await t.tap(find.text('Xác nhận'));
    await t.pumpAndSettle();
    verify(() => auth.confirmSignUp('me@x.vn', '123456', 'pw')).called(1);
    verify(() => auth.login('me@x.vn', 'pw')).called(1);
    final c = ProviderScope.containerOf(t.element(find.byType(WelcomeScreen)));
    expect(c.read(authControllerProvider), AuthPhase.signedIn);
  });

  testWidgets(
    'sign-up: a refused password is fixed on the code step and sent again',
    (t) async {
      final auth = fakeAuth(token: null);
      when(() => auth.signUp(any(), any())).thenAnswer((_) async {});
      when(() => auth.confirmSignUp('me@x.vn', '123456', 'weak'))
          .thenThrow(const AuthError('InvalidPasswordException'));
      when(() => auth.confirmSignUp('me@x.vn', '123456', 'Str0ng!pw'))
          .thenAnswer((_) async {});
      when(() => auth.login(any(), any())).thenAnswer((_) async {});
      await t.pumpWidget(app(auth));
      await t.pumpAndSettle();
      await t.tap(find.text('Chưa có tài khoản? Đăng ký'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('name')), 'Bơ');
      await t.enterText(find.byKey(const Key('email')), 'me@x.vn');
      await t.enterText(find.byKey(const Key('password')), 'weak');
      await t.tap(find.text('Tạo tài khoản'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('code')), '123456');
      await t.tap(find.text('Xác nhận'));
      await t.pumpAndSettle();
      expect(
        find.text(
          'Mật khẩu cần ít nhất 8 ký tự, có chữ hoa, chữ thường, số và ký tự đặc biệt.',
        ),
        findsOneWidget,
      );
      await t.enterText(find.byKey(const Key('password')), 'Str0ng!pw');
      await t.tap(find.text('Xác nhận'));
      await t.pumpAndSettle();
      verify(() => auth.login('me@x.vn', 'Str0ng!pw')).called(1);
    },
  );

  testWidgets(
    'sign-up: an email that has an account stays on the form with the web message',
    (t) async {
      final auth = fakeAuth(token: null);
      when(() => auth.signUp(any(), any())).thenThrow(const AuthError('email'));
      await t.pumpWidget(app(auth));
      await t.pumpAndSettle();
      await t.tap(find.text('Chưa có tài khoản? Đăng ký'));
      await t.pumpAndSettle();
      for (final k in ['name', 'email', 'password']) {
        await t.enterText(find.byKey(Key(k)), 'x');
      }
      await t.tap(find.text('Tạo tài khoản'));
      await t.pumpAndSettle();
      expect(find.text('Email này đã có tài khoản.'), findsOneWidget);
      expect(find.text('Tạo tài khoản'), findsOneWidget);
      await t.tap(find.text('Quay lại đăng nhập'));
      await t.pumpAndSettle();
      expect(find.text('Đăng nhập'), findsOneWidget);
    },
  );

  testWidgets(
    'sign-in with an email the old sign-up left unconfirmed goes to sign-up',
    (t) async {
      final auth = fakeAuth(token: null);
      when(() => auth.login(any(), any()))
          .thenThrow(const AuthError('UserNotConfirmedException'));
      await t.pumpWidget(app(auth));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('email')), 'me@x.vn');
      await t.enterText(find.byKey(const Key('password')), 'pw');
      await t.tap(find.text('Đăng nhập'));
      await t.pumpAndSettle();
      expect(
        find.text('Email này chưa xác nhận: đăng ký lại để nhận mã mới nhé.'),
        findsOneWidget,
      );
      expect(find.text('Tạo tài khoản'), findsOneWidget);
    },
  );

  testWidgets('privacy policy link opens <web>/privacy.html', (t) async {
    final opened = <Uri>[];
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(auth: fakeAuth(token: null)),
          linkOpenerProvider.overrideWithValue((u) async {
            opened.add(u);
            return true;
          }),
        ],
        child: MaterialApp(theme: buildTheme(), home: const WelcomeScreen()),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Chính sách quyền riêng tư'));
    expect(opened, [Uri.parse('https://findme.test/privacy.html')]);
  });

  testWidgets('Cognito: no reset link and no Google button', (t) async {
    await t.pumpWidget(app(fakeAuth(token: null)));
    await t.pumpAndSettle();
    expect(find.text('Quên mật khẩu?'), findsNothing);
    expect(find.text('Tiếp tục với Google'), findsNothing);
  });

  testWidgets('forgot password: needs the email, then says a mail may come', (
    t,
  ) async {
    final auth = fakeAuth(token: null);
    when(() => auth.canReset).thenReturn(true);
    when(() => auth.resetPassword(any())).thenAnswer((_) async {});
    await t.pumpWidget(app(auth));
    await t.pumpAndSettle();
    await t.tap(find.text('Quên mật khẩu?'));
    await t.pumpAndSettle();
    expect(find.text('Email chưa đúng, xem lại nhé.'), findsOneWidget);
    verifyNever(() => auth.resetPassword(any()));
    await t.enterText(find.byKey(const Key('email')), 'me@x.vn');
    await t.tap(find.text('Quên mật khẩu?'));
    await t.pumpAndSettle();
    verify(() => auth.resetPassword('me@x.vn')).called(1);
    expect(find.textContaining('Nếu email này có tài khoản'), findsOneWidget);
  });

  testWidgets('Google: no account back is said; else the same one-phone check; '
      'signing out leaves Google too', (t) async {
    final auth = fakeAuth(token: null);
    when(() => auth.googleSignIn(any())).thenAnswer((_) async {});
    final google = FakeGoogle(null);
    final phone = FakePhone();
    await t.pumpWidget(app(auth, phone: phone, google: google));
    await t.pumpAndSettle();
    final c = ProviderScope.containerOf(t.element(find.byType(WelcomeScreen)));
    await t.tap(find.text('Tiếp tục với Google'));
    await t.pumpAndSettle();
    expect(c.read(authControllerProvider), AuthPhase.signedOut);
    expect(phone.calls, isEmpty);
    final unfinished = find.text(
      'Chưa đăng nhập xong với Google. Thử lại, hoặc dùng email nhé.',
    );
    expect(unfinished, findsOneWidget);
    // Closing the picker is no mistake: not in the error colour.
    expect(t.widget<Text>(unfinished).style!.color, Palette.muted);
    google.token = 'G';
    phone.other = 'b•••@x.vn';
    await t.tap(find.text('Tiếp tục với Google'));
    await t.pumpAndSettle();
    verify(() => auth.googleSignIn('G')).called(1);
    expect(phone.calls, ['claim']);
    expect(c.read(authControllerProvider), AuthPhase.otherPhone);
    expect(unfinished, findsNothing);
    await t.tap(find.text('Đăng xuất'));
    await t.pumpAndSettle();
    expect(google.outs, 1);
  });

  testWidgets('GitHub, new here: email, code, then the one-phone check; '
      'closing the page changes nothing', (t) async {
    registerFallbackValue(const SocialProof(ticket: '', verifier: ''));
    final auth = fakeAuth(token: null);
    final phone = FakePhone()..other = 'b•••@x.vn';
    Uri? back;
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(
            auth: auth,
            phone: phone,
            config: const AppConfig(
              apiUrl: 'https://api.test',
              authority: 'https://x',
              clientId: 'c',
              webOrigin: 'https://findme.test',
              socialLogins: ['github', 'discord'],
            ),
          ),
          socialPageProvider.overrideWithValue(
            SocialPage(testConfig, (_, _) async => back, dev: false),
          ),
        ],
        child: MaterialApp(theme: buildTheme(), home: const WelcomeScreen()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Tiếp tục với Discord'), findsOneWidget);
    expect(find.text('Tiếp tục với Facebook'), findsNothing);
    await t.tap(find.text('Tiếp tục với GitHub'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('prove-email')), findsNothing);

    back = Uri.parse('app.findme.mobile://auth?social=T');
    var answers = <SocialProof?>[
      const SocialProof(ticket: 'T', verifier: 'V', email: 'a@x.vn'),
      const SocialProof(ticket: 'T', verifier: 'V', sent: true),
      null,
    ];
    when(
      () => auth.socialSignIn(
        any(),
        email: any(named: 'email'),
        code: any(named: 'code'),
      ),
    ).thenAnswer((_) async {
      final a = answers.first;
      answers = answers.sublist(1);
      return a;
    });
    await t.tap(find.text('Tiếp tục với GitHub'));
    await t.pumpAndSettle();
    expect(find.text('a@x.vn'), findsOneWidget);
    expect(phone.calls, isEmpty);
    await t.tap(find.text('Gửi mã'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('prove-code')), '123456');
    await t.tap(find.text('Xác nhận'));
    await t.pumpAndSettle();
    verify(() => auth.socialSignIn(any(), email: 'a@x.vn')).called(1);
    verify(() => auth.socialSignIn(any(), code: '123456')).called(1);
    expect(phone.calls, ['claim']);
    final c = ProviderScope.containerOf(t.element(find.byType(WelcomeScreen)));
    expect(c.read(authControllerProvider), AuthPhase.otherPhone);
  });
}
