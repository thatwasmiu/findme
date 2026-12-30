import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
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

/// A voice call: who it is, how it goes, and the buttons, on a small panel at the left edge. The app beside it goes on
/// working; [onFold] tucks the panel away to a tab ([CallLayer]).
class CallPanel extends ConsumerWidget {
  const CallPanel(this.call, {required this.onFold, super.key});

  final CallView call;

  /// Null: cannot be tucked away (it rings, or has something to say).
  final VoidCallback? onFold;

  static const double width = 236;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctl = ref.read(callsControllerProvider.notifier);
    final p = call.person;
    final name = p.byLink ? (p.name ?? s.callSomeone) : callName(p);
    final color = friendColor(p.id ?? p.label ?? '');
    return Material(
      color: Palette.panelDeep,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: callTabRadius,
        side: BorderSide(color: Palette.edge, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: width,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  AvatarCircle(
                    media: p.avatar,
                    border: color,
                    fallback: Initial(name, color, fontSize: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Palette.ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        if (p.byLink)
                          Text(
                            '🔗 ${p.label}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Palette.accent,
                              fontSize: 13,
                            ),
                          ),
                        CallLine(call),
                      ],
                    ),
                  ),
                  if (onFold case final fold?)
                    Semantics(
                      button: true,
                      label: s.callMinimise,
                      excludeSemantics: true,
                      onTap: fold,
                      child: InkResponse(
                        onTap: fold,
                        radius: 24,
                        child: SizedBox(
                          width: 36,
                          height: 48,
                          child: Icon(
                            Icons.chevron_left_rounded,
                            color: Palette.muted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (call.end == CallEnd.noMic) ...[
                const SizedBox(height: 10),
                Pill(
                  label: s.openSettings,
                  style: PillStyle.on,
                  onTap: () => unawaited(
                    ref.read(locationSourceProvider).openSettings(),
                  ),
                ),
              ],
              if (p.byLink && !call.ended && call.incoming) ...[
                const SizedBox(height: 10),
                Notice(s.callByLink),
              ],
              const SizedBox(height: 10),
              _keys(call, ctl),
              if (p.link != null) ...[
                const SizedBox(height: 6),
                _LinkStop(call, ctl),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _keys(CallView call, CallsController ctl) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 4,
    runSpacing: 8,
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
