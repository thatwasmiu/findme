import 'dart:async';

import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/shares/domain/share.dart';
import 'package:findme/features/shares/presentation/shares_sheet.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trips/domain/trip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/tracker_fakes.dart';

final now = DateTime(2026, 10, 28, 15);
final live = Share(
  id: 'a' * 22,
  label: 'Mẹ',
  createdAt: isoMs(now.subtract(const Duration(hours: 1))),
  expiresAt: isoMs(now.add(const Duration(minutes: 25))),
  pin: '042917',
);
final dalat = TripView(
  id: 't1',
  name: 'Đà Lạt',
  from: DateTime.utc(2026, 10, 2),
  until: DateTime.utc(2026, 10, 4),
  running: false,
);
final hoian = TripView(
  id: 't2',
  name: 'Hội An',
  from: DateTime.utc(2026, 10, 20),
  until: null,
  running: true,
);
final old = Share(
  id: 'b' * 22,
  label: 'Ba',
  createdAt: isoMs(now.subtract(const Duration(days: 3))),
  expiresAt: isoMs(now.subtract(const Duration(days: 1))),
);

void main() {
  late MockShares repo;
  late MemoryTrackerStore store;
  late List<(String, String)> shared;
  String? clipboard;

  setUp(() {
    repo = MockShares();
    store = MemoryTrackerStore();
    shared = [];
    clipboard = null;
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard = (call.arguments as Map)['text'] as String;
          }
          return null;
        });
  });

  Future<void> pump(
    WidgetTester t,
    List<Share> list, {
    List<TripView> trips = const [],
  }) async {
    tallView(t); // the sheet's panels run taller than the default test view
    when(repo.list).thenAnswer((_) async => list);
    final tripsRepo = MockTrips();
    when(tripsRepo.list).thenAnswer((_) async => trips);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(
            auth: fakeAuth(),
            shares: repo,
            trips: tripsRepo,
            trackerStore: store,
          ),
          nowProvider.overrideWithValue(() => now),
          shareLauncherProvider.overrideWithValue(
            (text, url) async => shared.add((text, url)),
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: SharesSheet()),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('empty list', (t) async {
    await pump(t, []);
    expect(find.text('Chưa có link nào.'), findsOneWidget);
  });

  testWidgets('create: preset expiry, no trips by default, note', (t) async {
    await pump(t, []);
    when(
      () => repo.create(
        label: any(named: 'label'),
        expiresAt: any(named: 'expiresAt'),
        notes: any(named: 'notes'),
        trips: any(named: 'trips'),
      ),
    ).thenAnswer((_) async => live);
    await t.enterText(find.byKey(const Key('label')), ' Mẹ ');
    await t.tap(find.text('1 giờ'));
    await t.tap(find.text('Tạo link'));
    await t.pumpAndSettle();
    verify(
      () => repo.create(
        label: 'Mẹ',
        expiresAt: isoMs(now.add(const Duration(hours: 1))),
        notes: any(named: 'notes'),
      ),
    ).called(1);
    expect(find.text('Đã tạo link. Bấm Sao chép để gửi.'), findsOneWidget);
    expect(find.text('Mẹ'), findsOneWidget);
  });

  testWidgets(
    '"Nhận lời nhắn": on for a new link; unticked, the link takes none',
    (t) async {
      await pump(t, []);
      when(
        () => repo.create(
          label: any(named: 'label'),
          expiresAt: any(named: 'expiresAt'),
          notes: any(named: 'notes'),
        ),
      ).thenAnswer((_) async => live.copyWith(notes: true));
      await t.enterText(find.byKey(const Key('label')), 'Mẹ');
      await t.tap(find.text('Tạo link'));
      await t.pumpAndSettle();
      verify(
        () => repo.create(
          label: 'Mẹ',
          expiresAt: any(named: 'expiresAt'),
          notes: true,
        ),
      ).called(1);
      expect(
        find.byIcon(Icons.chat_bubble_rounded),
        findsNWidgets(2),
      ); // the box, and the new link's icon
      await t.enterText(find.byKey(const Key('label')), 'Ba');
      await t.tap(find.text('Nhận lời nhắn').first);
      await t.tap(find.text('Tạo link'));
      await t.pumpAndSettle();
      verify(
        () => repo.create(
          label: 'Ba',
          expiresAt: any(named: 'expiresAt'),
        ),
      ).called(1);
    },
  );

  testWidgets('trip button: gallery pick goes on the new link', (t) async {
    await pump(t, [], trips: [dalat, hoian]);
    expect(
      find.byType(CheckboxListTile),
      findsNWidgets(4),
    ); // new trips, bag, photos, notes
    await t.tap(find.text('Chọn chuyến đi'));
    await t.pumpAndSettle();
    await t.tap(find.text('Đà Lạt'));
    await t.pump();
    await t.tap(find.text('Xong · 1'));
    await t.pumpAndSettle();
    expect(find.text('Đã chọn 1 chuyến'), findsOneWidget);
    expect(find.text('Đà Lạt'), findsOneWidget); // under the trip button
    when(
      () => repo.create(
        label: any(named: 'label'),
        expiresAt: any(named: 'expiresAt'),
        notes: any(named: 'notes'),
        trips: any(named: 'trips'),
        bag: any(named: 'bag'),
        pins: any(named: 'pins'),
      ),
    ).thenAnswer((_) async => live.copyWith(trips: ['t1']));
    await t.enterText(find.byKey(const Key('label')), 'Mẹ');
    await t.tap(find.text('Tạo link'));
    await t.pumpAndSettle();
    verify(
      () => repo.create(
        label: 'Mẹ',
        expiresAt: any(named: 'expiresAt'),
        notes: any(named: 'notes'),
        trips: ['t1'],
        bag: any(named: 'bag'),
        pins: any(named: 'pins'),
      ),
    ).called(1);
  });

  testWidgets('"Cả chuyến đi mới" on a new link: off by default, kept when '
      'ticked', (t) async {
    await pump(t, []);
    when(
      () => repo.create(
        label: any(named: 'label'),
        expiresAt: any(named: 'expiresAt'),
        notes: any(named: 'notes'),
        trips: any(named: 'trips'),
      ),
    ).thenAnswer((_) async => live);
    Future<void> make() async {
      await t.enterText(find.byKey(const Key('label')), 'Mẹ');
      await t.tap(find.text('Tạo link'));
      await t.pumpAndSettle();
    }

    await make();
    expect(store.links, isEmpty);
    await t.tap(find.text('Cả chuyến đi mới').first);
    await t.pumpAndSettle();
    await make();
    expect(store.links, [live.id]);
  });

  testWidgets('"Cả chuyến đi mới" under Sửa: shows what was ticked before; '
      'an expired link is dropped', (t) async {
    store.links = [live.id, old.id];
    await pump(t, [live, old]);
    expect(store.links, [live.id]);
    await t.tap(find.text('Sửa'));
    await t.pumpAndSettle();
    final box = find.widgetWithText(CheckboxListTile, 'Cả chuyến đi mới').last;
    expect(t.widget<CheckboxListTile>(box).value, isTrue);
    await t.tap(box);
    await t.pumpAndSettle();
    expect(store.links, isEmpty);
    await t.tap(box);
    await t.pumpAndSettle();
    expect(store.links, [live.id]);
  });

  testWidgets('trips under Sửa: a pick saves, closing does not', (t) async {
    final mine = live.copyWith(trips: ['t1']);
    await pump(t, [mine], trips: [dalat, hoian]);
    when(() => repo.edit(live.id, trips: ['t2', 't1']))
        .thenAnswer((_) async => mine.copyWith(trips: ['t2', 't1']));
    await t.tap(find.text('Sửa'));
    await t.pumpAndSettle();
    await t.tap(find.text('Đã chọn 1 chuyến'));
    await t.pumpAndSettle();
    await t.tap(find.text('✕').last);
    await t.pumpAndSettle();
    verifyNever(() => repo.edit(any(), trips: any(named: 'trips')));
    await t.tap(find.text('Đã chọn 1 chuyến'));
    await t.pumpAndSettle();
    await t.tap(find.text('Hội An'));
    await t.pump();
    await t.tap(find.text('Xong · 2'));
    await t.pumpAndSettle();
    verify(() => repo.edit(live.id, trips: ['t2', 't1'])).called(1);
    expect(find.text('Đã đổi chuyến đi của "Mẹ".'), findsOneWidget);
  });

  testWidgets('"Ảnh" on a new link asks first; cancel keeps it off', (t) async {
    tallView(t);
    await pump(t, []);
    await t.tap(find.text('Ảnh chia sẻ'));
    await t.pumpAndSettle();
    expect(
      find.text('Ai có link này đều thấy mọi ảnh bạn đã bật Chia sẻ. Bật nhé?'),
      findsOneWidget,
    );
    await t.tap(find.text('Thôi'));
    await t.pumpAndSettle();
    bool picsBox() => t
        .widget<CheckboxListTile>(
          find.widgetWithText(CheckboxListTile, 'Ảnh chia sẻ'),
        )
        .value!;
    expect(picsBox(), isFalse);
    await t.tap(find.text('Ảnh chia sẻ'));
    await t.pumpAndSettle();
    await t.tap(find.text('Bật'));
    await t.pumpAndSettle();
    expect(picsBox(), isTrue);
    when(
      () => repo.create(
        label: any(named: 'label'),
        expiresAt: any(named: 'expiresAt'),
        notes: any(named: 'notes'),
        trips: any(named: 'trips'),
        bag: any(named: 'bag'),
        pins: any(named: 'pins'),
      ),
    ).thenAnswer((_) async => live.copyWith(pins: true));
    await t.enterText(find.byKey(const Key('label')), 'Mẹ');
    await t.tap(find.text('Tạo link'));
    await t.pumpAndSettle();
    verify(
      () => repo.create(
        label: 'Mẹ',
        expiresAt: any(named: 'expiresAt'),
        notes: any(named: 'notes'),
        trips: any(named: 'trips'),
        bag: any(named: 'bag'),
        pins: true,
      ),
    ).called(1);
    expect(find.text('Mẹ'), findsOneWidget);
    // The photos icon: once on the form's box, once after the link's name.
    expect(find.byIcon(Icons.photo_library_rounded), findsNWidgets(2));
  });

  testWidgets('🖼️ under Sửa: on asks first, off does not', (t) async {
    tallView(t);
    await pump(t, [live]);
    when(() => repo.edit(live.id, pins: true))
        .thenAnswer((_) async => live.copyWith(pins: true));
    when(() => repo.edit(live.id, pins: false)).thenAnswer((_) async => live);
    // Not on the link's row any more: only under Sửa.
    expect(find.text('Ảnh chia sẻ'), findsOneWidget); // the new-link box only
    await t.tap(find.text('Sửa'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ảnh chia sẻ').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Bật'));
    await t.pumpAndSettle();
    verify(() => repo.edit(live.id, pins: true)).called(1);
    expect(find.text('"Mẹ" xem được ảnh đã chia sẻ.'), findsOneWidget);
    await t.tap(find.text('Ảnh chia sẻ').last);
    await t.pumpAndSettle();
    verify(() => repo.edit(live.id, pins: false)).called(1);
    expect(find.text('Đã tắt ảnh với "Mẹ".'), findsOneWidget);
  });

  testWidgets('the link limit shows the web wording', (t) async {
    await pump(t, []);
    when(
      () => repo.create(
        label: any(named: 'label'),
        expiresAt: any(named: 'expiresAt'),
        notes: any(named: 'notes'),
        trips: any(named: 'trips'),
      ),
    ).thenThrow(const ShareInvalid('limit'));
    await t.enterText(find.byKey(const Key('label')), 'x');
    await t.tap(find.text('Tạo link'));
    await t.pumpAndSettle();
    expect(
      find.text(
        'Bạn đã có đủ số link tối đa. Thu hồi một link cũ để tạo link mới.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('expiry choices stop at one day', (t) async {
    await pump(t, []);
    expect(find.text('1 giờ'), findsWidgets);
    expect(find.text('1 ngày'), findsWidgets);
    expect(find.text('7 ngày'), findsNothing);
  });

  testWidgets('a refused label shows the web wording', (t) async {
    await pump(t, []);
    when(
      () => repo.create(
        label: any(named: 'label'),
        expiresAt: any(named: 'expiresAt'),
        notes: any(named: 'notes'),
        trips: any(named: 'trips'),
      ),
    ).thenThrow(const ShareInvalid('label'));
    await t.enterText(find.byKey(const Key('label')), 'x');
    await t.tap(find.text('Tạo link'));
    await t.pumpAndSettle();
    expect(find.text('Tên cần từ 1 đến 40 ký tự nhé.'), findsOneWidget);
  });

  testWidgets('copy and send use the web link', (t) async {
    await pump(t, [live]);
    expect(find.text('còn 25 phút · tạo 28/10 14:00'), findsOneWidget);
    await t.tap(find.text('Sao chép'));
    await t.pumpAndSettle();
    expect(find.text('Mã PIN: 042917'), findsOneWidget); // on the card
    expect(clipboard, 'https://findme.test/s/${'a' * 22}\nMã PIN: 042917');
    expect(find.text('Đã sao chép link và mã PIN cho "Mẹ".'), findsOneWidget);
    await t.tap(find.text('Gửi'));
    expect(shared.single, (
      'Vị trí của mình (Mẹ)',
      'https://findme.test/s/${'a' * 22}\nMã PIN: 042917',
    ));
  });

  testWidgets('revoke asks first', (t) async {
    await pump(t, [live]);
    when(() => repo.revoke(any())).thenAnswer((_) async {});
    await t.tap(find.text('Thu hồi').last);
    await t.pumpAndSettle();
    expect(
      find.text('Thu hồi link của "Mẹ"? Người đó sẽ không xem được nữa.'),
      findsOneWidget,
    );
    await t.tap(find.widgetWithText(TextButton, 'Thu hồi'));
    await t.pumpAndSettle();
    verify(() => repo.revoke(live.id)).called(1);
    expect(find.text('Chưa có link nào.'), findsOneWidget);
  });

  testWidgets(
    'expired share: no copy/send, no renewal, only Xoá; a live one renews for 1 day',
    (t) async {
      await pump(t, [old]);
      expect(find.textContaining('đã hết hạn'), findsOneWidget);
      expect(find.text('Sao chép'), findsNothing);
      expect(find.text('Gửi'), findsNothing);
      expect(find.text('Gia hạn'), findsNothing);
      expect(find.text('Xoá'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await pump(t, [live]);
      when(
        () => repo.edit(
          any(),
          expiresAt: any(named: 'expiresAt'),
          trips: any(named: 'trips'),
        ),
      ).thenAnswer(
        (_) async =>
            live.copyWith(expiresAt: isoMs(now.add(const Duration(hours: 23)))),
      );
      await t.tap(find.text('Sửa'));
      await t.pumpAndSettle();
      await t.tap(find.text('1 ngày').last);
      await t.pumpAndSettle();
      verify(
        () => repo.edit(
          live.id,
          // made an hour ago: 24 h after it was made, not now + 24 h
          expiresAt: isoMs(now.add(const Duration(hours: 23))),
        ),
      ).called(1);
      expect(find.text('Đã gia hạn "Mẹ" thêm 1 ngày.'), findsOneWidget);
    },
  );

  testWidgets(
    'a link at its full 24 hours offers no renewal; a locked one only Thu hồi',
    (t) async {
      final full = live.copyWith(
        expiresAt: isoMs(now.add(const Duration(hours: 23))),
      );
      await pump(t, [full]);
      await t.tap(find.text('Sửa'));
      await t.pumpAndSettle();
      expect(
        find.text('Link này đã dùng hết 24 giờ, không gia hạn thêm được.'),
        findsOneWidget,
      );
      expect(find.text('1 ngày'), findsOneWidget); // only the new-link choice
      await t.pumpWidget(const SizedBox());
      await pump(t, [live.copyWith(locked: true)]);
      expect(
        find.textContaining('nhập sai mã PIN quá nhiều lần'),
        findsOneWidget,
      );
      expect(find.text('Mã PIN: 042917'), findsNothing);
      expect(find.text('Sao chép'), findsNothing);
      expect(find.text('Gửi'), findsNothing);
      expect(find.text('Sửa'), findsNothing);
    },
  );

  test('a link without a PIN is copied and sent alone', () {
    expect(
      linkWithPin(testConfig, live.copyWith(pin: '')),
      'https://findme.test/s/${'a' * 22}',
    );
  });

  test('shareLink drops a trailing slash', () {
    expect(shareLink(testConfig, 'x'), 'https://findme.test/s/x');
  });

  testWidgets('closing the sheet while a call is running does not crash', (
    t,
  ) async {
    final gate = Completer<List<Share>>();
    when(repo.list).thenAnswer((_) => gate.future);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(auth: fakeAuth(), shares: repo),
          nowProvider.overrideWithValue(() => now),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: SharesSheet()),
        ),
      ),
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...baseOverrides(auth: fakeAuth(), shares: repo),
          nowProvider.overrideWithValue(() => now),
        ],
        child: const MaterialApp(home: SizedBox()),
      ),
    );
    gate.completeError(const AuthExpired());
    await t.pump();
  });
}
