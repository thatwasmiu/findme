import 'dart:io';

import 'package:findme/core/l10n/l10n.dart';
import 'package:findme/core/theme/palette.dart';
import 'package:findme/features/pins/domain/pin.dart';
import 'package:findme/features/pins/presentation/uploads_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A photo still on this phone, under a sign of where it stands: a ring filling up, a cloud waiting for a connection,
/// or a ! when Look Back refused it.
class LocalPicture extends StatelessWidget {
  const LocalPicture(this.photo, {required this.decodeWidth, super.key});

  final LocalPhoto photo;

  /// Logical px: a camera photo is far bigger than any place it is shown in.
  final double decodeWidth;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Image.file(
        File(photo.path),
        fit: BoxFit.cover,
        cacheWidth: (decodeWidth * MediaQuery.devicePixelRatioOf(context))
            .round(),
        errorBuilder: (_, _, _) => const SizedBox(),
      ),
      const ColoredBox(color: Color(0x55000000)),
      Center(child: UploadSign(photo.state)),
    ],
  );
}

class UploadSign extends ConsumerWidget {
  const UploadSign(this.state, {super.key});

  final LocalState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (state) {
    LocalState.sending => Semantics(
      label: s.uploading,
      child: SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(
          value: ref.watch(uploadProgressProvider),
          strokeWidth: 3,
          color: Palette.gold,
          backgroundColor: const Color(0x88FFFFFF),
        ),
      ),
    ),
    LocalState.waiting => const Icon(
      Icons.cloud_upload_outlined,
      color: Colors.white,
      size: 22,
    ),
    LocalState.refused => const Icon(
      Icons.error_rounded,
      color: Colors.white,
      size: 24,
    ),
  };
}
