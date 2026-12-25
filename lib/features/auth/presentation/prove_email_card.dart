import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/browser_login.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// After a first GitHub, Facebook or Discord sign-in: prove an email by code (the web's `ProveEmail`). From then on
/// that login opens its account by itself.
// ponytail: kept in memory; if Android ends the app while the email is read, the person presses the button again.
class ProveEmailCard extends ConsumerStatefulWidget {
  const ProveEmailCard({
    required this.proof,
    required this.onCancel,
    super.key,
  });

  final SocialProof proof;
  final VoidCallback onCancel;

  @override
  ConsumerState<ProveEmailCard> createState() => _ProveEmailCardState();
}

class _ProveEmailCardState extends ConsumerState<ProveEmailCard> {
  late final _email = TextEditingController(text: widget.proof.email);
  final _code = TextEditingController();
  late bool _sent = widget.proof.sent;
  bool _busy = false;
  String _err = '';

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _prove({String email = '', String code = ''}) async {
    if (email.trim().isEmpty && code.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .proveEmail(widget.proof, email: email, code: code);
      if (mounted) setState(() => _sent = true);
    } on Object catch (e, st) {
      reportSignIn(e, st);
      if (mounted) setState(() => _err = signInMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() => _prove(email: _email.text);
  Future<void> _confirm() => _prove(code: _code.text);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Notice(s.proveWhy),
      const SizedBox(height: 10),
      TextField(
        key: const Key('prove-email'),
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        autofillHints: const [AutofillHints.email],
        onChanged: (_) => setState(() => _sent = false),
        decoration: InputDecoration(hintText: s.email),
      ),
      if (_sent) ...[
        const SizedBox(height: 10),
        Notice(s.codeSent),
        const SizedBox(height: 10),
        TextField(
          key: const Key('prove-code'),
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autofillHints: const [AutofillHints.oneTimeCode],
          onSubmitted: (_) => _confirm(),
          decoration: InputDecoration(hintText: s.codeHint, counterText: ''),
        ),
      ],
      if (_err.isNotEmpty) ...[
        const SizedBox(height: 10),
        Notice(_err, error: true),
      ],
      const SizedBox(height: 10),
      Pill(
        label: _busy
            ? s.waitABit
            : _sent
            ? s.confirmButton
            : s.sendCode,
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
      Pill(label: s.backToSignIn, onTap: _busy ? null : widget.onCancel),
    ],
  );
}
