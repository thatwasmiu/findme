import 'dart:async';

import 'package:findme/features/push/data/push_repository.dart';
import 'package:findme/features/push/data/push_service.dart';
import 'package:findme/features/push/domain/push_config.dart';
import 'package:mocktail/mocktail.dart';

class MockPushRepo extends Mock implements PushRepository;

/// A phone's push side in memory: [granted] answers the permission prompt, [current] is the token.
class FakePushService implements PushService {
  FakePushService({this.granted = true, this.current = 'token-1'});

  bool granted;
  String? current;
  Completer<String?>? slowToken;
  Completer<void>? slowForget;
  int starts = 0;
  int forgets = 0;
  final refresh = StreamController<String>.broadcast();
  final tapped = StreamController<PushNote>.broadcast();
  final shown = StreamController<PushNote>.broadcast();

  @override
  Future<bool> start() async {
    starts++;
    return granted;
  }

  @override
  Future<String?> token() => slowToken?.future ?? Future.value(current);
  @override
  Stream<String> get tokenRefresh => refresh.stream;
  @override
  Stream<PushNote> get taps => tapped.stream;
  @override
  Stream<PushNote> get foreground => shown.stream;
  @override
  Future<void> forget() async {
    forgets++;
    await slowForget?.future;
  }
}
