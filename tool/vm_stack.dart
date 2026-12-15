// Read a running (or frozen) debug app's main isolate over the Dart VM service: pause it, print what it is doing,
// resume it. Docs: docs/guide/21-debugging-a-real-phone.md §6.
//
//   dart tool/vm_stack.dart <wsUri>            the Dart stack (top 40 frames)
//   dart tool/vm_stack.dart <wsUri> errors     the 🐞 console's Errors list, oldest first (dev builds)
//
// <wsUri> is the "wsUri" that `flutter attach --machine` or `flutter run --machine` prints, e.g.
// ws://127.0.0.1:64706/eQrZAbbT9yw=/ws
import 'dart:async';
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('usage: dart tool/vm_stack.dart <wsUri> [errors]');
    exit(64);
  }
  final ws = await WebSocket.connect(args.first);
  var next = 0;
  final waiting = <String, Completer<Map<String, dynamic>>>{};
  ws.listen((m) {
    final j = jsonDecode(m as String) as Map<String, dynamic>;
    waiting.remove(j['id'])?.complete(j);
  });
  Future<Map<String, dynamic>> call(
    String method, [
    Map<String, dynamic> params = const {},
  ]) {
    final id = '${next++}';
    final c = waiting[id] = Completer();
    ws.add(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
        'params': params,
      }),
    );
    return c.future.timeout(const Duration(seconds: 60));
  }

  final vm = (await call('getVM'))['result'] as Map<String, dynamic>;
  final main = (vm['isolates'] as List).cast<Map<String, dynamic>>().firstWhere(
    (i) => i['name'] == 'main',
  );
  final iso = main['id'];
  await call('pause', {'isolateId': iso});
  await Future<void>.delayed(
    const Duration(seconds: 2),
  ); // a busy isolate pauses at its next check
  try {
    if (args.length > 1 && args[1] == 'errors') {
      final libs =
          ((await call('getIsolate', {'isolateId': iso}))['result']
                  as Map)['libraries']
              as List;
      final lib = libs.cast<Map<String, dynamic>>().firstWhere(
        (l) => (l['uri'] as String).endsWith('core/debug/debug_log.dart'),
      );
      final r = await call('evaluate', {
        'isolateId': iso,
        'targetId': lib['id'],
        'expression':
            'DebugLog.instance.errors.reversed'
            r'.map((e) => e.at.toIso8601String() + " " + e.type + ": " + e.message).join("\n---\n")',
      });
      stdout.writeln((r['result'] as Map?)?['valueAsString'] ?? r);
    } else {
      final st = await call('getStack', {'isolateId': iso, 'limit': 40});
      for (final f
          in ((st['result'] as Map)['frames'] as List)
              .cast<Map<String, dynamic>>()) {
        final loc = f['location'] as Map?;
        final name = ((f['function'] ?? f['code']) as Map?)?['name'];
        stdout.writeln(
          '#${f['index']} $name (${(loc?['script'] as Map?)?['uri']}:${loc?['line'] ?? loc?['tokenPos']})',
        );
      }
    }
  } finally {
    await call('resume', {'isolateId': iso});
    await ws.close();
  }
}
