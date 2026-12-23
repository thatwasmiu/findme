import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/notes/data/reply_sender.dart';
import 'package:findme/features/push/domain/push_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum ReplyState { sending, sent, failed }

/// One line of a chat: theirs (a note) or yours (a reply, with how sending went).
@immutable
class ChatLine {
  const ChatLine({
    required this.id,
    required this.mine,
    required this.text,
    required this.at,
    this.state,
  });

  final int id;
  final bool mine;
  final String text;
  final DateTime at;
  final ReplyState? state;

  ChatLine withState(ReplyState s) =>
      ChatLine(id: id, mine: mine, text: text, at: at, state: s);
}

/// The notes from one viewer's page (one room), or from a page that can't take replies (no room: one per note).
@immutable
class LinkChat {
  const LinkChat({
    required this.key,
    required this.label,
    required this.lines,
    this.name,
    this.room,
    this.unread = 0,
  });

  final String key;
  final String label;
  final String? name;
  final String? room;
  final List<ChatLine> lines;
  final int unread;

  DateTime get lastAt => lines.last.at;

  LinkChat copyWith({List<ChatLine>? lines, String? name, int? unread}) =>
      LinkChat(
        key: key,
        label: label,
        name: name ?? this.name,
        room: room,
        lines: lines ?? this.lines,
        unread: unread ?? this.unread,
      );
}

/// Notes from share link viewers and your replies (travel-heatmap chapter 31), newest chat first. Only in this
/// app's memory: never written to the phone or the server, gone when the app closes or you sign out.
class NotesController extends Notifier<List<LinkChat>> {
  int _ids = 0;

  /// At most this many chats and lines per chat are kept in memory.
  static const maxChats = 30;
  static const maxLines = 100;

  @override
  List<LinkChat> build() {
    ref.watch(signedInProvider); // sign-out forgets them
    return const [];
  }

  DateTime _now() => DateTime.now();

  /// A note arrived (on screen, or tapped in the tray). Returns its chat's key.
  String received(LinkNote n) {
    final key = n.room ?? 'note-${_ids + 1}';
    final line = ChatLine(id: ++_ids, mine: false, text: n.text, at: _now());
    final old = state.where((c) => c.key == key).firstOrNull;
    final chat = old == null
        ? LinkChat(
            key: key,
            label: n.label,
            name: n.name,
            room: n.room,
            lines: [line],
            unread: 1,
          )
        : old.copyWith(
            lines: _trim([...old.lines, line]),
            name: n.name,
            unread: old.unread + 1,
          );
    state = [chat, ...state.where((c) => c.key != key)].take(maxChats).toList();
    return key;
  }

  /// The chat is on screen: nothing unread in it.
  void read(String key) {
    if (!state.any((c) => c.key == key && c.unread > 0)) return;
    state = [
      for (final c in state)
        if (c.key == key) c.copyWith(unread: 0) else c,
    ];
  }

  int get unread => state.fold(0, (n, c) => n + c.unread);

  /// Sends a reply to the chat's page; the line shows sending, then sent or failed (tap to try again: [retry]).
  Future<void> reply(String key, String text) async {
    final t = text.trim();
    final chat = state.where((c) => c.key == key).firstOrNull;
    if (chat?.room == null || t.isEmpty || replyLength(t) > maxReply) return;
    final line = ChatLine(
      id: ++_ids,
      mine: true,
      text: t,
      at: _now(),
      state: ReplyState.sending,
    );
    _put(key, (lines) => _trim([...lines, line]));
    await _deliver(key, chat!.room!, line);
  }

  Future<void> retry(String key, ChatLine line) async {
    final room = state.where((c) => c.key == key).firstOrNull?.room;
    if (room == null || !line.mine) return;
    _mark(key, line.id, ReplyState.sending);
    await _deliver(key, room, line);
  }

  Future<void> _deliver(String key, String room, ChatLine line) async {
    final sender = ref.read(replySenderProvider);
    final ok = sender != null && await sender.send(room, line.text);
    if (!ref.mounted) return;
    _mark(key, line.id, ok ? ReplyState.sent : ReplyState.failed);
  }

  void _mark(String key, int id, ReplyState s) => _put(
    key,
    (lines) => [
      for (final l in lines)
        if (l.id == id) l.withState(s) else l,
    ],
  );

  void _put(String key, List<ChatLine> Function(List<ChatLine>) f) {
    state = [
      for (final c in state)
        if (c.key == key) c.copyWith(lines: f(c.lines)) else c,
    ];
  }

  static List<ChatLine> _trim(List<ChatLine> l) =>
      l.length > maxLines ? l.sublist(l.length - maxLines) : l;
}

final notesControllerProvider =
    NotifierProvider<NotesController, List<LinkChat>>(NotesController.new);
