/// VM/Native isolate execution implementation backed by `dart:isolate`.
library;

import 'dart:async';
import 'dart:isolate';

/// Runs [callback] with [message] in a background isolate.
Future<R> runInIsolate<M, R>(FutureOr<R> Function(M message) callback, M message) =>
    Isolate.run(() => callback(message));
