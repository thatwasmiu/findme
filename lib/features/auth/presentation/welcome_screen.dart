import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/data/browser_login.dart';
import 'package:findme/features/auth/data/google_login.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/auth/presentation/phone_switch_card.dart';
import 'package:findme/features/auth/presentation/prove_email_card.dart';
import 'package:findme/features/bag/presentation/bag_sheet.dart'
    show linkOpenerProvider;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The web says "go to /admin"; the app has no admin page, so it points to the web.
String get noAccountText => s.noAccount;

/// The welcome card: starting up, sign-in form, or "this login has no map" (the web's App.tsx welcome).
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = ref.watch(authControllerProvider);
    return Scaffold(
      // The app puts the welcome screen on the icon's map (MapBackdrop).
      backgroundColor: Colors.transparent,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: CardBox(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 96,
                      height: 96,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Find Me',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    phase == AuthPhase.loading ? s.starting : s.tagline,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Palette.muted),
                  ),
                  const SizedBox(height: 16),
                  if (phase == AuthPhase.signedOut) const SignInForm(),
                  if (phase == AuthPhase.otherPhone) const PhoneSwitchCard(),
                  if (phase == AuthPhase.noAccount) ...[
                    Notice(noAccountText, error: true),
                    const SizedBox(height: 12),
                    Pill(
                      label: s.signOut,
                      style: PillStyle.on,
                      onTap: () =>
                          ref.read(authControllerProvider.notifier).signOut(),
                    ),
                  ],
                  // The web's SignIn.tsx link; the App Store and Play want the policy reachable in the app.
                  // ponytail: only here (signed out); add it to a settings screen too once one exists.
                  TextButton(
                    onPressed: () => ref.read(linkOpenerProvider)(
                      Uri.parse(
                        '${ref.read(appConfigProvider).web}/privacy.html',
                      ),
                    ),
                    child: Text(
                      s.privacyPolicy,
                      style: const TextStyle(
                        color: Palette.muted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (phase != AuthPhase.loading) const _LangSwitch(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// VI / EN before signing in (the account sheet has the full switch, with "follow the phone").
class _LangSwitch extends ConsumerWidget {
  const _LangSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider).lang;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final l in AppLang.values) ...[
          if (l != AppLang.values.first) const SizedBox(width: 6),
          Pill(
            label: l.name.toUpperCase(),
            selected: l == lang,
            semanticLabel: l == AppLang.vi ? s.langVi : s.langEn,
            onTap: () => ref.read(languageProvider.notifier).set(l),
          ),
        ],
      ],
    );
  }
}

const _socialNames = {
  'github': 'GitHub',
  'facebook': 'Facebook',
  'discord': 'Discord',
};

enum _Mode { signin, register, verify }

/// Email + password, sent straight to the sign-in provider. AutofillGroup lets password managers save and fill it. Also self
/// sign-up (the web's `SignIn register`): name, email and password, then the 6-digit code from the email, sent with
/// the password (still in the form), then signed in at once.
class SignInForm extends ConsumerStatefulWidget {
  const SignInForm({super.key});

  @override
  ConsumerState<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends ConsumerState<SignInForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _code = TextEditingController();
  _Mode _mode = _Mode.signin;

  /// A first GitHub, Facebook or Discord sign-in, waiting for a proven email.
  SocialProof? _proof;
  bool _busy = false;
  String _err = '';
  String _note = '';

  @override
  void dispose() {
    for (final c in [_email, _password, _name, _code]) {
      c.dispose();
    }
    super.dispose();
  }

  void _go(_Mode m) => setState(() {
    _mode = m;
    _err = '';
    _note = '';
  });

  Future<void> _run(Future<void> Function() f) async {
    setState(() {
      _busy = true;
      _err = '';
      _note = '';
    });
    try {
      await f();
    } on Object catch (e, st) {
      reportSignIn(e, st);
      if (!mounted) return;
      setState(() {
        // Left unconfirmed by the old sign-up: a new code comes from signing up again.
        if (e is AuthError && e.code == 'UserNotConfirmedException') {
          _mode = _Mode.register;
        }
        _err = signInMessage(e);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() async {
    await ref
        .read(authControllerProvider.notifier)
        .signIn(_email.text, _password.text);
    TextInput.finishAutofillContext();
  }

  Future<void> _submit() {
    // The web's `required` inputs: nothing goes out with an empty field.
    final need = switch (_mode) {
      _Mode.signin => [_email, _password],
      _Mode.register => [_name, _email, _password],
      _Mode.verify => [_email, _password, _code],
    };
    if (need.any((c) => c.text.trim().isEmpty)) return Future.value();
    final auth = ref.read(authRepositoryProvider);
    return switch (_mode) {
      _Mode.signin => _run(_signIn),
      _Mode.register => _run(() async {
        await auth.signUp(
          _email.text,
          _name.text,
        ); // the password stays here until the code is in
        setState(() {
          _mode = _Mode.verify;
          _note = s.codeSent;
        });
      }),
      _Mode.verify => _run(() async {
        // A refused password: fix it here and send the same code again.
        await auth.confirmSignUp(_email.text, _code.text, _password.text);
        await _signIn(); // straight in
      }),
    };
  }

  Future<void> _forgot() => _run(() async {
    if (_email.text.trim().isEmpty) throw const AuthError('bad-email');
    await ref.read(authRepositoryProvider).resetPassword(_email.text);
    setState(() => _note = s.resetSent);
  });

  /// Not an error: closing Google's picker is the usual reason. But never silent, for the times it is not.
  Future<void> _google() => _run(() async {
    final done = await ref
        .read(authControllerProvider.notifier)
        .signInWithGoogle();
    if (!done && mounted) setState(() => _note = s.googleUnfinished);
  });

  Future<void> _social(String provider) => _run(() async {
    final proof = await ref
        .read(authControllerProvider.notifier)
        .signInWithSocial(provider);
    if (mounted) setState(() => _proof = proof);
  });

  /// A new code replaces the old: the same call as the first step.
  Future<void> _resend() => _run(() async {
    await ref.read(authRepositoryProvider).signUp(_email.text, _name.text);
    setState(() => _note = s.codeResent);
  });

  @override
  Widget build(BuildContext context) => _proof == null
      ? _form()
      : ProveEmailCard(
          proof: _proof!,
          onCancel: () => setState(() => _proof = null),
        );

  Widget _form() => AutofillGroup(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ref.read(authControllerProvider.notifier).movedAway) ...[
          Notice(s.movedAway),
          const SizedBox(height: 10),
        ],
        if (_mode == _Mode.register) ...[
          TextField(
            key: const Key('name'),
            controller: _name,
            maxLength: 40,
            autofillHints: const [AutofillHints.nickname],
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(hintText: s.yourName, counterText: ''),
          ),
          const SizedBox(height: 10),
        ],
        TextField(
          key: const Key('email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          autofillHints: const [AutofillHints.username, AutofillHints.email],
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(hintText: s.email),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('password'),
          controller: _password,
          obscureText: true,
          autofillHints: [
            if (_mode == _Mode.signin)
              AutofillHints.password
            else
              AutofillHints.newPassword,
          ],
          textInputAction: _mode == _Mode.verify
              ? TextInputAction.next
              : TextInputAction.done,
          onSubmitted: _mode == _Mode.verify ? null : (_) => _submit(),
          decoration: InputDecoration(hintText: s.password),
        ),
        if (_mode == _Mode.verify) ...[
          const SizedBox(height: 10),
          TextField(
            key: const Key('code'),
            controller: _code,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            autofillHints: const [AutofillHints.oneTimeCode],
            onSubmitted: (_) => _submit(),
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
              : switch (_mode) {
                  _Mode.signin => s.signInButton,
                  _Mode.register => s.createAccountButton,
                  _Mode.verify => s.confirmButton,
                },
          style: PillStyle.on,
          onTap: _busy ? null : _submit,
        ),
        if (_mode == _Mode.signin &&
            ref.read(authRepositoryProvider).canReset) ...[
          const SizedBox(height: 8),
          Pill(label: s.forgotPassword, onTap: _busy ? null : _forgot),
        ],
        if (_mode != _Mode.verify &&
            ref.watch(googleLoginProvider) != null) ...[
          const SizedBox(height: 8),
          Pill(label: s.googleButton, onTap: _busy ? null : _google),
        ],
        if (_mode != _Mode.verify)
          for (final p in ref.watch(appConfigProvider).socialLogins) ...[
            const SizedBox(height: 8),
            Pill(
              label: s.socialButton(_socialNames[p]!),
              onTap: _busy ? null : () => _social(p),
            ),
          ],
        if (_mode == _Mode.verify) ...[
          const SizedBox(height: 8),
          Pill(
            label: s.resendCode,
            onTap:
                _busy || _email.text.trim().isEmpty || _name.text.trim().isEmpty
                ? null
                : _resend,
          ),
        ],
        const SizedBox(height: 8),
        if (_mode == _Mode.signin)
          Pill(label: s.noAccountYet, onTap: () => _go(_Mode.register))
        else
          Pill(label: s.backToSignIn, onTap: () => _go(_Mode.signin)),
      ],
    ),
  );
}
