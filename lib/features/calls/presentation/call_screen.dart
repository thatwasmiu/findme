import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/bag/presentation/bag_widgets.dart';
import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/presentation/call_layer.dart';
import 'package:findme/features/calls/presentation/calls_controller.dart';
import 'package:findme/features/tracker/domain/location_source.dart';
import 'package:findme/features/trail/domain/colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A voice call: who it is, how it goes, and the buttons. Leaving the page leaves the call on ([CallLayer]'s bar).
class CallScreen extends ConsumerWidget {
  const CallScreen({super.key});

  static Route<void> route() => PageRouteBuilder<void>(
    settings: Screen.call.route,
    pageBuilder: (_, _, _) => const CallScreen(),
    transitionsBuilder: (_, a, _, child) =>
        FadeTransition(opacity: a, child: child),
    transitionDuration: const Duration(milliseconds: 150),
    reverseTransitionDuration: const Duration(milliseconds: 150),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final call = ref.watch(callsControllerProvider);
    if (call == null) {
      return const ColoredBox(color: Palette.panelDeep); // closing
    }
    final ctl = ref.read(callsControllerProvider.notifier);
    final p = call.person;
    final name = p.byLink ? (p.name ?? s.callSomeone) : callName(p);
    final color = friendColor(p.id ?? p.label ?? '');
    return Scaffold(
      backgroundColor: Palette.panelDeep,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: panelGradient),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (_, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: box.maxHeight,
                  minWidth: box.maxWidth,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Pill(
                          label: '',
                          icon: Icons.keyboard_arrow_down_rounded,
                          style: PillStyle.ghost,
                          semanticLabel: s.callMinimise,
                          onTap: () => Navigator.maybePop(context),
                        ),
                      ),
                      Column(
                        children: [
                          AvatarCircle(
                            media: p.avatar,
                            size: 120,
                            border: color,
                            borderWidth: 4,
                            fallback: Initial(name, color, fontSize: 48),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Palette.ink,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              fontStyle: FontStyle.italic,
                              shadows: [
                                Shadow(
                                  color: Palette.edge,
                                  offset: Offset(3, 3),
                                ),
                              ],
                            ),
                          ),
                          if (p.byLink)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '🔗 ${p.label}',
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Palette.accent),
                              ),
                            ),
                          const SizedBox(height: 10),
                          CallLine(call),
                          if (call.end == CallEnd.noMic)
                            Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: Pill(
                                label: s.openSettings,
                                style: PillStyle.on,
                                onTap: () => unawaited(
                                  ref
                                      .read(locationSourceProvider)
                                      .openSettings(),
                                ),
                              ),
                            ),
                          if (p.byLink && !call.ended && call.incoming)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Notice(s.callByLink),
                            ),
                        ],
                      ),
                      Column(
                        children: [
                          if (p.link != null) _LinkStop(call, ctl),
                          const SizedBox(height: 18),
                          _keys(call, ctl),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _keys(CallView call, CallsController ctl) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 14,
    runSpacing: 14,
    children: call.ended
        ? [CallKey(icon: Icons.close_rounded, label: s.close, onTap: ctl.close)]
        : call.step == CallStep.incoming
        ? [
            CallKey(
              icon: Icons.call_end_rounded,
              label: s.callDecline,
              color: Palette.rec,
              ink: Colors.white,
              onTap: ctl.decline,
            ),
            CallKey(
              icon: Icons.call_rounded,
              label: s.callAnswer,
              color: Palette.live,
              ink: Palette.edge,
              onTap: ctl.answer,
            ),
          ]
        : [
            CallKey(
              icon: call.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
              label: call.muted ? s.callUnmute : s.callMute,
              selected: call.muted,
              onTap: () => unawaited(ctl.mute(on: !call.muted)),
            ),
            CallKey(
              icon: Icons.call_end_rounded,
              label: s.callHangUp,
              color: Palette.rec,
              ink: Colors.white,
              onTap: ctl.hangUp,
            ),
            CallKey(
              icon: Icons.volume_up_rounded,
              label: s.callSpeaker,
              selected: call.speaker,
              onTap: () => unawaited(ctl.speaker(on: !call.speaker)),
            ),
          ],
  );
}

/// A link's owner can shut it for calls from the very call that bothers them.
class _LinkStop extends StatefulWidget {
  const _LinkStop(this.call, this.ctl);

  final CallView call;
  final CallsController ctl;

  @override
  State<_LinkStop> createState() => _LinkStopState();
}

class _LinkStopState extends State<_LinkStop> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _stop() async {
    setState(() => _busy = true);
    final ok = await widget.ctl.stopLink();
    if (mounted) {
      setState(() {
        _busy = false;
        _failed = !ok;
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.call.linkOff
      ? Notice(s.callLinkStopped)
      : Column(
          children: [
            Pill(
              label: s.callLinkStop,
              icon: Icons.phone_disabled_rounded,
              style: PillStyle.ghost,
              onTap: _busy ? null : () => unawaited(_stop()),
            ),
            if (_failed) Notice(s.cantDoTryAgain, error: true),
          ],
        );
}
