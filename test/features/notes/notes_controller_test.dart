import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/notes/data/reply_sender.dart';
import 'package:findme/features/notes/presentation/notes_controller.dart';
import 'package:findme/features/push/domain/push_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockSender extends Mock implements ReplySender;

void main() {
  final room = 'r' * 22;
  late MockSender sender;
  late ProviderContainer c;
  late bool signedIn;

  NotesController notes() => c.read(notesControllerProvider.notifier);
  List<LinkChat> chats() => c.read(notesControllerProvider);
  LinkNote note(String text, {String? r, String? name = 'Lan'}) =>
      LinkNote(text: text, label: 'Mẹ', name: name, room: r);

  setUp(() {
    sender = MockSender();
    when(() => sender.send(any(), any())).thenAnswer((_) async => true);
    signedIn = true;
    c = ProviderContainer(
      overrides: [
        replySenderProvider.overrideWithValue(sender),
        signedInProvider.overrideWith((_) => signedIn),
      ],
    );
    addTearDown(c.dispose);
  });

  test(
    'notes from one page join one chat, newest chat first, with unread counts',
    () {
      final k = notes().received(note('Đến nơi chưa?', r: room));
      notes().received(note('Mình ở cổng', r: 'q' * 22, name: null));
      expect(notes().received(note('Alo?', r: room)), k);
      expect(chats().map((x) => x.key), [room, 'q' * 22]);
      expect(chats().first.lines.map((l) => l.text), ['Đến nơi chưa?', 'Alo?']);
      expect(notes().unread, 3);
      notes().read(k);
      expect(notes().unread, 1);
    },
  );

  test(
    'a note without a room is its own chat and cannot be answered',
    () async {
      final a = notes().received(note('one'));
      final b = notes().received(note('two'));
      expect(a, isNot(b));
      await notes().reply(a, 'hi');
      verifyNever(() => sender.send(any(), any()));
      expect(chats().firstWhere((x) => x.key == a).lines, hasLength(1));
    },
  );

  test('a reply shows sending, then sent; a failed one is retried', () async {
    final k = notes().received(note('Đến nơi chưa?', r: room));
    final f = notes().reply(k, '  Sắp tới  ');
    expect(chats().first.lines.last.state, ReplyState.sending);
    await f;
    expect(chats().first.lines.last.state, ReplyState.sent);
    verify(() => sender.send(room, 'Sắp tới')).called(1);
    when(() => sender.send(any(), any())).thenAnswer((_) async => false);
    await notes().reply(k, 'again');
    final failed = chats().first.lines.last;
    expect([failed.mine, failed.state], [true, ReplyState.failed]);
    when(() => sender.send(any(), any())).thenAnswer((_) async => true);
    await notes().retry(k, failed);
    expect(chats().first.lines.last.state, ReplyState.sent);
  });

  test('empty or too long replies never go out', () async {
    final k = notes().received(note('x', r: room));
    await notes().reply(k, '   ');
    await notes().reply(k, 'x' * 301);
    verifyNever(() => sender.send(any(), any()));
  });

  test('no broker configured: the reply fails, nothing throws', () async {
    final c2 = ProviderContainer(
      overrides: [
        replySenderProvider.overrideWithValue(null),
        signedInProvider.overrideWith((_) => true),
      ],
    );
    addTearDown(c2.dispose);
    final n = c2.read(notesControllerProvider.notifier);
    final k = n.received(note('x', r: room));
    await n.reply(k, 'hi');
    expect(
      c2.read(notesControllerProvider).first.lines.last.state,
      ReplyState.failed,
    );
  });

  test('memory only, and bounded: 30 chats, 100 lines', () {
    for (var i = 0; i < 35; i++) {
      notes().received(note('n$i', r: i.toString().padLeft(22, 'a')));
    }
    expect(chats(), hasLength(NotesController.maxChats));
    for (var i = 0; i < 120; i++) {
      notes().received(note('m$i', r: room));
    }
    expect(chats().first.lines, hasLength(NotesController.maxLines));
    expect(chats().first.lines.last.text, 'm119');
  });

  test("a note's spot stays on its line, in memory; the map pin clears on tap or sign-out", () {
    notes().received(
      LinkNote(text: 'Ở đây', label: 'Mẹ', room: room, lat: 10.7, lon: 106.7),
    );
    notes().received(note('no spot', r: room));
    final lines = chats().first.lines;
    expect(lines.first.spot, (lat: 10.7, lon: 106.7));
    expect(lines.last.spot, isNull);
    final spot = c.read(noteSpotProvider.notifier)
      ..show(lines.first.spot!, 'Lan');
    expect(c.read(noteSpotProvider)!.who, 'Lan');
    spot.clear();
    expect(c.read(noteSpotProvider), isNull);
  });
}
