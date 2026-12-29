import 'dart:async';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/core/widgets/menu_row.dart';
import 'package:findme/features/auth/presentation/account_sheet.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/checkin/data/checkin_repository.dart';
import 'package:findme/features/checkin/domain/streak.dart';
import 'package:findme/features/checkin/presentation/checkin_controller.dart';
import 'package:findme/features/friends/domain/friend_models.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/data/offline_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/tracker_fakes.dart';

class _MockCheckin extends Mock implements CheckinRepository;

/// How a row of the page is set, shown or only said.
String _value(WidgetTester t, String title) =>
    t.widget<MenuRow>(find.widgetWithText(MenuRow, title)).value;

Future<void> _open(WidgetTester t, String title) async {
  await t.tap(find.widgetWithText(MenuRow, title));
  await t.pumpAndSettle();
}

Future<void> _close(WidgetTester t) async {
  await t.tap(find.bySemanticsLabel('Đóng').last);
  await t.pumpAndSettle();
}

void main() {
  late MockFriends repo;
  late FakeTracker tracker;

  Future<ProviderContainer> pump(
    WidgetTester t, {
    bool owner = false,
    AppConfig config = testConfig,
    CheckinRepository? checkin,
  }) async {
    tracker = FakeTracker();
    tallView(t);
    repo = MockFriends();
    when(repo.me).thenAnswer(
      (_) async => Me(name: 'Đạt', friendCode: 'K7QM-3XPA', owner: owner),
    );
    when(repo.relations).thenAnswer((_) async => Relations.empty);
    when(repo.deleteMe).thenAnswer((_) async {});
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(
            auth: fakeAuth(),
            friends: repo,
            fakeTracker: false,
            config: config,
          ),
          offlineMapProvider.overrideWith(_FakeOfflineMap.new),
          savedStylesProvider.overrideWith((_) async => const []),
          checkinControllerProvider.overrideWith(_FakeCheckin.new),
          if (checkin != null)
            checkinRepositoryProvider.overrideWithValue(checkin),
          trackerControllerProvider.overrideWith(() => tracker),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: AccountSheet()),
        ),
      ),
    );
    final c = ProviderScope.containerOf(t.element(find.byType(AccountSheet)))
      ..read(authControllerProvider);
    await t.pump();
    await t.pump();
    await t.pump();
    return c;
  }

  Future<void> confirmWith(WidgetTester t, String name) async {
    await t.tap(find.text('Xoá tài khoản'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('confirmName')), name);
    await t.tap(find.text('Xoá'));
    await t.pump();
    await t.pump();
  }

  testWidgets('no "Luôn bật / Chỉ khi đi" switch any more (trips replace it)', (
    t,
  ) async {
    await pump(t);
    expect(find.text('Luôn bật'), findsNothing);
    expect(find.text('Chỉ khi đi'), findsNothing);
  });

  testWidgets('bag, sign out and delete in one place', (t) async {
    await pump(t);
    expect(find.text('Đạt'), findsOneWidget);
    expect(find.text('Túi của tôi & ảnh đại diện'), findsOneWidget);
    expect(find.text('Đăng xuất'), findsOneWidget);
    expect(find.text('Xoá tài khoản'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the owner account has no delete button', (t) async {
    await pump(t, owner: true);
    expect(find.text('Xoá tài khoản'), findsNothing);
    expect(find.text('Tài khoản chủ không xoá được.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a name that does not match deletes nothing', (t) async {
    await pump(t);
    await confirmWith(t, 'Ai đó');
    expect(
      find.text('Tên chưa khớp, tài khoản vẫn còn nguyên.'),
      findsOneWidget,
    );
    verifyNever(repo.deleteMe);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the right name deletes the account, then signs out', (t) async {
    final c = await pump(t);
    await confirmWith(t, ' Đạt ');
    verify(repo.deleteMe).called(1);
    expect(c.read(authControllerProvider), AuthPhase.signedOut);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the page closed while deleting: the account goes all the same', (
    t,
  ) async {
    final checkin = _MockCheckin();
    final forgotten = Completer<void>();
    when(checkin.forget).thenAnswer((_) => forgotten.future);
    final c = await pump(t, checkin: checkin);
    await confirmWith(t, 'Đạt');
    await closeSheet<AccountSheet>(t);
    forgotten.complete();
    await t.pumpAndSettle();
    verify(repo.deleteMe).called(1);
    expect(c.read(authControllerProvider), AuthPhase.signedOut);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a delete that fails says to try again; still signed in', (
    t,
  ) async {
    final c = await pump(t);
    when(repo.deleteMe).thenThrow(const HttpError(504));
    await confirmWith(t, 'Đạt');
    expect(
      find.text('Chưa xoá xong (nhiều dữ liệu quá), bấm xoá lại lần nữa nhé.'),
      findsOneWidget,
    );
    expect(c.read(authControllerProvider), isNot(AuthPhase.signedOut));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a small phone with large text: the page scrolls to delete', (
    t,
  ) async {
    await pump(t, config: _everything);
    t.view.physicalSize = const Size(320, 640);
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pump();
    expect(t.takeException(), isNull);
    await t.scrollUntilVisible(
      find.text('Xoá tài khoản'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await t.ensureVisible(find.text('Xoá tài khoản'));
    await t.pump();
    expect(t.takeException(), isNull);
    expect(find.text('Xoá tài khoản').hitTestable(), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('settings say how they are set and open in their own sheet', (
    t,
  ) async {
    await pump(t, config: _everything);
    expect(find.text('Chưa tải'), findsOneWidget);
    expect(find.text('20:00'), findsOneWidget);
    expect(find.text('English'), findsNothing);
    await _open(t, 'Ngôn ngữ');
    expect(find.text('English'), findsOneWidget);
    await _close(t);
    expect(find.text('English'), findsNothing);
    await _open(t, 'Nhắc check-in');
    expect(find.text('21:00'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets("Furr's outfit and the trail style say what is picked", (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pump(t);
    expect(_value(t, 'Kiểu đường đi'), 'Chân mèo');
    await _open(t, 'Kiểu đường đi');
    await t.tap(find.text('Ngôi sao'));
    await _close(t);
    expect(_value(t, 'Kiểu đường đi'), 'Ngôi sao');
    await _open(t, 'Trang phục của Furr');
    await t.tap(find.text('Nón lá'));
    await _close(t);
    expect(_value(t, 'Trang phục của Furr'), 'Nón lá');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the map pictures say what is picked, only with our own map', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await pump(t);
    expect(find.text('Hình trên bản đồ'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await pump(t, config: _everything);
    await _open(t, 'Hình trên bản đồ');
    await t.tap(find.text('Phố cổ'));
    await _close(t);
    expect(_value(t, 'Hình trên bản đồ'), 'Phố cổ');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Get styles is there only with a templates address', (t) async {
    await pump(t);
    expect(find.text('Kho kiểu'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await pump(t, config: _everything);
    expect(find.text('Kho kiểu'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}

/// Every optional setting on: the longest account page.
const _everything = AppConfig(
  apiUrl: 'https://api.test',
  authority: 'https://cognito-idp.x.amazonaws.com/p',
  clientId: 'c',
  webOrigin: 'https://findme.test',
  mapUrl: 'https://maps.test',
  stylesUrl: 'https://styles.test',
  checkinUrl: 'https://checkin.test',
);

class _FakeOfflineMap extends OfflineMapController {
  @override
  Future<OfflineMapState> build() async => const OfflineMapState(
    latest: (file: 'vietnam-20261221.pmtiles', bytes: 285578526),
  );
}

class _FakeCheckin extends CheckinController {
  @override
  CheckinState build() => const CheckinState(streak: Streak(streak: 4));
}
