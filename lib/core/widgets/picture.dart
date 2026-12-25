import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:findme/core/crash/quiet_failures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Pictures from the server (avatars, pin photos, bag items) kept on the phone, so opening the app again shows
/// them at once instead of downloading every one again. Their addresses never change for a new picture (a new
/// avatar or photo gets a new id), so a kept copy is never out of date.
final _pictures = CacheManager(
  Config(
    'findmePictures',
    stalePeriod: const Duration(days: 30),
    maxNrOfCacheObjects: 600,
  ),
);

/// The phone's picture store; null in tests (no plugins there): pictures then load as before, straight from the
/// network, and nothing is kept.
final pictureCacheProvider = Provider<BaseCacheManager?>(
  (ref) => Platform.environment.containsKey('FLUTTER_TEST') ? null : _pictures,
);

/// Forgets every kept picture: the next person signing in on this phone must not find the last one's photos.
Future<void> forgetPictures(BaseCacheManager? cache) async {
  if (cache == null) return;
  try {
    await cache.emptyCache();
  } on Object catch (e, st) {
    reportQuiet('pictures: cache not emptied', e, st);
  }
}

/// A server picture, from the phone when it has it. [placeholder] shows until it is ready (and on failure, unless
/// [error] is set). [decodeWidth] (logical px) decodes it no bigger than it is shown, which keeps memory down for a
/// 400 px thumbnail in a 44 px circle.
class Picture extends ConsumerWidget {
  const Picture(
    this.url, {
    super.key,
    this.headers,
    this.fit = BoxFit.cover,
    this.height,
    this.decodeWidth,
    this.placeholder = const SizedBox(),
    this.error,
  });

  final String url;
  final Map<String, String>? headers;
  final BoxFit fit;
  final double? height;
  final double? decodeWidth;
  final Widget placeholder;
  final Widget? error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cache = ref.watch(pictureCacheProvider);
    final failed = error ?? placeholder;
    final px = decodeWidth == null
        ? null
        : (decodeWidth! * MediaQuery.devicePixelRatioOf(context)).round();
    if (cache == null) {
      return Image.network(
        url,
        headers: headers,
        fit: fit,
        height: height,
        cacheWidth: px,
        frameBuilder: (_, child, frame, sync) =>
            frame == null && !sync ? placeholder : child,
        errorBuilder: (_, _, _) => failed,
      );
    }
    return CachedNetworkImage(
      imageUrl: url,
      httpHeaders: headers,
      cacheManager: cache,
      fit: fit,
      height: height,
      memCacheWidth: px,
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => failed,
    );
  }
}

/// Clears kept pictures without waiting.
void forgetPicturesSoon(BaseCacheManager? cache) =>
    unawaited(forgetPictures(cache));
