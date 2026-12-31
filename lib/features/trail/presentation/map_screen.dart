import 'dart:async';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/core/widgets/card_box.dart';
import 'package:findme/features/auth/presentation/account_sheet.dart';
import 'package:findme/features/bag/presentation/bag_sheet.dart';
import 'package:findme/features/calls/presentation/calls_controller.dart';
import 'package:findme/features/checkin/data/checkin_repository.dart';
import 'package:findme/features/checkin/presentation/checkin_button.dart';
import 'package:findme/features/checkin/presentation/checkin_controller.dart';
import 'package:findme/features/friends/presentation/friends_controller.dart';
import 'package:findme/features/friends/presentation/friends_sheet.dart';
import 'package:findme/features/notes/presentation/notes_controller.dart';
import 'package:findme/features/notes/presentation/notes_sheet.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/pins/presentation/add_pin_sheet.dart';
import 'package:findme/features/pins/presentation/friend_pins_controller.dart';
import 'package:findme/features/pins/presentation/pin_sheet.dart';
import 'package:findme/features/pins/presentation/pins_controller.dart';
import 'package:findme/features/pins/presentation/uploads_controller.dart';
import 'package:findme/features/plans/presentation/plan_stop_sheet.dart';
import 'package:findme/features/plans/presentation/plans_controller.dart';
import 'package:findme/features/push/data/push_service.dart';
import 'package:findme/features/push/domain/push_config.dart';
import 'package:findme/features/push/presentation/push_controller.dart';
import 'package:findme/features/replay/presentation/replay_bar.dart';
import 'package:findme/features/replay/presentation/replay_controller.dart';
import 'package:findme/features/shares/presentation/shares_sheet.dart';
import 'package:findme/features/stores/domain/map_store.dart';
import 'package:findme/features/stores/presentation/store_card.dart';
import 'package:findme/features/stores/presentation/store_screen.dart';
import 'package:findme/features/stores/presentation/stores_controller.dart';
import 'package:findme/features/together/presentation/together_controller.dart';
import 'package:findme/features/tracker/data/trip_channel.dart';
import 'package:findme/features/tracker/presentation/track_button.dart';
import 'package:findme/features/tracker/presentation/tracker_controller.dart';
import 'package:findme/features/tracker/presentation/tracker_sheet.dart';
import 'package:findme/features/tracker/presentation/trip_status.dart';
import 'package:findme/features/trail/domain/date_range.dart';
import 'package:findme/features/trail/presentation/furr_spot.dart';
import 'package:findme/features/trail/presentation/map_view.dart';
import 'package:findme/features/trail/presentation/top_bar.dart';
import 'package:findme/features/trail/presentation/trail_controller.dart';
import 'package:findme/features/trail/presentation/trail_sheet.dart';
import 'package:findme/features/trips/presentation/trips_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The signed-in screen: map, top bar (or the replay bar), trail sheet. Pauses polling in the background.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key, this.showTiles = true});

  final bool showTiles;

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  late final AppLifecycleListener _life;
  late final StreamSubscription<PushNote> _pushShown;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () {
        ref.read(trailControllerProvider.notifier).paused();
        ref.read(friendsControllerProvider.notifier).paused();
        ref.read(pinsControllerProvider.notifier).paused();
        ref.read(friendPinsControllerProvider.notifier).paused();
        ref.read(phoneSpotProvider.notifier).paused();
        // Leaving the app: what the tracker queued goes now (iOS may suspend it soon).
        unawaited(ref.read(trackerControllerProvider.notifier).flush());
      },
      onShow: () {
        ref.read(trailControllerProvider.notifier).resumed();
        ref.read(friendsControllerProvider.notifier).resumed();
        ref.read(pinsControllerProvider.notifier).resumed();
        ref.read(uploadsControllerProvider.notifier).resumed();
        ref.read(friendPinsControllerProvider.notifier).resumed();
        ref.read(phoneSpotProvider.notifier).resumed();
        ref.read(plansControllerProvider.notifier).resumed();
        ref.read(storesControllerProvider.notifier).resumed();
        unawaited(ref.read(checkinControllerProvider.notifier).refresh());
        // A trip ended elsewhere (the web, its timer) stops GPS here too.
        unawaited(ref.read(trackerControllerProvider.notifier).syncTrip());
      },
      // Location switched back on, or allowed in settings: GPS and live start again. Not onShow: the switch in the
      // phone's quick settings covers the app without hiding it.
      onResume: () =>
          unawaited(ref.read(trackerControllerProvider.notifier).recover()),
    );
    // The tracker may have resumed before the app counted as on the screen, where GPS can start with "While using".
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(trackerControllerProvider.notifier).recover());
      }
    });
    // A push that arrives while the app is open: the system shows nothing, so the map says it.
    _pushShown = ref.read(pushServiceProvider).foreground.listen(_pushArrived);
    // Opened by tapping a push before the map was up (the app was closed).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(pushControllerProvider) != null) _openPush();
    });
    // Opened by the Quick Settings tile's long-press: straight to the trip presets.
    unawaited(
      ref.read(tripChannelProvider).takePicker().then((open) {
        if (open && mounted) unawaited(TrackerSheet.open(context));
      }),
    );
  }

  @override
  void dispose() {
    _life.dispose();
    unawaited(_pushShown.cancel());
    _sheetExtent.dispose();
    _map.dispose();
    super.dispose();
  }

  /// A tapped push: its sheet (Chuyến đi for a trip that ended, Chia sẻ for an expired link, the chat for a note).
  void _openPush() {
    final n = ref.read(pushControllerProvider.notifier).take();
    if (n == null || !mounted) return;
    if (n.kind == PushKind.together) {
      unawaited(ref.read(togetherControllerProvider.notifier).refresh());
    }
    if (n.ring != null) return _ringing(n);
    final note = n.note;
    if (note != null) {
      final chat = ref.read(notesControllerProvider.notifier).received(note);
      return unawaited(NotesSheet.open(context, chat: chat));
    }
    _openSheetFor(n.kind);
  }

  void _openSheetFor(PushKind kind) => unawaited(switch (kind) {
    PushKind.trip => TripsSheet.open(
      context,
      ref.read(trailControllerProvider).range,
    ),
    PushKind.link => SharesSheet.open(context),
    // The evening reminder: the streak may have moved (a new day), and the button is right there.
    PushKind.checkin => ref.read(checkinControllerProvider.notifier).refresh(),
    PushKind.note => NotesSheet.open(context),
    // A friend's together ask (or their answer): 👥, where their card shows it.
    PushKind.together => FriendsSheet.open(context),
    PushKind.call => Future.value(), // rings on its own screen
  });

  /// Someone rings: on Android it rings already (the same ring counts once), on an iPhone this is the ring.
  void _ringing(PushNote n) =>
      ref.read(callsControllerProvider.notifier).incoming(n.ring!);

  void _pushArrived(PushNote n) {
    if (!mounted) return;
    if (n.ring != null) return _ringing(n);
    // Together: the cards should show the new ask or moment as soon as 👥 opens.
    if (n.kind == PushKind.together) {
      unawaited(ref.read(togetherControllerProvider.notifier).refresh());
    }
    // A viewer's note while the app is open: into its chat (an open chat shows it at once), and a nudge to reply.
    final note = n.note;
    if (note != null) {
      final chat = ref.read(notesControllerProvider.notifier).received(note);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            '${s.noteFrom(note.name, note.label)}: ${note.text}'
            '${note.hasSpot ? ' 📍' : ''}',
          ),
          action: SnackBarAction(
            label: note.room == null ? s.view : s.reply,
            onPressed: () => unawaited(NotesSheet.open(context, chat: chat)),
          ),
        ),
      );
      return;
    }
    final text = [n.title, n.body].whereType<String>().join(': ');
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(text.isEmpty ? s.newNotification : text),
        action: n.kind == PushKind.checkin
            ? SnackBarAction(
                label: s.checkIn,
                onPressed: () => unawaited(
                  ref.read(checkinControllerProvider.notifier).checkIn(),
                ),
              )
            : SnackBarAction(
                label: s.view,
                onPressed: () => _openSheetFor(n.kind),
              ),
      ),
    );
  }

  bool _adding = false;
  Spot? _spot; // where a new pin will go, while adding
  String? _openPinId;
  Spot? _planAt; // where a new plan stop goes
  final _map = MapController();
  String? _planStopId; // a plan flag tapped
  String? _storeId; // a store tapped

  /// The trail sheet's height (fraction of the screen): the round buttons ride just above it.
  /// Not setState: a drag changes it every frame, and only those buttons may follow.
  final _sheetExtent = ValueNotifier<double>(TrailSheet.initialExtent);

  void _closeSheets() => setState(() {
    _adding = false;
    _spot = null;
    _openPinId = null;
    _planAt = null;
    _planStopId = null;
    _storeId = null;
  });

  /// A new plan stop starts in the middle of the map; a tap on the map moves it.
  void _planHere() {
    final at = _map.camera.center;
    setState(() {
      _storeId = null;
      _planAt = (lat: at.latitude, lon: at.longitude);
    });
  }

  void _fly(double lon, double lat) =>
      ref.read(flyToProvider.notifier).go(lon, lat);

  void _replay() {
    final replay = ref.read(replayControllerProvider.notifier);
    if (ref.read(replayControllerProvider) != null) return replay.stop();
    final s = ref.read(trailControllerProvider);
    replay.start(
      s.track.points,
      others: [for (final f in ref.read(friendsOnMapProvider)) f.points],
      live: isLive(s.range, now: ref.read(nowProvider)()),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Watching keeps push registered while signed in; a tapped push opens its sheet.
    ref.listen(pushControllerProvider, (_, n) {
      if (n != null) _openPush();
    });
    // A check-in: today's first gets a cheer, a failure says why.
    ref.listen(checkinControllerProvider, (before, now) {
      final say = ScaffoldMessenger.maybeOf(context);
      if (now.justCounted && !(before?.justCounted ?? false)) {
        say?.showSnackBar(
          SnackBar(content: Text(s.checkinCounted(now.streak?.streak ?? 1))),
        );
        ref.read(checkinControllerProvider.notifier).seen();
      } else if (now.problem != null && before?.problem != now.problem) {
        say?.showSnackBar(
          SnackBar(content: Text(checkinProblem(now.problem!))),
        );
      } else if ((before?.busy ?? false) &&
          !now.busy &&
          now.problem == null &&
          !now.justCounted &&
          (now.streak?.today ?? false)) {
        say?.showSnackBar(SnackBar(content: Text(s.checkinAlready)));
      }
    });
    // The tile was long-pressed while the app runs.
    ref.listen(
      trackerControllerProvider.select((s) => s.picker),
      (_, _) => unawaited(TrackerSheet.open(context)),
    );
    final trail = ref.watch(trailControllerProvider);
    // Where Ferr stands: the phone's GPS, else your last saved point.
    final spot = ref.watch(furrSpotProvider);
    final last = spot?.point;
    // Only on or off: the frames of a replay are for the map's walker and the replay bar.
    final replaying = ref.watch(
      replayControllerProvider.select((r) => r != null),
    );
    final friends = ref.watch(friendsOnMapProvider);
    final incoming = ref.watch(
      friendsControllerProvider.select((s) => s.relations.incoming.length),
    );
    final uploads = ref.watch(uploadsControllerProvider);
    // Your pins, with the photos not on Look Back yet drawn from the phone; then friends' photos switched to
    // "Chia sẻ", for the friends shown on the map. Yours first, so a bubble you share opens as yours.
    final pins = [
      ...uploads.onto(ref.watch(pinsControllerProvider)),
      ...visibleFriendPins(
        ref.watch(friendPinsControllerProvider),
        ref.watch(friendsControllerProvider.select((s) => s.shown)),
      ),
    ];
    // A photo that arrives while its card is open: the card goes on with the pin on Look Back.
    final openId = uploads.landed[_openPinId] ?? _openPinId;
    final openPin = pins.where((p) => p.id == openId).firstOrNull;
    final plan = ref.watch(plansControllerProvider.select((p) => p.openPlan));
    final pinOwner = openPin?.sub == null
        ? null
        : ref
              .read(friendsControllerProvider)
              .relations
              .friends
              .where((f) => f.id == openPin!.sub)
              .firstOrNull
              ?.name;
    // Not in a replay: that is about the trail. A store no longer in the list closes its card.
    final stores = replaying
        ? const <MapStore>[]
        : ref.watch(storesControllerProvider);
    final store = stores.where((s) => s.id == _storeId).firstOrNull;
    final sheet = _adding
        ? AddPinSheet(
            stops: trail.track.stops,
            onSpot: (lat, lon) {
              setState(() => _spot = (lat: lat, lon: lon));
              ref.read(flyToProvider.notifier).go(lon, lat);
            },
            onAdded: () => setState(() {
              _adding = false;
              _spot = null;
            }),
            onClose: _closeSheets,
          )
        : _planAt != null
        ? PlanStopSheet.add(
            key: const ValueKey('add'), // kept while the spot moves
            at: _planAt!,
            stops: trail.track.stops,
            onClose: _closeSheets,
          )
        : _planStopId != null && plan != null
        ? PlanStopSheet.edit(
            key: ValueKey(_planStopId),
            planId: plan.id,
            stopId: _planStopId!,
            onClose: _closeSheets,
          )
        : store != null
        ? StoreCard(
            store: store,
            onOpen: () => unawaited(StoreScreen.open(context, store)),
            onClose: _closeSheets,
          )
        : openPin == null
        ? null
        : PinSheet(
            key: ValueKey(openPin.id),
            pin: openPin,
            by: pinOwner,
            onClose: _closeSheets,
          );
    return PopScope(
      canPop: sheet == null, // Android back closes the sheet, not the app
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeSheets();
      },
      child: Scaffold(
        body: LayoutBuilder(
          builder: (context, box) {
            final height = box.maxHeight;
            return Stack(
              children: [
                Positioned.fill(
                  child: MapView(
                    pins: pins,
                    onPin: (p) => setState(() {
                      _adding = false;
                      _spot = null;
                      _planAt = null;
                      _planStopId = null;
                      _storeId = null;
                      _openPinId = p.id;
                    }),
                    stores: stores,
                    onStore: (store) => setState(() {
                      _adding = false;
                      _spot = null;
                      _planAt = null;
                      _planStopId = null;
                      _openPinId = null;
                      _storeId = store.id;
                    }),
                    pickAt: _adding ? _spot : _planAt,
                    noteAt: switch (ref.watch(noteSpotProvider)) {
                      final n? => (at: n.at, who: n.who),
                      null => null,
                    },
                    onNoteAt: () => ref.read(noteSpotProvider.notifier).clear(),
                    plan: plan,
                    onPlanStop: replaying
                        ? null
                        : (stop) => setState(() {
                            _adding = false;
                            _spot = null;
                            _openPinId = null;
                            _planAt = null;
                            _storeId = null;
                            _planStopId = stop.id;
                          }),
                    controller: _map,
                    onPickAt: _planAt == null
                        ? null
                        : (lat, lon) =>
                              setState(() => _planAt = (lat: lat, lon: lon)),
                    myAvatar: ref.watch(
                      friendsControllerProvider.select((s) => s.me?.avatar),
                    ),
                    onFriend: (f) => openFriendBag(
                      context,
                      ref,
                      id: f.id,
                      name: f.name,
                      avatar: f.avatar,
                    ),
                    points: trail.track.points,
                    stops: trail.track.stops,
                    last: last,
                    lastIsNow: spot?.now ?? false,
                    friends: friends,
                    showTiles: widget.showTiles,
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: replaying
                        ? const ReplayBar()
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TopBar(
                                incomingCount: incoming,
                                onShare: () => SharesSheet.open(context),
                                onFriends: () => FriendsSheet.open(context),
                                onAccount: () => AccountSheet.open(context),
                              ),
                              // The running trip's speed and distance; clear of the 🧳 column on a short phone.
                              if (sheet == null)
                                const Padding(
                                  padding: EdgeInsets.fromLTRB(0, 10, 72, 0),
                                  child: TripStatus(),
                                ),
                            ],
                          ),
                  ),
                ),
                if (!replaying && sheet == null)
                  _AboveSheet(
                    extent: _sheetExtent,
                    height: height,
                    right: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const TrackButton(),
                        const SizedBox(height: 12),
                        if (ref.watch(checkinRepositoryProvider) != null) ...[
                          const CheckinButton(),
                          const SizedBox(height: 12),
                        ],
                        _CameraButton(
                          onTap: () => setState(() {
                            _openPinId = null;
                            _planAt = null;
                            _planStopId = null;
                            _storeId = null;
                            _adding = true;
                          }),
                        ),
                      ],
                    ),
                  ),
                // On the left: a new plan stop, and to where Ferr stands, like the top bar's chip.
                if (!replaying && sheet == null)
                  _AboveSheet(
                    extent: _sheetExtent,
                    height: height,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        _RoundButton(
                          label: s.addToPlan,
                          icon: Icons.flag_rounded,
                          onTap: _planHere,
                        ),
                        if (last != null)
                          _RoundButton(
                            label: spot?.now ?? false
                                ? s.toYourLocation
                                : s.toYourLastPoint,
                            icon: Icons.my_location_rounded,
                            onTap: () => _fly(last.lon, last.lat),
                          ),
                      ],
                    ),
                  ),
                NotificationListener<DraggableScrollableNotification>(
                  onNotification: (n) {
                    _sheetExtent.value = n.extent;
                    return false;
                  },
                  child: TrailSheet(
                    track: trail.track,
                    oneDay: isOneDay(trail.range),
                    replaying: replaying,
                    onReplay: _replay,
                    onSelect: (lon, lat) =>
                        ref.read(flyToProvider.notifier).go(lon, lat),
                  ),
                ),
                if (sheet != null)
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 0,
                    child: SafeArea(
                      top: false,
                      minimum: const EdgeInsets.only(bottom: 14),
                      child: sheet,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Buttons riding just above the trail sheet; they alone follow [extent], its height as a fraction of [height].
class _AboveSheet extends StatelessWidget {
  const _AboveSheet({
    required this.extent,
    required this.height,
    required this.child,
    this.right,
  });

  final ValueNotifier<double> extent;
  final double height;
  final double? right;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: extent,
    child: child,
    builder: (context, extent, child) => Positioned(
      left: 12,
      right: right,
      bottom: extent * height + 12,
      // Hidden once the sheet is dragged high, so they never sit on the top bar.
      child: IgnorePointer(
        ignoring: extent > 0.4,
        child: AnimatedOpacity(
          opacity: extent > 0.4 ? 0 : 1,
          duration: const Duration(milliseconds: 150),
          child: child,
        ),
      ),
    ),
  );
}

/// A round map button with an [icon], on the left: ⚑ adds a plan stop, the crosshair goes to where Ferr stands.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [softShadow],
      ),
      child: Material(
        color: Palette.tile,
        shape: CircleBorder(side: softOutline),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 56,
            child: Icon(icon, color: Palette.gold, size: 26),
          ),
        ),
      ),
    ),
  );
}

/// 📷 Chụp ảnh ở đây: opens the add-a-photo sheet.
class _CameraButton extends StatelessWidget {
  const _CameraButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: s.takePhotoHere,
    excludeSemantics: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [softShadow],
      ),
      child: Material(
        color: Palette.tile,
        shape: CircleBorder(side: softOutline),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const SizedBox.square(
            dimension: 56,
            child: Center(child: Text('📷', style: TextStyle(fontSize: 24))),
          ),
        ),
      ),
    ),
  );
}
