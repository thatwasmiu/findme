import 'package:findme/features/trips/domain/trip.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'friend_models.freezed.dart';
part 'friend_models.g.dart';

Object? _historyDays(Map<dynamic, dynamic> json, String _) =>
    (json['limits'] as Map<String, dynamic>?)?['historyDays'];

/// What one person lets one friend see (travel-heatmap step 3). Absent = live on, everything else off.
class FriendSetup {
  const FriendSetup({
    required this.live,
    required this.trips,
    required this.pins,
    required this.bag,
  });

  factory FriendSetup.fromJson(Object? j) {
    final m = j is Map ? j : const <String, Object?>{};
    return FriendSetup(
      live: m['live'] != false,
      trips: [
        for (final t in (m['trips'] as List<dynamic>?) ?? const []) t as String,
      ],
      pins: m['pins'] == true,
      bag: m['bag'] == true,
    );
  }

  static const none = FriendSetup(
    live: true,
    trips: [],
    pins: false,
    bag: false,
  );

  final bool live;
  final List<String> trips;
  final bool pins;
  final bool bag;
}

/// A friend's setup for you, with their trips' names.
class FriendGives {
  const FriendGives({
    required this.live,
    required this.trips,
    required this.pins,
    required this.bag,
  });

  factory FriendGives.fromJson(Object? j) {
    final m = j is Map ? j : const <String, Object?>{};
    return FriendGives(
      live: m['live'] != false,
      trips: [
        for (final t in (m['trips'] as List<dynamic>?) ?? const [])
          TripView.fromJson(Map<String, dynamic>.from(t as Map)),
      ],
      pins: m['pins'] == true,
      bag: m['bag'] == true,
    );
  }

  static const none = FriendGives(
    live: true,
    trips: [],
    pins: false,
    bag: false,
  );

  final bool live;
  final List<TripView> trips;
  final bool pins;
  final bool bag;
}

@freezed
abstract class Me with _$Me {
  const factory Me({
    required String name,
    required String friendCode,

    /// Look Back media id of your avatar, when you set one.
    String? avatar,

    /// The original (legacy) account, which cannot be deleted.
    @Default(false) bool owner,

    /// The plan's history limit in days (GET /me `limits.historyDays`); null = no limit.
    @JsonKey(readValue: _historyDays) int? historyDays,

    /// The server can set up voice calls (guide 29).
    @Default(false) bool calls,
  }) = _Me;
  factory Me.fromJson(Map<String, dynamic> json) => _$MeFromJson(json);
}

@freezed
abstract class Friend with _$Friend {
  const factory Friend({
    required String id,
    required String name,
    required String since,
    String? lastTs,
    String? avatar,

    /// What this friend lets you see (their trips with names).
    @JsonKey(fromJson: FriendGives.fromJson, includeToJson: false)
    @Default(FriendGives.none)
    FriendGives gives,

    /// What you let this friend see.
    @JsonKey(fromJson: FriendSetup.fromJson, includeToJson: false)
    @Default(FriendSetup.none)
    FriendSetup mine,
  }) = _Friend;
  factory Friend.fromJson(Map<String, dynamic> json) => _$FriendFromJson(json);
}

/// A friend request, in or out.
@freezed
abstract class Pending with _$Pending {
  const factory Pending({
    required String id,
    required String name,
    required String at,
  }) = _Pending;
  factory Pending.fromJson(Map<String, dynamic> json) =>
      _$PendingFromJson(json);
}

@freezed
abstract class Relations with _$Relations {
  const factory Relations({
    @Default(<Friend>[]) List<Friend> friends,
    @Default(<Pending>[]) List<Pending> incoming,
    @Default(<Pending>[]) List<Pending> outgoing,
  }) = _Relations;
  factory Relations.fromJson(Map<String, dynamic> json) =>
      _$RelationsFromJson(json);

  static const empty = Relations();
}
