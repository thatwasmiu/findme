import 'dart:async';

import 'package:findme/core/config/app_config.dart';
import 'package:findme/core/config/version.dart';
import 'package:findme/core/debug/debug_log.dart';
import 'package:findme/core/perf/lag_check.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/tracker/data/charging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String _hms(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:'
    '${t.second.toString().padLeft(2, '0')}';

const _mono = TextStyle(fontFamily: 'monospace', fontSize: 12);

final _light = ThemeData.light();

/// Dev builds: a draggable 🐞 over every screen; a tap opens the console. A red dot: errors were logged.
class DebugOverlay extends StatefulWidget {
  const DebugOverlay({required this.navigator, required this.child, super.key});

  /// The app's navigator: the overlay sits above it, so the sheet is opened through it.
  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  @override
  State<DebugOverlay> createState() => _DebugOverlayState();
}

class _DebugOverlayState extends State<DebugOverlay> {
  Offset? _at;
  bool _shown = false; // the 🐞 stays above the sheet: a second tap closes it instead of stacking another

  Future<void> _toggle() async {
    final nav = widget.navigator.currentState;
    if (nav == null) return;
    if (_shown) {
      nav.pop();
      return;
    }
    _shown = true;
    await showModalBottomSheet<void>(
      context: nav.context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white, // the app's sheets are 95% white; logs need a solid background
      // The app's theme is dark, with light text: the white console keeps
      // Flutter's light theme, so its words stay dark and readable.
      builder: (_) => Theme(
        data: _light,
        child: DefaultTextStyle(
          style: _light.textTheme.bodyMedium!,
          child: const FractionallySizedBox(
            heightFactor: 0.85,
            child: DebugSheet(),
          ),
        ),
      ),
    );
    _shown = false;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final at = _at ?? Offset(size.width - 64, size.height * 0.6);
    return Stack(
      children: [
        widget.child,
        Positioned(
          left: at.dx,
          top: at.dy,
          child: GestureDetector(
            onPanUpdate: (d) => setState(() {
              final p = at + d.delta;
              _at = Offset(
                p.dx.clamp(0, size.width - 48),
                p.dy.clamp(0, size.height - 48),
              );
            }),
            child: Material(
              color: Colors.black.withValues(alpha: 0.55),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => unawaited(_toggle()),
                child: Semantics(
                  label: 'Debug console',
                  button: true,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: ListenableBuilder(
                      listenable: DebugLog.instance,
                      builder: (_, _) => Badge(
                        isLabelVisible: DebugLog.instance.errors.isNotEmpty,
                        smallSize: 10,
                        child: const Center(
                          child: Text('🐞', style: TextStyle(fontSize: 22)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The console: HTTP calls, errors, and where this build points. Dev tool, so English.
class DebugSheet extends ConsumerWidget {
  const DebugSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = DebugLog.instance;
    return ListenableBuilder(
      listenable: log,
      builder: (context, _) => DefaultTabController(
        length: 6,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TabBar(
                    isScrollable: true, // six tabs do not fit a phone
                    tabs: [
                      Tab(text: 'HTTP (${log.http.length})'),
                      Tab(text: 'Errors (${log.errors.length})'),
                      Tab(text: 'MQTT (${log.live.length})'),
                      Tab(text: 'GPS (${log.fixes.length})'),
                      Tab(text: 'Lag (${log.lag.length})'),
                      const Tab(text: 'Env'),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: log.clear,
                ),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _list(log.http.map(_httpRow).toList(), 'No calls yet'),
                  _list(log.errors.map(_errorRow).toList(), 'No errors'),
                  _list(
                    log.live.map(_mqttRow).toList(),
                    'Nothing yet (live starts with the tracker)',
                  ),
                  _list(
                    log.fixes.map(_fixRow).toList(),
                    'No fixes yet (GPS starts with the tracker)',
                  ),
                  Column(
                    children: [
                      const _PhoneNow(),
                      const Divider(height: 1),
                      Expanded(
                        child: _list(
                          log.lag.map(_lagRow).toList(),
                          'No lag seen yet. Use the app, then look here.',
                        ),
                      ),
                    ],
                  ),
                  const _Env(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _list(List<Widget> rows, String empty) => rows.isEmpty
      ? Center(child: Text(empty))
      : ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          itemCount: rows.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (_, i) => rows[i],
        );

  /// One call; a tap opens the full URL and both bodies (copyable).
  static Widget _httpRow(HttpEntry e) {
    final color = e.failed ? Colors.red.shade700 : null;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      shape: const Border(),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_hms(e.at)}  ${e.status ?? '—'}  ${e.ms} ms',
            style: _mono.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
          Text('${e.method} ${e.what}', style: _mono),
          if (e.error != null)
            Text(e.error!, style: _mono.copyWith(color: color)),
        ],
      ),
      children: [
        if (e.url != null) _block('URL', e.url!),
        _block('Request', e.request ?? '(no body)'),
        _block('Response', e.response ?? '(no body)'),
      ],
    );
  }

  static Widget _block(String label, String text) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _mono.copyWith(fontWeight: FontWeight.w700)),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.all(8),
          color: const Color(0xFFF3F3F6),
          child: SelectableText(text, style: _mono.copyWith(fontSize: 11)),
        ),
      ],
    ),
  );

  static Widget _mqttRow(MqttEntry e) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(
      '${_hms(e.at)}  ${e.what}',
      style: _mono.copyWith(color: e.failed ? Colors.red.shade700 : null),
    ),
  );

  /// Red: too rough for the server to keep as a new place, or GPS stopped.
  static Widget _fixRow(FixEntry e) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(
      '${_hms(e.at)}  ${e.what}',
      style: _mono.copyWith(color: e.rough ? Colors.red.shade700 : null),
    ),
  );

  /// Red: the app was too slow, ours to fix. Orange: the phone was. Purple: either, see [LagCause.drawing].
  static Widget _lagRow(LagEntry e) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_hms(e.at)}  ${switch (e.cause) {
            LagCause.app => 'APP is slow',
            LagCause.phone => 'PHONE is slow',
            LagCause.drawing => 'DRAWING is slow: app, or weak graphics',
          }}',
          style: _mono.copyWith(
            color: switch (e.cause) {
              LagCause.app => Colors.red.shade700,
              LagCause.phone => Colors.orange.shade900,
              LagCause.drawing => Colors.purple.shade700,
            },
            fontWeight: FontWeight.w700,
          ),
        ),
        SelectableText(e.what, style: _mono),
      ],
    ),
  );

  static Widget _errorRow(ErrorEntry e) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_hms(e.at)}  ${e.type}',
          style: _mono.copyWith(
            color: Colors.red.shade700,
            fontWeight: FontWeight.w700,
          ),
        ),
        SelectableText(e.message, style: _mono),
      ],
    ),
  );
}

/// Lag's top line: how fast the phone is now, and whether it saves power (which slows it down).
class _PhoneNow extends ConsumerStatefulWidget {
  const _PhoneNow();

  @override
  ConsumerState<_PhoneNow> createState() => _PhoneNowState();
}

class _PhoneNowState extends ConsumerState<_PhoneNow> {
  late Future<(double, bool)> _now = _measure();

  Future<(double, bool)> _measure() async => (
    await phoneSpeed(),
    await ref.read(powerSavingProvider)().catchError((_) => false),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
    child: Row(
      children: [
        Expanded(
          child: FutureBuilder(
            future: _now,
            builder: (_, got) => Text(
              [
                switch (got.data) {
                  null => 'Phone speed now: …',
                  (final speed, final saving) =>
                    'Phone speed now: ${(speed * 100).round()}%'
                        '${saving ? ' · battery saver is ON' : ''}',
                },
                '100% = an ordinary phone. Low = weak, hot or busy phone.',
                if (kDebugMode)
                  'Debug build: the app itself runs slower than a real one.',
              ].join('\n'),
              style: _mono,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Measure again',
          icon: const Icon(Icons.refresh),
          onPressed: () => setState(() => _now = _measure()),
        ),
      ],
    ),
  );
}

class _Env extends ConsumerWidget {
  const _Env();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cfg = ref.watch(appConfigProvider);
    final phase = ref.watch(authControllerProvider);
    final session = ref.watch(_sessionExpiry);
    final rows = <(String, String)>[
      ('Flavor', appFlavor ?? '(none)'),
      ('Version', appVersion),
      ('API', cfg.api),
      ('Sign-in', cfg.firebaseAuthKey == null ? cfg.cognitoHost : 'Firebase'),
      ('Web', cfg.web),
      ('MQTT', cfg.mqttUrl ?? '(off)'),
      ('Auth', phase.name),
      (
        'Token expires',
        session.when(
          data: (t) => t == null ? '(no session)' : _hms(t),
          loading: () => '…',
          error: (_, _) => '(unreadable)',
        ),
      ),
    ];
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final (k, v) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 110, child: Text(k, style: _mono)),
                Expanded(child: SelectableText(v, style: _mono)),
              ],
            ),
          ),
      ],
    );
  }
}

/// When the stored access token runs out (the time only, never the token).
final FutureProvider<DateTime?> _sessionExpiry =
    FutureProvider.autoDispose<DateTime?>((ref) async {
      ref.watch(authControllerProvider);
      final s = await ref.watch(sessionStoreProvider).load();
      return s == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(s.expiresAt);
    });
