import 'dart:async';

import 'package:findme/features/looks/domain/looks.dart';
import 'package:findme/features/widget/domain/trail_widget.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences keys: the enum's name; absent = plain Furr, paw prints.
const furrOutfitKey = 'findme.furrOutfit';
const trailStyleKey = 'findme.trailStyle';

/// The looks saved on this phone; plain Furr and paw prints for anything missing or unknown (an older app after a
/// newer one). [fresh]: read them from the phone again, for the home screen widget, which can be drawn by a part of
/// the app that started before the last pick.
Future<Looks> savedLooks({bool fresh = false}) async {
  try {
    final p = await SharedPreferences.getInstance();
    if (fresh) await p.reload();
    return (
      outfit:
          FurrOutfit.values.asNameMap()[p.getString(furrOutfitKey)] ??
          plainLooks.outfit,
      trail:
          TrailStyle.values.asNameMap()[p.getString(trailStyleKey)] ??
          plainLooks.trail,
    );
  } on Object {
    return plainLooks; // unreadable
  }
}

/// Furr's outfit and the trail's style, picked in 👤. They stay on this phone (nothing is sent, nobody else sees
/// them) and, like the map style, they outlive a sign-out.
class LooksController extends Notifier<Looks> {
  bool _picked = false;

  @override
  Looks build() {
    unawaited(_load());
    return plainLooks;
  }

  /// `main` has already opened the settings for the language, so this lands before the first frame.
  Future<void> _load() async {
    final saved = await savedLooks();
    if (ref.mounted && !_picked) state = saved;
  }

  Future<void> wear(FurrOutfit outfit) =>
      _pick((outfit: outfit, trail: state.trail), furrOutfitKey, outfit.name);

  Future<void> draw(TrailStyle trail) =>
      _pick((outfit: state.outfit, trail: trail), trailStyleKey, trail.name);

  Future<void> _pick(Looks looks, String key, String name) async {
    final widget = ref.read(trailWidgetProvider);
    _picked = true;
    state = looks;
    try {
      await (await SharedPreferences.getInstance()).setString(key, name);
    } on Object {
      return; // not saved: shown until the app closes
    }
    await widget.refresh();
  }
}

final looksProvider = NotifierProvider<LooksController, Looks>(
  LooksController.new,
);
