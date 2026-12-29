import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/domain/call_message.dart';
import 'package:findme/features/calls/presentation/call_screen.dart';
import 'package:findme/features/calls/presentation/calls_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Over the whole app: opens the call's page when a call begins, closes it at its end, and keeps a gold bar at the top
/// while a call goes on under another screen (Android's back leaves the page, not the call).
class CallLayer extends ConsumerStatefulWidget {
  const CallLayer({required this.navigator, required this.child, super.key});

  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  @override
  ConsumerState<CallLayer> createState() => _CallLayerState();
}

class _CallLayerState extends ConsumerState<CallLayer> {
  Route<void>? _page;

  void _open() {
    if (_page != null) return;
    final nav = widget.navigator.currentState;
    if (nav == null) return;
    final page = _page = CallScreen.route();
    unawaited(
      nav.push(page).whenComplete(() {
        if (mounted && identical(_page, page)) setState(() => _page = null);
      }),
    );
    setState(() {});
  }

  void _close() {
    final page = _page;
    if (page == null || !page.isActive) return;
    widget.navigator.currentState?.removeRoute(page);
    setState(() => _page = null);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(callsControllerProvider, (before, now) {
      // After this frame: a call that is there when the app opens has no navigator yet.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final call = ref.read(callsControllerProvider);
        if (call == null) {
          _close();
        } else if (before == null) {
          _open();
        }
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    });
    final call = ref.watch(callsControllerProvider);
    final bar = call != null && _page == null;
    final media = MediaQuery.of(context);
    return Column(
      // Bottom first: the bar is on top, and still read aloud while a sheet is open (a sheet hides what comes before it).
      verticalDirection: VerticalDirection.up,
      children: [
        // The same widgets with and without the bar: the app under it keeps its state.
        Expanded(
          child: MediaQuery(
            data: bar ? media.removePadding(removeTop: true) : media,
            child: widget.child,
          ),
        ),
        if (bar) _Bar(call, onTap: _open),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.call, {required this.onTap});

  final CallView call;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: s.callBack,
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      color: Palette.gold,
      child: InkWell(
        onTap: onTap,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.call_rounded, size: 18, color: Palette.onGold),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    callName(call.person),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Palette.onGold,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CallLine(call, color: Palette.onGold, short: true),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The call's state in words, or its running time.
class CallLine extends StatelessWidget {
  const CallLine(this.call, {super.key, this.color, this.short = false});

  final CallView call;
  final Color? color;

  /// Under another screen: one line.
  final bool short;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: color ?? Palette.muted,
      fontSize: short ? 13 : 16,
      fontWeight: FontWeight.w700,
    );
    final since = call.since;
    if (call.step == CallStep.talking && since != null) {
      return StreamBuilder(
        stream: Stream<void>.periodic(const Duration(seconds: 1)),
        builder: (_, _) => Text(
          talkedFor(DateTime.now().difference(since)),
          style: style.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    }
    return Semantics(
      liveRegion: true,
      child: Text(
        callWords(call),
        textAlign: TextAlign.center,
        maxLines: short ? 1 : null,
        style: style,
      ),
    );
  }
}

/// A round button of a call, with its word under it.
class CallKey extends StatelessWidget {
  const CallKey({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
    this.color,
    this.ink,
    this.selected,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final Color? ink;

  /// For a switch (mute, speaker): on or off.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final on = selected ?? false;
    final shape = SlantBorder(
      slant: 8,
      side: BorderSide(color: on ? Palette.gold : Palette.edge, width: 2),
    );
    return Semantics(
      button: true,
      toggled: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: SizedBox(
        width: 96,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              color: color ?? Palette.tile,
              shape: shape,
              child: InkWell(
                customBorder: shape,
                onTap: onTap,
                child: SizedBox(
                  width: 72,
                  height: 60,
                  child: Icon(
                    icon,
                    size: 30,
                    color: on ? Palette.accent : ink ?? Palette.ink,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                color: Palette.ink,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What a call's state is called.
String callWords(CallView c) => switch (c.step) {
  CallStep.incoming => s.callIncoming,
  CallStep.asking => s.callAsking,
  CallStep.calling => s.callCalling,
  CallStep.ringing => s.callRinging,
  CallStep.connecting => s.callConnecting,
  CallStep.talking => '',
  CallStep.mending => s.callMending,
  CallStep.ended => switch (c.end) {
    CallEnd.hungUp || null => s.callHungUp,
    CallEnd.declined => c.incoming ? s.callHungUp : s.callDeclined,
    CallEnd.busy => s.callBusy,
    CallEnd.noAnswer => s.callNoAnswer,
    CallEnd.missed => s.callMissed,
    CallEnd.elsewhere => s.callElsewhere,
    CallEnd.noPhone => s.callNoPhone,
    CallEnd.slow => s.callSlow,
    CallEnd.off => s.callOff,
    CallEnd.gone => s.callGone,
    CallEnd.offline => s.callOffline,
    CallEnd.noMic => s.callNoMic,
    CallEnd.failed => s.callFailed,
    CallEnd.lost => s.callLost,
    CallEnd.limit => s.callLimit,
  },
};
