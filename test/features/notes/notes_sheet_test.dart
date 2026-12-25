import 'package:findme/core/theme/app_theme.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/notes/data/reply_sender.dart';
import 'package:findme/features/notes/presentation/notes_controller.dart';
import 'package:findme/features/notes/presentation/notes_sheet.dart';
import 'package:findme/features/push/domain/push_config.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockSender extends Mock implements ReplySender;

void main() {
  final room = 'r' * 22;
  late MockSender sender;
  late ProviderContainer c;

  setUp(() {
    sender = MockSender();
    when(() => sender.send(any(), any())).thenAnswer((_) async => true);
    c = ProviderContainer(
      overrides: [
        replySenderProvider.overrideWithValue(sender),
        signedInProvider.overrideWith((_) => true),
      ],
    );
    addTearDown(c.dispose);
  });

  Future<void> pump(WidgetTester t, {String? chat}) => t.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: buildTheme(),
        home: Scaffold(body: NotesSheet(chat: chat)),
      ),
    ),
  );

  testWidgets('no notes yet: says they live only while the app is open', (
    t,
  ) async {
    await pump(t);
    expect(find.textContaining('Chưa có lời nhắn nào'), findsOneWidget);
  });

  testWidgets('a chat: the note, a live reply, and the reply marked sent', (
    t,
  ) async {
    final key = c
        .read(notesControllerProvider.notifier)
        .received(
          LinkNote(text: 'Đến nơi chưa?', label: 'Mẹ', name: 'Lan', room: room),
        );
    await pump(t, chat: key);
    await t.pump();
    expect(find.text('Lan · “Mẹ”'), findsOneWidget);
    expect(find.text('Đến nơi chưa?'), findsOneWidget);
    expect(
      find.text('Câu trả lời chỉ tới được khi trang của họ còn mở.'),
      findsOneWidget,
    );
    expect(
      c.read(notesControllerProvider.notifier).unread,
      0,
    ); // read once shown
    await t.enterText(find.byType(TextField), 'Sắp tới rồi');
    await t.pump();
    await t.tap(find.text('Trả lời'));
    await t.pumpAndSettle();
    verify(() => sender.send(room, 'Sắp tới rồi')).called(1);
    expect(find.text('Sắp tới rồi'), findsOneWidget);
    expect(find.text('Đã gửi'), findsOneWidget);
  });

  testWidgets('a note from a page with no room: no reply box', (t) async {
    final key = c
        .read(notesControllerProvider.notifier)
        .received(const LinkNote(text: 'hi', label: 'Mẹ'));
    await pump(t, chat: key);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Lời nhắn này không trả lời được.'), findsOneWidget);
  });

  testWidgets('the list opens a chat', (t) async {
    c
        .read(notesControllerProvider.notifier)
        .received(LinkNote(text: 'Alo', label: 'Ba', room: room));
    await pump(t);
    expect(find.text('Người có link “Ba”'), findsOneWidget);
    await t.tap(find.text('Alo'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('a reply typed for one viewer waits in their chat, not in the '
      'next one', (t) async {
    c.read(notesControllerProvider.notifier)
      ..received(LinkNote(text: 'A asks', label: 'A', room: 'a' * 22))
      ..received(LinkNote(text: 'B asks', label: 'B', room: 'b' * 22));
    await pump(t);
    Future<void> tap(String text) async {
      await t.tap(find.text(text));
      await t.pumpAndSettle();
    }

    await tap('A asks');
    await t.enterText(find.byType(TextField), 'only for A');
    await tap('✕');
    await tap('B asks');
    expect(find.text('only for A'), findsNothing);
    await tap('✕');
    await tap('A asks');
    await tap('Trả lời');
    verify(() => sender.send('a' * 22, 'only for A')).called(1);
  });

  testWidgets(
    'a note with a spot: Xem trên bản đồ pins it and flies the map there',
    (t) async {
      final key = c
          .read(notesControllerProvider.notifier)
          .received(
            LinkNote(
              text: 'Mình ở cổng',
              label: 'Mẹ',
              name: 'Lan',
              room: room,
              lat: 10.7,
              lon: 106.7,
            ),
          );
      await pump(t, chat: key);
      await t.tap(find.text('Xem trên bản đồ'));
      await t.pumpAndSettle();
      expect(c.read(noteSpotProvider)!.at, (lat: 10.7, lon: 106.7));
      expect(c.read(noteSpotProvider)!.who, 'Lan');
      expect(c.read(flyToProvider), (106.7, 10.7));
    },
  );

  testWidgets('a note without a spot has no map button', (t) async {
    final key = c
        .read(notesControllerProvider.notifier)
        .received(LinkNote(text: 'hi', label: 'Mẹ', room: room));
    await pump(t, chat: key);
    expect(find.text('Xem trên bản đồ'), findsNothing);
  });
}
