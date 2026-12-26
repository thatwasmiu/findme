import 'package:findme/core/storage/prefs.dart';
import 'package:findme/features/auth/data/auth_repository.dart';
import 'package:findme/features/auth/presentation/auth_controller.dart';
import 'package:findme/features/pins/data/upload_channel.dart';
import 'package:findme/features/pins/presentation/uploads_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

/// Photos sent without any screen: Android's `UploadWorker` runs the Dart entrypoint `photoUploads` (in `main.dart`)
/// when there is a connection, photos wait and the app is not running. Says `settled` when it is done, and Android
/// ends this engine.
Future<ProviderContainer> sendPhotosHeadless(List<Override> overrides) async {
  final c = ProviderContainer(
    overrides: [
      ...overrides,
      // The stored session is enough here; the sign-in screens' controller also finishes sign-outs and claims phones.
      signedInProvider.overrideWithValue(true),
      uploadsControllerProvider.overrideWith(
        () => UploadsController(headless: true),
      ),
    ],
  );
  final signedIn =
      !await c.read(prefsProvider).leaving() &&
      await c.read(authRepositoryProvider).account() != null;
  if (signedIn) {
    c.listen(uploadsControllerProvider, (_, _) {});
  } else {
    await c.read(uploadChannelProvider).settled(left: false);
  }
  return c;
}
