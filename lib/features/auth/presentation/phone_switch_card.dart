import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/phone_repository.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Signed in, but the account records from another phone: a code from its email moves it here. Nothing is sent
/// until asked, so a mistaken sign-in costs neither an email nor the other phone its tracking.
class PhoneSwitchCard extends ConsumerStatefulWidget {
  const PhoneSwitchCard({super.key});

  @override
  ConsumerState<PhoneSwitchCard> createState() => _PhoneSwitchCardState();
}

class _PhoneSwitchCardState extends ConsumerState<PhoneSwitchCard> {
  final _code = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  String _err = '';
  String _note = '';

  AuthController get _auth => ref.read(authControllerProvider.notifier);

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() {
      _busy = true;
      _err = '';
      _note = '';
    });
    try {
      await f();
    } on AuthExpired {
      _auth.expired(); // the session ended meanwhile: sign in again
    } on Object catch (e) {
      if (mounted) setState(() => _err = signInMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() => _run(() async {
    await ref.read(phoneRepositoryProvider).sendCode();
    if (!mounted) return;
    setState(() {
      _note = _sent ? s.codeResent : s.codeSent;
      _sent = true;
    });
  });

  Future<void> _confirm() async {
    if (_code.text.trim().isEmpty) return;
    await _run(() => _auth.switchPhone(_code.text));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Notice(s.phoneSwitch),
      if (_sent) ...[
        const SizedBox(height: 10),
        TextField(
          key: const Key('phone-code'),
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autofillHints: const [AutofillHints.oneTimeCode],
          onSubmitted: (_) => _confirm(),
          decoration: InputDecoration(hintText: s.codeHint, counterText: ''),
        ),
      ],
      if (_note.isNotEmpty) ...[const SizedBox(height: 10), Notice(_note)],
      if (_err.isNotEmpty) ...[
        const SizedBox(height: 10),
        Notice(_err, error: true),
      ],
      const SizedBox(height: 10),
      Pill(
        label: _busy
            ? s.waitABit
            : _sent
            ? s.phoneSwitchConfirm
            : s.phoneSwitchSend(_auth.codeTo),
        style: PillStyle.on,
        onTap: _busy
            ? null
            : _sent
            ? _confirm
            : _send,
      ),
      if (_sent) ...[
        const SizedBox(height: 8),
        Pill(label: s.resendCode, onTap: _busy ? null : _send),
      ],
      const SizedBox(height: 8),
      Pill(label: s.signOut, onTap: _busy ? null : _auth.signOut),
    ],
  );
}
