import 'dart:async';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/bag/presentation/bag_editor.dart';
import 'package:findme/features/checkin/data/checkin_repository.dart';
import 'package:findme/features/checkin/presentation/reminder_setting.dart';
import 'package:findme/features/friends/data/friends_repository.dart';
import 'package:findme/features/friends/presentation/friends_controller.dart';
import 'package:findme/features/trail/presentation/offline_map_setting.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 👤 Tài khoản (the web's AccountPanel.tsx): your bag and avatar, sign out, and delete the account for good
/// (App Store 5.1.1(v)).
class AccountSheet extends ConsumerStatefulWidget {
  const AccountSheet({super.key});

  static Future<void> open(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const AccountSheet(),
  );

  @override
  ConsumerState<AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends ConsumerState<AccountSheet> {
  bool _busy = false;
  String _err = '';

  /// The typed name, or null when cancelled.
  Future<String?> _askName(String name) {
    // No controller: one disposed when the dialog closes is still read by its closing animation.
    var typed = '';
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.deleteAccountWarning),
            const SizedBox(height: 12),
            Text(s.typeNameToDelete(name)),
            TextField(
              key: const Key('confirmName'),
              onChanged: (v) => typed = v,
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(s.nevermind),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, typed),
            child: Text(s.delete),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(String name) async {
    final typed = await _askName(name);
    if (typed == null || !mounted) return;
    if (typed.trim() != name) {
      setState(() => _err = s.nameMismatch);
      return;
    }
    setState(() {
      _err = '';
      _busy = true;
    });
    final auth = ref.read(authControllerProvider.notifier);
    try {
      // Check-ins on Google Cloud first, while the sign-in still works: every day and the streak go. A failure
      // stops the delete, so nothing is left behind there; try again.
      await ref.read(checkinRepositoryProvider)?.forget();
      await ref.read(friendsRepositoryProvider).deleteMe();
      // A deliberate sign-out: also stops the tracker, which would otherwise keep uploading for a deleted account.
      await auth.signOut();
    } on AuthExpired {
      await auth.signOut(); // already gone
    } on AccountMissing {
      await auth.signOut(); // switched off: a delete that stopped halfway; it finishes on the next try
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => _err = e is FriendError && e.code == 'owner'
              ? s.ownerCantDelete
              : s.deleteUnfinished,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "Luôn bật" / "Chỉ khi đi".
  @override
  Widget build(BuildContext context) {
    final me = ref.watch(friendsControllerProvider.select((s) => s.me));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '👤 ${me?.name ?? s.account}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
              Pill(
                label: '✕',
                style: PillStyle.ghost,
                semanticLabel: s.close,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (me != null)
            Pill(
              label: s.myBagAndAvatar,
              style: PillStyle.lav,
              onTap: () => BagEditor.open(context),
            ),
          const SizedBox(height: 8),
          Pill(
            label: s.signOutButton,
            onTap: () => ref.read(authControllerProvider.notifier).signOut(),
          ),
          const SizedBox(height: 12),
          const _LanguageSwitch(),
          if (ref.watch(appConfigProvider).map != null) ...[
            const SizedBox(height: 12),
            const OfflineMapSetting(),
          ],
          if (ref.watch(checkinRepositoryProvider) != null) ...[
            const SizedBox(height: 12),
            const ReminderSetting(),
          ],
          const Divider(height: 24),
          if (me != null && me.owner)
            Notice(s.ownerCantDelete)
          else if (me != null) ...[
            Pill(
              label: _busy ? s.deleting : s.deleteAccountButton,
              onTap: _busy ? null : () => _delete(me.name),
            ),
            const SizedBox(height: 4),
            Notice(s.deleteAccountNote),
          ],
          if (_err.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Notice(_err, error: true),
            ),
        ],
      ),
    );
  }
}

/// Theo điện thoại / Tiếng Việt / English, saved on this phone. A change rebuilds the whole app, which also closes
/// this sheet.
class _LanguageSwitch extends ConsumerWidget {
  const _LanguageSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choice = ref.watch(languageProvider);
    final lang = ref.read(languageProvider.notifier);
    bool picked(AppLang l) => !choice.followPhone && choice.lang == l;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.language, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            Pill(
              label: s.followPhone,
              selected: choice.followPhone,
              onTap: () => lang.set(null),
            ),
            Pill(
              label: s.langVi,
              selected: picked(AppLang.vi),
              onTap: () => lang.set(AppLang.vi),
            ),
            Pill(
              label: s.langEn,
              selected: picked(AppLang.en),
              onTap: () => lang.set(AppLang.en),
            ),
          ],
        ),
      ],
    );
  }
}
