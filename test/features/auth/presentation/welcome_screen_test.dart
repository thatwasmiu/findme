import 'dart:async';

import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/auth/presentation/welcome_screen.dart';
import 'package:findme/features/bag/presentation/bag_sheet.dart'
    show linkOpenerProvider;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';

Widget app(MockAuth auth) => ProviderScope(
  overrides: baseOverrides(auth: auth),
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
    expect(find.text('Đăng nhập 💖'), findsOneWidget);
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
      await t.tap(find.text('Đăng nhập 💖'));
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

  testWidgets('sign-up: register, then the emailed code, then signed in', (
    t,
  ) async {
    final auth = fakeAuth(token: null);
    when(() => auth.signUp(any(), any())).thenAnswer((_) async {});
    when(
      () => auth.confirmSignUp(any(), any(), any()),
    ).thenAnswer((_) async {});
    when(() => auth.login(any(), any())).thenAnswer((_) async {});
    await t.pumpWidget(app(auth));
    await t.pumpAndSettle();
    await t.tap(find.text('Chưa có tài khoản? Đăng ký'));
    await t.pumpAndSettle();
    expect(find.text('Mã mời'), findsNothing); // no invite code any more
    await t.enterText(find.byKey(const Key('name')), 'Bơ');
    await t.enterText(find.byKey(const Key('email')), 'me@x.vn');
    await t.enterText(find.byKey(const Key('password')), 'pw');
    await t.tap(find.text('Tạo tài khoản ✨'));
    await t.pumpAndSettle();
    verify(() => auth.signUp('me@x.vn', 'Bơ')).called(1);
    expect(find.text('Đã gửi mã 6 số tới email của bạn 💌'), findsOneWidget);
    // The password stays on the form: it goes with the code.
    expect(find.byKey(const Key('password')), findsOneWidget);

    await t.tap(find.text('Gửi lại mã'));
    await t.pumpAndSettle();
    verify(() => auth.signUp('me@x.vn', 'Bơ')).called(1); // a new code
    expect(find.text('Đã gửi lại mã 💌'), findsOneWidget);

    await t.enterText(find.byKey(const Key('code')), '123456');
    await t.tap(find.text('Xác nhận 💌'));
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
      when(
        () => auth.confirmSignUp('me@x.vn', '123456', 'weak'),
      ).thenThrow(const AuthError('InvalidPasswordException'));
      when(
        () => auth.confirmSignUp('me@x.vn', '123456', 'Str0ng!pw'),
      ).thenAnswer((_) async {});
      when(() => auth.login(any(), any())).thenAnswer((_) async {});
      await t.pumpWidget(app(auth));
      await t.pumpAndSettle();
      await t.tap(find.text('Chưa có tài khoản? Đăng ký'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('name')), 'Bơ');
      await t.enterText(find.byKey(const Key('email')), 'me@x.vn');
      await t.enterText(find.byKey(const Key('password')), 'weak');
      await t.tap(find.text('Tạo tài khoản ✨'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('code')), '123456');
      await t.tap(find.text('Xác nhận 💌'));
      await t.pumpAndSettle();
      expect(
        find.text(
          'Mật khẩu cần ít nhất 8 ký tự, có chữ hoa, chữ thường, số và ký tự đặc biệt.',
        ),
        findsOneWidget,
      );
      await t.enterText(find.byKey(const Key('password')), 'Str0ng!pw');
      await t.tap(find.text('Xác nhận 💌'));
      await t.pumpAndSettle();
      verify(() => auth.login('me@x.vn', 'Str0ng!pw')).called(1);
    },
  );

  testWidgets(
    'sign-up: an email that has an account stays on the form with the web message',
    (t) async {
      final auth = fakeAuth(token: null);
      when(
        () => auth.signUp(any(), any()),
      ).thenThrow(const AuthError('email'));
      await t.pumpWidget(app(auth));
      await t.pumpAndSettle();
      await t.tap(find.text('Chưa có tài khoản? Đăng ký'));
      await t.pumpAndSettle();
      for (final k in ['name', 'email', 'password']) {
        await t.enterText(find.byKey(Key(k)), 'x');
      }
      await t.tap(find.text('Tạo tài khoản ✨'));
      await t.pumpAndSettle();
      expect(find.text('Email này đã có tài khoản.'), findsOneWidget);
      expect(find.text('Tạo tài khoản ✨'), findsOneWidget);
      await t.tap(find.text('Quay lại đăng nhập'));
      await t.pumpAndSettle();
      expect(find.text('Đăng nhập 💖'), findsOneWidget);
    },
  );

  testWidgets(
    'sign-in with an email the old sign-up left unconfirmed goes to sign-up',
    (t) async {
      final auth = fakeAuth(token: null);
      when(
        () => auth.login(any(), any()),
      ).thenThrow(const AuthError('UserNotConfirmedException'));
      await t.pumpWidget(app(auth));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('email')), 'me@x.vn');
      await t.enterText(find.byKey(const Key('password')), 'pw');
      await t.tap(find.text('Đăng nhập 💖'));
      await t.pumpAndSettle();
      expect(
        find.text('Email này chưa xác nhận: đăng ký lại để nhận mã mới nhé.'),
        findsOneWidget,
      );
      expect(find.text('Tạo tài khoản ✨'), findsOneWidget);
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
}
