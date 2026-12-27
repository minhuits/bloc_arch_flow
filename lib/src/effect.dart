/// Minimal value effects, zero-cost cancellation token, and effect combinators.
library;

import 'dart:async';

/// Zero-cost cancellation token backed by a [Completer].
extension type CancelToken._(Completer<void> _completer) {
  /// Creates a new active [CancelToken].
  factory CancelToken() => CancelToken._(Completer<void>());

  /// Whether this token has been cancelled.
  bool get isCancelled => _completer.isCompleted;

  /// A future that completes when this token is cancelled.
  Future<void> get whenCancelled => _completer.future;

  /// Marks this token as cancelled.
  void cancel() {
    if (!_completer.isCompleted) _completer.complete();
  }
}

/// Execution context passed into [Effect.run].
abstract interface class EffectContext<A, P> {
  /// The token cancelled when the handler is restarted, closed, or scope-cancelled.
  CancelToken get cancelToken;

  /// Whether this effect has been cancelled.
  bool get isCancelled;

  /// Enqueues a follow-up [action] back into the bloc event loop.
  void send(A action);

  /// Emits a one-off UI presentation [effect].
  void present(P effect);
}

/// Declarative side effect returned from a pure reducer.
sealed class Effect<A, P> {
  /// Creates an [Effect].
  const Effect();

  /// Creates a no-op effect.
  const factory Effect.none() = NoneEffect<A, P>;

  /// Creates an effect that immediately enqueues [action].
  const factory Effect.send(A action) = SendEffect<A, P>;

  /// Creates an effect that emits a one-off UI presentation [effect].
  const factory Effect.present(P effect) = PresentEffect<A, P>;

  /// Creates an asynchronous effect running [body].
  ///
  /// When [scopeKey] is provided, this effect can be cancelled explicitly via
  /// [Effect.cancelScope].
  factory Effect.run(
    Future<void> Function(EffectContext<A, P> context) body, {
    A Function(Object error, StackTrace stackTrace)? onError,
    Object? scopeKey,
  }) =>
      RunEffect<A, P>(
        body,
        onError: onError,
        scopeKeys: scopeKey == null ? const [] : [scopeKey],
      );

  /// Creates an effect that cancels all active effects tagged with [scopeKey].
  const factory Effect.cancelScope(Object scopeKey) = CancelScopeEffect<A, P>;

  /// Creates a single-shot asynchronous task effect mapping success and failure.
  static Effect<A, P> task<A, P, T>(
    Future<T> Function(CancelToken token) work, {
    required A Function(T value) onSuccess,
    required A Function(Object error, StackTrace stackTrace) onFailure,
    Object? scopeKey,
  }) =>
      Effect.run(
        (context) async => context.send(onSuccess(await work(context.cancelToken))),
        onError: onFailure,
        scopeKey: scopeKey,
      );

  /// Creates a stream-subscription effect that auto-cancels on restart, close, or scope cancel.
  ///
  /// Recoverable exceptions are routed to [onError] when provided, while Dart
  /// [Error]s (including `UncheckedError`) are never swallowed and always
  /// escalate to `Bloc.onError`.
  static Effect<A, P> stream<A, P, T>(
    Stream<T> Function() create, {
    required A Function(T data) onData,
    A Function(Object error, StackTrace stackTrace)? onError,
    A Function()? onDone,
    Object? scopeKey,
  }) =>
      Effect.run(
        (context) {
          final done = Completer<void>();
          StreamSubscription<T>? subscription;
          subscription = create().listen(
            (data) => context.send(onData(data)),
            onError: (Object error, StackTrace stackTrace) {
              if (onError != null && error is! Error) {
                context.send(onError(error, stackTrace));
              } else {
                unawaited(subscription?.cancel());
                if (!done.isCompleted) done.completeError(error, stackTrace);
              }
            },
            onDone: () {
              if (onDone != null) context.send(onDone());
              if (!done.isCompleted) done.complete();
            },
            cancelOnError: onError == null,
          );
          context.cancelToken.whenCancelled.then((_) async {
            await subscription?.cancel();
            if (!done.isCompleted) done.complete();
          });
          return done.future;
        },
        scopeKey: scopeKey,
      );

  /// Merges multiple [effects] to run concurrently while preserving each effect's scope tags.
  static Effect<A, P> merge<A, P>(List<Effect<A, P>> effects) {
    final flattened = <Effect<A, P>>[];
    for (final effect in effects) {
      switch (effect) {
        case NoneEffect():
          continue;
        case MergeEffect(:final effects):
          flattened.addAll(effects);
        default:
          flattened.add(effect);
      }
    }
    if (flattened.isEmpty) return const Effect.none();
    if (flattened.length == 1) return flattened.first;
    return MergeEffect<A, P>(List.unmodifiable(flattened));
  }

  /// Lifts this effect into parent types [PA] and [PP], optionally tagging it with [scopeKey].
  ///
  /// When [presentation] is `null`, child presentation effects are discarded safely.
  Effect<PA, PP> map<PA, PP>({
    required PA Function(A action) action,
    PP Function(P effect)? presentation,
    Object? scopeKey,
  }) =>
      switch (this) {
        NoneEffect() => const Effect.none(),
        SendEffect(action: final sentAction) => Effect.send(action(sentAction)),
        PresentEffect(:final effect) =>
          presentation != null ? Effect.present(presentation(effect)) : const Effect.none(),
        RunEffect(:final body, :final onError, :final scopeKeys) => RunEffect<PA, PP>(
            (parentContext) =>
                body(_MappedEffectContext<A, P, PA, PP>(parentContext, action, presentation)),
            onError:
                onError == null ? null : (error, stackTrace) => action(onError(error, stackTrace)),
            scopeKeys: scopeKey == null
                ? scopeKeys
                : [scopeKey, for (final existing in scopeKeys) (scopeKey, existing)],
          ),
        CancelScopeEffect(scopeKey: final childScope) => CancelScopeEffect<PA, PP>(
            scopeKey == null ? childScope : (scopeKey, childScope),
          ),
        MergeEffect(:final effects) => Effect.merge([
            for (final child in effects)
              child.map(action: action, presentation: presentation, scopeKey: scopeKey),
          ]),
      };
}

/// No-op [Effect].
final class NoneEffect<A, P> extends Effect<A, P> {
  /// Creates a [NoneEffect].
  const NoneEffect();
}

/// Immediate action-dispatching [Effect].
final class SendEffect<A, P> extends Effect<A, P> {
  /// Creates a [SendEffect] for [action].
  const SendEffect(this.action);

  /// The follow-up action to enqueue.
  final A action;
}

/// One-off UI presentation [Effect].
final class PresentEffect<A, P> extends Effect<A, P> {
  /// Creates a [PresentEffect] for [effect].
  const PresentEffect(this.effect);

  /// The one-off UI effect to emit.
  final P effect;
}

/// Asynchronous [Effect] running [body].
final class RunEffect<A, P> extends Effect<A, P> {
  /// Creates a [RunEffect].
  const RunEffect(this.body, {this.onError, this.scopeKeys = const []});

  /// The asynchronous callback to execute.
  final Future<void> Function(EffectContext<A, P> context) body;

  /// Optional error mapper converting uncaught exceptions into follow-up actions.
  final A Function(Object error, StackTrace stackTrace)? onError;

  /// Hierarchical scope keys tagging this effect for [CancelScopeEffect].
  final List<Object> scopeKeys;

  /// The primary scope key if any, or `null`.
  Object? get primaryScopeKey => scopeKeys.isEmpty ? null : scopeKeys.first;
}

/// Cancellation [Effect] targeting all active effects tagged with [scopeKey].
final class CancelScopeEffect<A, P> extends Effect<A, P> {
  /// Creates a [CancelScopeEffect] targeting [scopeKey].
  const CancelScopeEffect(this.scopeKey);

  /// The scope key whose active effects should be cancelled.
  final Object scopeKey;
}

/// Merged [Effect] dispatching multiple child [effects] concurrently.
final class MergeEffect<A, P> extends Effect<A, P> {
  /// Creates a [MergeEffect].
  const MergeEffect(this.effects);

  /// The non-empty child effects to dispatch concurrently.
  final List<Effect<A, P>> effects;
}

/// Combinator extensions for [Effect].
extension EffectExtension<A, P> on Effect<A, P> {
  /// Merges this effect concurrently with [other].
  Effect<A, P> mergedWith(Effect<A, P> other) => Effect.merge([this, other]);
}

final class _MappedEffectContext<A, P, PA, PP> implements EffectContext<A, P> {
  const _MappedEffectContext(this._parent, this._mapAction, this._mapPresentation);

  final EffectContext<PA, PP> _parent;
  final PA Function(A action) _mapAction;
  final PP Function(P effect)? _mapPresentation;

  @override
  CancelToken get cancelToken => _parent.cancelToken;

  @override
  bool get isCancelled => _parent.isCancelled;

  @override
  void send(A action) => _parent.send(_mapAction(action));

  @override
  void present(P effect) {
    final mapper = _mapPresentation;
    if (mapper != null) _parent.present(mapper(effect));
  }
}
