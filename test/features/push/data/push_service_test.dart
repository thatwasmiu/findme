import 'package:findme/features/push/data/push_service.dart';
import 'package:findme/features/push/domain/push_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cfg = PushConfig(
    projectId: 'p',
    senderId: '1',
    appId: '1:1:android:a',
    apiKey: 'k',
  );

  // Regression: the map listened to tokenRefresh at sign-in, before start() made the Firebase app, and
  // FirebaseMessaging.instance threw "[core/no-app] No Firebase App '[DEFAULT]' has been created".
  test('before start nothing touches Firebase: streams can be listened to, token is null, forget is a no-op', () async {
    final push = FirebasePushService(cfg);
    final subs = [
      push.tokenRefresh.listen((_) {}),
      push.taps.listen((_) {}),
      push.foreground.listen((_) {}),
    ];
    expect(await push.token(), isNull);
    await push.forget();
    for (final s in subs) {
      await s.cancel();
    }
  });
}
