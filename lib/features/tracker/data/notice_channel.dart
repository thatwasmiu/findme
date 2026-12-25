import 'package:findme/core/crash/quiet_failures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A notification the app shows itself, for something that happened while nobody was looking (Android
/// `TripBridge.kt`, iOS `AppDelegate.swift`). Never asks for the permission: without it nothing shows.
class NoticeChannel {
  Future<void> show(String title, String body) async {
    final ch = MethodChannel(
      defaultTargetPlatform == TargetPlatform.iOS
          ? 'findme/tracker'
          : 'findme/trip',
    );
    try {
      await ch.invokeMethod<void>('notice', {'title': title, 'body': body});
    } on Object catch (e, st) {
      reportQuiet('notice: not shown', e, st);
    }
  }
}

final noticeChannelProvider = Provider<NoticeChannel>((_) => NoticeChannel());
