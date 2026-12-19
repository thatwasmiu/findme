import 'dart:convert';

import 'package:findme/features/plans/domain/plan.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What this phone keeps of your plans, so the map shows them at once and edits made offline are not lost.
/// `dirty`: plans changed here and not yet on the server; `deleted`: plans deleted here, not yet on the server;
/// `open`: the plan shown on the map.
typedef PlanCache = ({
  List<Plan> plans,
  Set<String> dirty,
  Set<String> deleted,
  String? open,
});

/// Plans kept on the phone for one account (`who`, the token's `sub`); another account reads null.
abstract interface class PlanStore {
  Future<PlanCache?> read(String who);
  Future<void> write(String who, PlanCache cache);

  /// Forget it (another account may sign in next).
  Future<void> clear();
}

class SharedPlanStore implements PlanStore {
  static const _key = 'findme.plans';

  Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  @override
  Future<PlanCache?> read(String who) async {
    try {
      final raw = (await _p).getString(_key);
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (j['who'] != who) return null;
      return (
        plans: [
          for (final p in j['plans'] as List<dynamic>)
            Plan.fromJson(p as Map<String, dynamic>),
        ],
        dirty: {...(j['dirty'] as List<dynamic>).cast<String>()},
        deleted: {...(j['deleted'] as List<dynamic>).cast<String>()},
        open: j['open'] as String?,
      );
    } on Object {
      return null; // a bad value reads as nothing kept
    }
  }

  @override
  Future<void> write(String who, PlanCache c) async {
    await (await _p).setString(
      _key,
      jsonEncode({
        'who': who,
        'plans': [for (final p in c.plans) p.toJson()],
        'dirty': [...c.dirty],
        'deleted': [...c.deleted],
        'open': c.open,
      }),
    );
  }

  @override
  Future<void> clear() async {
    await (await _p).remove(_key);
  }
}

final planStoreProvider = Provider<PlanStore>((_) => SharedPlanStore());
