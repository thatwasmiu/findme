import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/core/widgets/sheet_header.dart';
import 'package:findme/features/notes/data/reply_sender.dart';
import 'package:findme/features/notes/presentation/notes_controller.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lời nhắn (travel-heatmap chapter 31): the notes share link viewers sent while the app was running, one chat per
/// viewer page, and your live replies. Opens on one chat ([chat]) or the list of them.
class NotesSheet extends ConsumerStatefulWidget {
  const NotesSheet({super.key, this.chat});

  final String? chat;

  static Future<void> open(BuildContext context, {String? chat}) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        routeSettings: Screen.notes.route,
        useSafeArea: true,
        builder: (_) => FractionallySizedBox(
          heightFactor: 0.92,
          child: NotesSheet(chat: chat),
        ),
      );

  @override
  ConsumerState<NotesSheet> createState() => _NotesSheetState();
}

class _NotesSheetState extends ConsumerState<NotesSheet> {
  late String? _open = widget.chat;
  final _texts = <String, TextEditingController>{};

  /// Each chat's own box: what is typed for one viewer never goes to another.
  TextEditingController _text(LinkChat chat) =>
      _texts[chat.key] ??= TextEditingController()
        ..addListener(() => setState(() {}));

  @override
  void dispose() {
    for (final t in _texts.values) {
      t.dispose();
    }
    super.dispose();
  }

  NotesController get _notes => ref.read(notesControllerProvider.notifier);

  void _send(LinkChat chat) {
    final t = _text(chat).text.trim();
    if (t.isEmpty || replyLength(t) > maxReply) return;
    _text(chat).clear();
    unawaited(_notes.reply(chat.key, t));
  }

  @override
  Widget build(BuildContext context) {
    final chats = ref.watch(notesControllerProvider);
    final chat = chats.where((c) => c.key == _open).firstOrNull;
    if (chat != null && chat.unread > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notes.read(chat.key);
      });
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        18,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            icon: Icons.chat_bubble_rounded,
            title: chat == null
                ? s.notesTitle
                : s.noteFrom(chat.name, chat.label),
            onClose: chat != null && widget.chat == null
                ? () => setState(() => _open = null)
                : null,
          ),
          const SizedBox(height: 8),
          Expanded(child: chat == null ? _list(chats) : _thread(chat)),
          if (chat != null) ..._replyBox(chat),
        ],
      ),
    );
  }

  Widget _list(List<LinkChat> chats) {
    if (chats.isEmpty) {
      return Center(
        child: Text(
          s.notesEmpty,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Palette.muted),
        ),
      );
    }
    return ListView(
      children: [
        for (final c in chats)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Badge(
              isLabelVisible: c.unread > 0,
              label: Text('${c.unread}'),
              child: const Icon(
                Icons.chat_bubble_rounded,
                color: Palette.accent,
              ),
            ),
            title: Text(s.noteFrom(c.name, c.label)),
            subtitle: Text(
              c.lines.last.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Palette.muted),
            ),
            onTap: () => setState(() => _open = c.key),
          ),
      ],
    );
  }

  Widget _thread(LinkChat chat) => ListView(
    reverse: true, // newest at the bottom, kept in view
    children: [
      for (final l in chat.lines.reversed)
        _Bubble(
          line: l,
          onRetry: () => unawaited(_notes.retry(chat.key, l)),
          onMap: () => _showOnMap(l, chat),
        ),
    ],
  );

  /// The viewer's spot on the map: a 💬 pin with their name, the map flies there, the sheet closes.
  void _showOnMap(ChatLine l, LinkChat chat) {
    final at = l.spot;
    if (at == null) return;
    ref.read(noteSpotProvider.notifier).show(at, chat.name ?? chat.label);
    ref.read(flyToProvider.notifier).go(at.lon, at.lat);
    Navigator.of(context).maybePop();
  }

  List<Widget> _replyBox(LinkChat chat) {
    if (chat.room == null) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            s.noReplyHere,
            style: const TextStyle(color: Palette.muted),
          ),
        ),
      ];
    }
    final n = replyLength(_text(chat).text);
    final tooLong = n > maxReply;
    return [
      const SizedBox(height: 6),
      Text(
        s.replyOnlyLive,
        style: const TextStyle(color: Palette.muted, fontSize: 12),
      ),
      const SizedBox(height: 4),
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _text(chat),
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(chat),
              decoration: InputDecoration(
                hintText: s.replyHint,
                errorText: tooLong ? s.replyTooLong(maxReply) : null,
                counterText: '$n/$maxReply',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Pill(
            label: s.reply,
            icon: Icons.send_rounded,
            style: PillStyle.on,
            onTap: n == 0 || tooLong ? null : () => _send(chat),
          ),
        ],
      ),
    ];
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.line,
    required this.onRetry,
    required this.onMap,
  });

  final ChatLine line;
  final VoidCallback onRetry;
  final VoidCallback onMap;

  @override
  Widget build(BuildContext context) {
    final state = line.state;
    return Align(
      alignment: line.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        decoration: BoxDecoration(
          color: line.mine ? Palette.tile : Palette.panelDeep,
          border: Border.all(
            color: line.mine ? Palette.gold : Palette.edge,
            width: 2,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: line.mine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (line.mine)
              Text(
                s.notesYou,
                style: const TextStyle(
                  color: Palette.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            Text(line.text),
            if (line.spot != null)
              TextButton.icon(
                onPressed: onMap,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  foregroundColor: Palette.accent,
                ),
                icon: const Icon(Icons.place_rounded, size: 16),
                label: Text(s.onTheMap),
              ),
            if (state == ReplyState.failed)
              GestureDetector(
                onTap: onRetry,
                child: Text(
                  s.replyFailed,
                  style: const TextStyle(
                    color: Palette.error,
                    fontSize: 12,
                    decoration: TextDecoration.underline,
                  ),
                ),
              )
            else if (state != null)
              Text(
                state == ReplyState.sending ? s.replySending : s.replySent,
                style: const TextStyle(color: Palette.muted, fontSize: 12),
              ),
          ],
        ),
      ),
    );
  }
}
