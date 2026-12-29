import 'dart:async';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/perf/screen_watch.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/core/widgets/menu_row.dart';
import 'package:findme/core/widgets/pill.dart';
import 'package:findme/core/widgets/sheet_header.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/auth/presentation/password_setting.dart';
import 'package:findme/features/bag/presentation/bag_editor.dart';
import 'package:findme/features/checkin/data/checkin_repository.dart';
import 'package:findme/features/checkin/domain/streak.dart';
import 'package:findme/features/checkin/presentation/checkin_controller.dart';
import 'package:findme/features/checkin/presentation/reminder_setting.dart';
import 'package:findme/features/friends/data/friends_repository.dart';
import 'package:findme/features/friends/presentation/friends_controller.dart';
import 'package:findme/features/looks/data/colours.dart';
import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/data/looks.dart';
import 'package:findme/features/looks/data/sounds.dart';
import 'package:findme/features/looks/presentation/look_preview.dart';
import 'package:findme/features/looks/presentation/looks_setting.dart';
import 'package:findme/features/looks/presentation/map_pictures_setting.dart';
import 'package:findme/features/looks/presentation/whole_look_setting.dart';
import 'package:findme/features/pins/presentation/uploads_controller.dart';
import 'package:findme/features/trail/data/map_styles.dart';
import 'package:findme/features/trail/data/offline_map.dart';
import 'package:findme/features/trail/presentation/map_style_setting.dart';
import 'package:findme/features/trail/presentation/offline_map_setting.dart';
import 'package:findme/features/trail/presentation/style_gallery_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 👤 Tài khoản (the web's AccountPanel.tsx): your bag and avatar, your password, how the app looks, the phone's settings,
/// one card per category; a row shows how it is set and opens its choices in a sheet of its own. Then sign out, and delete the account for good (App Store 5.1.1(v)). Everything under the
/// name scrolls, so the last button is always in reach.
class AccountSheet extends ConsumerStatefulWidget {
  const AccountSheet({super.key});

  static Future<void> open(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    routeSettings: Screen.account.route,
    useSafeArea: true,
    builder: (_) =>
        const FractionallySizedBox(heightFactor: 0.92, child: AccountSheet()),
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
    // Read now: the page may be closed before the delete ends, which goes on all the same.
    final auth = ref.read(authControllerProvider.notifier);
    final checkins = ref.read(checkinRepositoryProvider);
    final friends = ref.read(friendsRepositoryProvider);
    final uploads = ref.read(uploadsControllerProvider.notifier);
    try {
      // Check-ins on Google Cloud first, while the sign-in still works: every day and the streak go. A failure
      // stops the delete, so nothing is left behind there; try again.
      await checkins?.forget();
      await friends.deleteMe();
      await uploads.forget(); // photos still waiting on this phone
      // A deliberate sign-out: also stops the tracker, which would otherwise keep uploading for a deleted account.
      await auth.signOut();
    } on AuthExpired {
      await auth.signOut(); // already gone
    } on AccountMissing {
      await uploads.forget();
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

  Widget _setting(
    IconData icon,
    String title,
    String value,
    Widget child, {
    Widget? preview,
  }) => MenuRow(
    icon: icon,
    title: title,
    value: value,
    preview: preview,
    onTap: () =>
        openSetting<void>(context, icon: icon, title: title, child: child),
  );

  /// "Chưa tải", "40%" while it downloads, "Đã lưu".
  String _offlineMap(OfflineMapState? st) => st == null
      ? ''
      : st.downloading
      ? '${((st.progress ?? 0) * 100).floor()}%'
      : st.saved == null
      ? s.offlineMapNone
      : s.offlineMapHave;

  String _mapStyle() {
    final id = ref.watch(mapStyleChoiceProvider).value;
    final saved = ref.watch(savedStylesProvider).value ?? const [];
    return saved.where((x) => x.id == id).firstOrNull?.name ??
        s.mapStyleDefault;
  }

  String _sounds() {
    final own = ref.watch(soundsProvider).value ?? const {};
    return own.isEmpty ? s.mapStyleDefault : s.soundsOwn(own.length);
  }

  String _reminder(Streak? streak) => streak == null
      ? ''
      : streak.remindHour == null
      ? s.reminderOff
      : '${streak.remindHour}:00';

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(friendsControllerProvider.select((s) => s.me));
    final language = ref.watch(languageProvider);
    final info = ref.watch(passwordInfoProvider);
    final password = info.value?.offered ?? true;
    final looks = ref.watch(looksProvider);
    final map = ref.watch(appConfigProvider).map != null;
    final styles = ref.watch(appConfigProvider).styles;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetHeader(
            icon: Icons.account_circle_rounded,
            title: me?.name ?? s.account,
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 6, 0, 24),
              children: [
                if (me != null || password) ...[
                  MenuPanel(
                    children: [
                      if (me != null)
                        MenuRow(
                          icon: Icons.backpack_rounded,
                          title: s.myBagAndAvatar,
                          onTap: () => BagEditor.open(context),
                        ),
                      if (password)
                        _setting(
                          Icons.key_rounded,
                          s.password,
                          switch (info.value?.has) {
                            null => '', // not known (yet)
                            true => s.passwordHave,
                            false => s.passwordNone,
                          },
                          const PasswordSetting(),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
                LookPreview(
                  onGallery: styles == null
                      ? null
                      : () =>
                            StyleGalleryScreen.open(context, Uri.parse(styles)),
                ),
                const SizedBox(height: 24),
                MenuPanel(
                  title: s.menuOnMap,
                  children: [
                    _setting(
                      Icons.emoji_nature_rounded,
                      s.characterTitle,
                      pickedName(
                        ref,
                        ImportKind.characters,
                        looks.ownCharacter?.id,
                        characterName(looks.character),
                      ),
                      const CharacterSetting(),
                      preview: const CharacterThumb(),
                    ),
                    if (looks.isFurr)
                      _setting(
                        Icons.checkroom_rounded,
                        s.outfitTitle,
                        outfitName(looks.outfit),
                        const OutfitSetting(),
                        preview: LookThumb(
                          child: Image.asset(looks.outfit.asset),
                        ),
                      ),
                    _setting(
                      Icons.pets_rounded,
                      s.trailStyleTitle,
                      pickedName(
                        ref,
                        ImportKind.prints,
                        looks.ownPrint?.id,
                        trailStyleName(looks.trail),
                      ),
                      const TrailStyleSetting(),
                      preview: const LookThumb(child: TrailPreview()),
                    ),
                    _setting(
                      Icons.place_rounded,
                      s.markersTitle,
                      looks.markers.isEmpty
                          ? s.mapStyleDefault
                          : s.markersOwn(looks.markers.length),
                      const MarkersSetting(),
                      preview: const MarkersThumb(),
                    ),
                    if (map) ...[
                      _setting(
                        Icons.location_city_rounded,
                        s.picturesTitle,
                        ref.watch(picturesPickNameProvider),
                        const MapPicturesSetting(),
                        preview: const MapPicturesThumb(),
                      ),
                      _setting(
                        Icons.map_rounded,
                        s.mapStyleTitle,
                        _mapStyle(),
                        const MapStyleSetting(),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 24),
                MenuPanel(
                  title: s.menuApp,
                  children: [
                    _setting(
                      Icons.palette_rounded,
                      s.coloursTitle,
                      pickedName(
                        ref,
                        ImportKind.colours,
                        ref.watch(coloursProvider),
                        s.mapStyleDefault,
                      ),
                      const ColoursSetting(),
                      preview: const ColoursThumb(),
                    ),
                    if (ref.watch(soundPlayerProvider).available)
                      _setting(
                        Icons.music_note_rounded,
                        s.soundsTitle,
                        _sounds(),
                        const SoundsSetting(),
                      ),
                    _setting(
                      Icons.style_rounded,
                      s.lookTitle,
                      '',
                      const WholeLookSetting(),
                    ),
                    const ResetLookRow(),
                  ],
                ),
                const SizedBox(height: 24),
                MenuPanel(
                  title: s.menuPhone,
                  children: [
                    if (map)
                      _setting(
                        Icons.download_for_offline_rounded,
                        s.offlineMapTitle,
                        _offlineMap(ref.watch(offlineMapProvider).value),
                        const OfflineMapSetting(),
                      ),
                    if (ref.watch(checkinRepositoryProvider) != null)
                      _setting(
                        Icons.notifications_rounded,
                        s.checkinReminder,
                        _reminder(ref.watch(checkinControllerProvider).streak),
                        const ReminderSetting(),
                      ),
                    _setting(
                      Icons.translate_rounded,
                      s.language,
                      language.followPhone
                          ? s.followPhone
                          : language.lang == AppLang.vi
                          ? s.langVi
                          : s.langEn,
                      const _LanguageSwitch(),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Pill(
                  label: s.signOutButton,
                  icon: Icons.logout_rounded,
                  onTap: () =>
                      ref.read(authControllerProvider.notifier).signOut(),
                ),
                const SizedBox(height: 24),
                if (me != null && me.owner)
                  Notice(s.ownerCantDelete)
                else if (me != null) ...[
                  Pill(
                    label: _busy ? s.deleting : s.deleteAccountButton,
                    icon: Icons.delete_outline_rounded,
                    style: PillStyle.danger,
                    onTap: _busy ? null : () => _delete(me.name),
                  ),
                  const SizedBox(height: 10),
                  Notice(s.deleteAccountNote),
                ],
                if (_err.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Notice(_err, error: true),
                  ),
              ],
            ),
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
    return Wrap(
      spacing: 6,
      runSpacing: 8,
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
    );
  }
}
