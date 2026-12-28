import 'package:findme/core/errors/app_errors.dart';
import 'package:findme/core/network/api_client.dart';
import 'package:findme/core/network/api_client_provider.dart';
import 'package:findme/features/calls/domain/call.dart';
import 'package:findme/features/calls/domain/call_message.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The server's part of a voice call (travel-heatmap chapter 35): it checks who may ring whom and hands out passes that
/// work for this one call. It writes nothing about the call.
class CallsRepository {
  CallsRepository(this._api);

  final ApiClient _api;

  /// `POST /friends/{id}/call`: their phones ring. Throws a [CallProblem].
  Future<CallRing> ringFriend(String id) => _ask(() async {
    final b = await _api.send(
      'POST',
      '/friends/${Uri.encodeComponent(id)}/call',
    ) as Map<String, dynamic>;
    return (
      id: b['id'] as String,
      pass: b['pass'] as String,
      ring: Duration(seconds: (b['ring'] as num).toInt()),
    );
  }, CallEnd.off);

  /// `POST /calls/join`: the phone that rings gets its side of the call. Throws a [CallProblem].
  Future<CallJoin> join(String ticket) => _ask(() async {
    final b = await _api.send(
      'POST',
      '/calls/join',
      body: {'ticket': ticket},
    ) as Map<String, dynamic>;
    final from = b['from'] as Map<String, dynamic>;
    final peer = b['peer'] as Map<String, dynamic>;
    return (
      id: b['id'] as String,
      from: from['kind'] == 'link'
          ? CallPerson.link(
              from['link'] as String,
              from['label'] as String,
              name: from['name'] as String?,
            )
          : CallPerson.friend(
              from['id'] as String,
              from['name'] as String,
              avatar: from['avatar'] as String?,
            ),
      relayOnly: b['relay'] != false,
      pass: b['pass'] as String,
      ice: CallRelay.parse(b['ice'])!,
      peerPass: peer['pass'] as String,
      peerExp: (peer['exp'] as num).toInt(),
      peerIce: CallRelay.parse(peer['ice'])!,
    );
  }, CallEnd.gone);

  static Future<T> _ask<T>(Future<T> Function() f, CallEnd notFound) async {
    try {
      return await f();
    } on ApiStatus catch (e) {
      throw CallProblem(switch (e.status) {
        404 => notFound,
        409 => CallEnd.noPhone,
        429 => CallEnd.slow,
        _ => CallEnd.off,
      });
    } on NetworkError {
      throw const CallProblem(CallEnd.offline);
    } on AppError {
      rethrow; // signed out: the caller says so
    } on Object {
      throw const CallProblem(CallEnd.off); // an answer this app can't read
    }
  }
}

final callsRepositoryProvider = Provider<CallsRepository>(
  (ref) => CallsRepository(ref.watch(apiClientProvider)),
);
