import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/idp_api.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the signed-in account has a password; asked once each time 👤 opens. Null: signed out.
final FutureProvider<PasswordInfo?> passwordInfoProvider =
    FutureProvider.autoDispose<PasswordInfo?>((ref) {
      ref.watch(signedInProvider);
      return ref.watch(authRepositoryProvider).passwordInfo();
    }, retry: (_, _) => null); // no answer: the row has its own "try again"

/// The password rules of our forms and of both providers: 8 characters, with A, a, 1 and a symbol.
bool strongPassword(String p) =>
    p.length >= 8 &&
    p.contains(RegExp('[a-z]')) &&
    p.contains(RegExp('[A-Z]')) &&
    p.contains(RegExp(r'\d')) &&
    p.contains(RegExp('[^A-Za-z0-9]'));

/// In 👤, under the row Mật khẩu. No password yet (joined with Google): choose one, and sign in with the email from
/// then on too. Has one: the current one, then the new one. What is typed lives in these fields only.
class PasswordSetting extends ConsumerStatefulWidget {
  const PasswordSetting({super.key});

  @override
  ConsumerState<PasswordSetting> createState() => _PasswordSettingState();
}

class _PasswordSettingState extends ConsumerState<PasswordSetting> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String _err = '';
  String _note = '';

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() f) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _err = '';
      _note = '';
    });
    final auth = ref.read(authControllerProvider.notifier);
    try {
      await f();
    } on AuthExpired {
      auth.expired();
    } on Object catch (e, st) {
      reportSignIn(e, st);
      if (mounted) setState(() => _err = signInMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(PasswordInfo info) => _run(() async {
    if (info.has && _current.text.isEmpty) {
      throw const AuthError('current-password');
    }
    if (!strongPassword(_next.text)) {
      throw const AuthError('InvalidPasswordException');
    }
    final auth = ref.read(authRepositoryProvider);
    if (info.has) {
      await auth.changePassword(info, _current.text, _next.text);
    } else {
      final done = await ref
          .read(authControllerProvider.notifier)
          .setPassword(info, _next.text);
      if (!done) {
        if (mounted) setState(() => _note = s.passwordGoogleUnfinished);
        return;
      }
    }
    if (!mounted) return;
    TextInput.finishAutofillContext();
    _current.clear();
    _next.clear();
    setState(() {
      _show = false;
      _note = auth.canReset ? s.passwordSavedElsewhere : s.passwordSaved;
    });
    ref.invalidate(passwordInfoProvider);
  });

  Future<void> _link(PasswordInfo info) => _run(() async {
    await ref.read(authRepositoryProvider).resetPassword(info.email);
    if (mounted) setState(() => _note = s.passwordLinkSent(info.email));
  });

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(passwordInfoProvider);
    if (info.hasError && !info.isLoading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Notice(signInMessage(info.error!), error: true),
          const SizedBox(height: 8),
          Pill(
            label: s.tryAgain,
            onTap: () => ref.invalidate(passwordInfoProvider),
          ),
        ],
      );
    }
    return switch (info.value) {
      null => Notice(s.waitABit),
      final x => _form(x),
    };
  }

  Widget _form(PasswordInfo info) => AutofillGroup(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!info.has) ...[
          Notice(s.passwordWhy(info.email)),
          const SizedBox(height: 10),
        ] else ...[
          if (info.social) ...[
            Notice(s.passwordSocial),
            const SizedBox(height: 10),
          ],
          TextField(
            key: const Key('current-password'),
            controller: _current,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(hintText: s.currentPassword),
          ),
          const SizedBox(height: 10),
        ],
        TextField(
          key: const Key('new-password'),
          controller: _next,
          obscureText: !_show,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: const [AutofillHints.newPassword],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(info),
          decoration: InputDecoration(
            hintText: s.newPassword,
            suffixIcon: IconButton(
              tooltip: _show ? s.hidePassword : s.showPassword,
              color: Palette.muted,
              icon: Icon(
                _show ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              ),
              onPressed: () => setState(() => _show = !_show),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (_err.isEmpty && _note.isEmpty) ...[
          Notice(s.authBadPassword),
          if (info.googleId != null && !info.has) ...[
            const SizedBox(height: 4),
            Notice(s.passwordGoogleAsks),
          ],
        ],
        if (_note.isNotEmpty) Notice(_note),
        if (_err.isNotEmpty) Notice(_err, error: true),
        const SizedBox(height: 10),
        Pill(
          label: _busy ? s.waitABit : s.savePassword,
          style: PillStyle.on,
          onTap: _busy ? null : () => _save(info),
        ),
        // The way in without the current one, or without a fresh Google sign-in.
        if (info.email.isNotEmpty &&
            ref.read(authRepositoryProvider).canReset) ...[
          const SizedBox(height: 10),
          Pill(label: s.passwordLink, onTap: _busy ? null : () => _link(info)),
        ],
      ],
    ),
  );
}
