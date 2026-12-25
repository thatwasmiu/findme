import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:findme/features/tracker/domain/fix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

typedef _Counted = ({int bytes, int fixes});

/// Fixes waiting for the server, oldest first, one JSON line each in `queue.jsonl`. Nothing is removed until the
/// server said ok ([commit]); a batch the server refuses as malformed goes to `rejected.jsonl` ([reject]).
// ponytail: JSON-lines file, whole-file rewrite on commit; sqlite if queues of 100k+ points get slow.
class PointQueue {
  PointQueue(Directory dir)
    : _file = File('${dir.path}/queue.jsonl'),
      _rejected = File('${dir.path}/rejected.jsonl'),
      _tmp = File('${dir.path}/queue.jsonl.tmp');

  final File _file;
  final File _rejected;
  final File _tmp;

  /// Every operation waits for the one before it: two writes never overlap.
  Future<void> _last = Future.value();

  /// How many fixes each file holds, and the length it has with them. The count is asked for several times per fix,
  /// and reading a day's queue each time is slow; a file with another length (another engine wrote it) is read again.
  final _counted = <String, _Counted>{};

  Future<T> _serial<T>(Future<T> Function() op) {
    final run = _last.then((_) => op());
    _last = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  Future<void> append(Fix f) => _serial(() async {
    final had = await _count(_file);
    // A line cut off by a crash must not swallow the next fix.
    final broken = await _endsMidLine(_file);
    final line = utf8.encode(
      '${broken ? '\n' : ''}${jsonEncode(f.toJson())}\n',
    );
    await _file.writeAsBytes(line, mode: FileMode.append, flush: true);
    _counted[_file.path] = (
      bytes: had.bytes + line.length,
      fixes: had.fixes + 1,
    );
  });

  Future<List<Fix>> peek(int max) =>
      _serial(() async => _fixes(await _lines(_file)).take(max).toList());

  Future<void> commit(int n) => _serial(() => _drop(n));

  Future<void> reject(int n) => _serial(() async {
    final moved = _fixes(await _lines(_file)).take(n);
    await _rejected.writeAsString(
      moved.map((f) => '${jsonEncode(f.toJson())}\n').join(),
      mode: FileMode.append,
      flush: true,
    );
    await _drop(n);
  });

  Future<int> count() => _serial(() async => (await _count(_file)).fixes);

  Future<int> rejectedCount() =>
      _serial(() async => (await _count(_rejected)).fixes);

  Future<void> clear() => _serial(() async {
    for (final f in [_file, _rejected, _tmp]) {
      if (f.existsSync()) await f.delete();
    }
  });

  /// Rewrites the queue without its first [n] fixes: written to a temp file, then renamed over the queue, so a
  /// crash leaves either the old file or the new one, never half of one. The lines that stay are copied as they are.
  Future<void> _drop(int n) async {
    final had = await _count(_file);
    final lines = await _lines(_file);
    var from = 0;
    for (var left = n; left > 0 && from < lines.length; from++) {
      if (_fix(lines[from]) != null) left--;
    }
    final rest = utf8.encode(lines.skip(from).map((l) => '$l\n').join());
    await _tmp.writeAsBytes(rest, flush: true);
    await _tmp.rename(_file.path);
    _counted[_file.path] = (bytes: rest.length, fixes: max(0, had.fixes - n));
  }

  Future<_Counted> _count(File f) async {
    final bytes = f.existsSync() ? await f.length() : 0;
    final known = _counted[f.path];
    if (known != null && known.bytes == bytes) return known;
    return _counted[f.path] = (
      bytes: bytes,
      fixes: _fixes(await _lines(f)).length,
    );
  }

  static Future<List<String>> _lines(File f) async =>
      f.existsSync() ? await f.readAsLines() : const [];

  /// Parsed one at a time, only as far as the caller goes.
  static Iterable<Fix> _fixes(List<String> lines) => lines.map(_fix).nonNulls;

  /// null: an empty line, or one cut off by a crash (skipped; it goes when the fixes around it are dropped).
  static Fix? _fix(String line) {
    if (line.trim().isEmpty) return null;
    try {
      return Fix.fromJson(jsonDecode(line) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  static Future<bool> _endsMidLine(File f) async {
    if (!f.existsSync()) return false;
    final r = await f.open();
    try {
      final len = await r.length();
      if (len == 0) return false;
      await r.setPosition(len - 1);
      return (await r.read(1)).first != 0x0A;
    } finally {
      await r.close();
    }
  }
}

final pointQueueProvider = FutureProvider<PointQueue>((_) async {
  final dir = Directory(
    '${(await getApplicationDocumentsDirectory()).path}/tracker',
  );
  await dir.create(recursive: true);
  return PointQueue(dir);
});
