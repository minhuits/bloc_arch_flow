/// Pure-Dart background isolate task wrapper and effect helpers.
library;

import 'dart:async';

import 'effect.dart';
import 'isolate_runner_stub.dart' if (dart.library.isolate) 'isolate_runner_io.dart';

/// Immutable task pairing a top-level or static callback with a sendable [M] message.
///
/// Keeping [message] separate from the enclosing bloc prevents accidental
/// closure capture of non-sendable objects when spawning a background isolate.
final class IsolateTask<M, R> {
  /// Creates an [IsolateTask] pairing [callback] with [message].
  const IsolateTask(this.callback, this.message);

  /// The top-level or static function executed in a background isolate.
  final FutureOr<R> Function(M message) callback;

  /// The sendable input message passed to [callback].
  final M message;

  /// Executes [callback] with [message] in a background isolate (or inline on Web).
  Future<R> run() => runInIsolate(callback, message);

  /// Converts this task into an [Effect] honoring cancellation on restart or close.
  Effect<A, P> toEffect<A, P>({
    required A Function(R value) onSuccess,
    required A Function(Object error, StackTrace stackTrace) onFailure,
    Object? scopeKey,
  }) =>
      Effect.task(
        (_) => run(),
        onSuccess: onSuccess,
        onFailure: onFailure,
        scopeKey: scopeKey,
      );
}

/// Extension turning any top-level or static function into an isolate [Effect].
extension IsolateCallbackExtension<M, R> on FutureOr<R> Function(M message) {
  /// Runs this function with [message] in a background isolate as an [Effect].
  Effect<A, P> inIsolate<A, P>(
    M message, {
    required A Function(R value) onSuccess,
    required A Function(Object error, StackTrace stackTrace) onFailure,
    Object? scopeKey,
  }) =>
      IsolateTask(this, message).toEffect(
        onSuccess: onSuccess,
        onFailure: onFailure,
        scopeKey: scopeKey,
      );
}
