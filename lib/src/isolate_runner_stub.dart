/// Web/non-isolate fallback implementation executing callbacks inline.
library;

import 'dart:async';

/// Runs [callback] with [message] asynchronously on platforms without `dart:isolate`.
Future<R> runInIsolate<M, R>(FutureOr<R> Function(M message) callback, M message) =>
    Future<R>.sync(() => callback(message));
