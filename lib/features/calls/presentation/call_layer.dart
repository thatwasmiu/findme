import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/shapes.dart';
import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/domain/call_message.dart';
import 'package:findme/features/calls/presentation/call_panel.dart';
import 'package:findme/features/calls/presentation/calls_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The left edge's panel and tab: square against the edge, round on the app's side.
const callTabRadius = BorderRadius.horizontal(right: Radius.circular(16));

/// Over the whole app: a call's panel at the left edge, which folds to a small gold tab. Everything beside it can still
/// be used, on any page or sheet.
class CallLayer extends ConsumerStatefulWidget {
  const CallLayer({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<CallLayer> createState() => _CallLayerState();
}

class _CallLayerState extends ConsumerState<CallLayer> {
  bool _folded = false;

  void _fold({required bool on}) => setState(() => _folded = on);

  @override
  Widget build(BuildContext context) {
    ref.listen(callsControllerProvider, (before, _) {
      if (before == null) _fold(on: false); // every call begins open
    });
    final call = ref.watch(callsControllerProvider);
    // Ringing and the end are always shown whole: there is something to press, or to read.
    final canFold =
        call != null && !call.ended && call.step != CallStep.incoming;
    return Stack(
      children: [
        widget.child,
        // Last: it is still read aloud while a sheet is open (a sheet hides what comes before it).
        if (call != null)
          Positioned.fill(
            child: SafeArea(
              left: false,
              child: Align(
                // Above the middle, clear of the map's own buttons and of the keyboard.
                alignment: const Alignment(-1, -0.3),
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 150),
                  alignment: Alignment.centerLeft,
                  child: _folded && canFold
                      ? _Tab(call, onTap: () => _fold(on: false))
                      : CallPanel(
                          call,
                          onFold: canFold ? () => _fold(on: true) : null,
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab(this.call, {required this.onTap});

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
      elevation: 8,
      borderRadius: callTabRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.call_rounded, size: 22, color: Palette.onGold),
                if (call.step == CallStep.talking) ...[
                  const SizedBox(height: 4),
                  CallLine(call, color: Palette.onGold),
                ],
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
  const CallLine(this.call, {super.key, this.color});

  final CallView call;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: color ?? Palette.muted,
      fontSize: 13,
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
      child: Text(callWords(call), style: style),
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
        width: 68,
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
                  width: 60,
                  height: 48,
                  child: Icon(
                    icon,
                    size: 24,
                    color: on ? Palette.accent : ink ?? Palette.ink,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                color: Palette.ink,
                fontSize: 12,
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
