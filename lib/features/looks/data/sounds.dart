import 'dart:async';
import 'dart:io';

import 'package:findme/core/crash/quiet_failures.dart';
import 'package:findme/features/looks/data/import_store.dart';
import 'package:findme/features/looks/domain/looks.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What can have a sound of your own (👤 Âm thanh): a friend nearby, someone calling. Android only, like both of them.
///
/// The names are saved on the phone, and Android knows them too (`SoundBridge.kt`): never rename one, only add.
enum OwnSound { nearby, call }

/// SharedPreferences key: the imported sound's id; absent = the phone's own sound.
String soundKey(OwnSound which) => 'findme.sound.${which.name}';

/// The largest sound file, a song of about five minutes.
const int maxSoundBytes = 6 * 1024 * 1024;

/// Whether the file starts like a sound file: MP3, AAC, OGG, WAV, FLAC or M4A. Android still has to play it.
bool looksLikeSound(Uint8List b) {
  bool at(int i, String word) =>
      b.length >= i + word.length &&
      String.fromCharCodes(b.sublist(i, i + word.length)) == word;
  return at(0, 'ID3') ||
      at(0, 'OggS') ||
      at(0, 'fLaC') ||
      (at(0, 'RIFF') && at(8, 'WAVE')) ||
      at(4, 'ftyp') ||
      (b.length > 2 && b[0] == 0xFF && (b[1] & 0xE0) == 0xE0);
}

/// Android's side: `SoundBridge.kt`. Swapped in tests.
class SoundPlayer {
  static const _ch = MethodChannel('findme/sounds');

  bool get available => defaultTargetPlatform == TargetPlatform.android;

  /// This phone can play the file.
  Future<bool> check(String path) async =>
      await _ch.invokeMethod<bool>('check', path) ?? false;

  /// Plays the first seconds of it, once.
  Future<void> play(String path) async {
    try {
      await _ch.invokeMethod<bool>('play', path);
    } on Object catch (e, st) {
      reportQuiet('looks: sound not played', e, st);
    }
  }

  Future<void> stop() async {
    try {
      await _ch.invokeMethod<void>('stop');
    } on Object {
      // nothing was playing
    }
  }
}

final soundPlayerProvider = Provider<SoundPlayer>((_) => SoundPlayer());

/// The imported sounds picked, by what they are for; the others are the phone's own. Android looks for the picked file
/// at a place of its own (`<looks>/sound-<name>`), because a call can ring before Dart runs.
class SoundsChoice extends AsyncNotifier<Map<OwnSound, Imported>> {
  ImportStore get _files => ref.read(importStoreProvider);

  @override
  Future<Map<OwnSound, Imported>> build() async {
    final out = <OwnSound, Imported>{};
    try {
      final p = await SharedPreferences.getInstance();
      for (final which in OwnSound.values) {
        final own = await _files.find(
          ImportKind.sounds,
          p.getString(soundKey(which)),
        );
        if (own != null) out[which] = own;
      }
    } on Object {
      // unreadable: the phone's own
    }
    return out;
  }

  /// [id] null = the phone's own sound.
  Future<void> pick(OwnSound which, String? id) async {
    final now = {...await future};
    final own = await _files.find(ImportKind.sounds, id);
    if (id != null && own == null) return;
    final live = File(await _files.livePath('sound-${which.name}'));
    if (own == null) {
      now.remove(which);
      if (live.existsSync()) await live.delete();
    } else {
      now[which] = own;
      await File(own.path).copy(live.path);
    }
    state = AsyncData(now);
    final p = await SharedPreferences.getInstance();
    if (own == null) {
      await p.remove(soundKey(which));
    } else {
      await p.setString(soundKey(which), own.id);
    }
  }

  /// Checks and saves a sound file; answers its id. Throws [ImportError].
  Future<String> add(String name, Uint8List bytes) async {
    if (bytes.length > maxSoundBytes) {
      throw const ImportError(ImportProblem.tooBig);
    }
    if (!looksLikeSound(bytes)) {
      throw const ImportError(ImportProblem.notASound);
    }
    final own = await _files.install(
      ImportKind.sounds,
      name,
      source: bytes,
      checked: bytes,
    );
    var plays = false;
    try {
      plays = await ref.read(soundPlayerProvider).check(own.path);
    } finally {
      if (!plays) await _files.delete(ImportKind.sounds, own.id);
    }
    if (!plays) throw const ImportError(ImportProblem.notASound);
    ref.invalidate(savedImportsProvider(ImportKind.sounds));
    return own.id;
  }

  Future<void> delete(String id) async {
    for (final e in (await future).entries.toList()) {
      if (e.value.id == id) await pick(e.key, null);
    }
    await _files.delete(ImportKind.sounds, id);
    ref.invalidate(savedImportsProvider(ImportKind.sounds));
  }
}

final soundsProvider =
    AsyncNotifierProvider<SoundsChoice, Map<OwnSound, Imported>>(
      SoundsChoice.new,
    );
