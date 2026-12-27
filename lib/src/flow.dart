/// Pure reducer composition, transformer helpers, FlowMixin, FlowBloc, and ExplicitFlowBloc.
library;

import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart' as concurrency;
import 'package:meta/meta.dart';
import 'package:stream_transform/stream_transform.dart';

import 'effect.dart';
import 'isolate.dart';
import 'presentation.dart';
import 'types.dart';

/// Synchronous transition pairing the next state [S] with an [Effect].
typedef FlowTransition<S, A, P> = (S state, Effect<A, P> effect);

/// Pure reducer function mapping a state [S] and action [A] to a [FlowTransition].
typedef Reducer<A, S, P> = FlowTransition<S, A, P> Function(S state, A action);

/// Convenience helpers for creating [FlowTransition] records from any state [S].
extension FlowStateExtension<S> on S {
  /// Returns a pure transition with no side effect.
  FlowTransition<S, A, P> pure<A, P>() => (this, Effect<A, P>.none());

  /// Returns a transition paired with [effect].
  FlowTransition<S, A, P> withEffect<A, P>(Effect<A, P> effect) => (this, effect);

  /// Returns a transition that immediately dispatches follow-up [action].
  FlowTransition<S, A, P> send<A, P>(A action) => (this, Effect<A, P>.send(action));

  /// Returns a transition emitting a one-off UI [effect].
  FlowTransition<S, A, P> present<A, P>(P effect) => (this, Effect<A, P>.present(effect));

  /// Returns a transition executing [callback] with [message] in a background isolate.
  FlowTransition<S, A, P> runInIsolate<A, P, M, R>(
    FutureOr<R> Function(M message) callback,
    M message, {
    required A Function(R value) onSuccess,
    required A Function(Object error, StackTrace stackTrace) onFailure,
    Object? scopeKey,
  }) =>
      (
        this,
        IsolateTask(callback, message).toEffect(
          onSuccess: onSuccess,
          onFailure: onFailure,
          scopeKey: scopeKey,
        ),
      );
}

/// Post-processing chaining helpers for [FlowTransition].
extension FlowTransitionExtension<S, A, P> on FlowTransition<S, A, P> {
  /// Transforms the state portion of this transition using [transform].
  FlowTransition<S, A, P> mapState(S Function(S state) transform) => (transform($1), $2);

  /// Merges [next] concurrently with the existing effect of this transition.
  FlowTransition<S, A, P> andEffect(Effect<A, P> next) => ($1, Effect.merge([$2, next]));

  /// Appends a one-off UI presentation [effect] to this transition.
  FlowTransition<S, A, P> andPresent(P effect) => andEffect(Effect.present(effect));
}

/// Lightweight closure combinators for composing [Reducer] functions.
extension ReducerExtension<A, S, P> on Reducer<A, S, P> {
  /// Chains [other] to run after this reducer, merging both effects.
  Reducer<A, S, P> combinedWith(Reducer<A, S, P> other) => (state, action) {
        final (firstState, firstEffect) = this(state, action);
        final (secondState, secondEffect) = other(firstState, action);
        return (secondState, Effect.merge([firstEffect, secondEffect]));
      };

  /// Composes an always-present child reducer running before this parent reducer.
  Reducer<A, S, P> scoped<CA, CS, CP>({
    required Reducer<CA, CS, CP> child,
    required CS Function(S parent) getState,
    required S Function(S parent, CS child) setState,
    required CA? Function(A parent) extractAction,
    required A Function(CA child) embedAction,
    P Function(CP childEffect)? embedPresentation,
    Object? scopeKey,
  }) =>
      (state, action) {
        var currentState = state;
        Effect<A, P> childEffect = const Effect.none();
        final childAction = extractAction(action);
        if (childAction != null) {
          final (nextChild, rawEffect) = child(getState(currentState), childAction);
          currentState = setState(currentState, nextChild);
          childEffect = rawEffect.map(
            action: embedAction,
            presentation: embedPresentation,
            scopeKey: scopeKey,
          );
        }
        final (nextParent, parentEffect) = this(currentState, action);
        return (nextParent, Effect.merge([childEffect, parentEffect]));
      };

  /// Composes an optional child reducer that cancels [scopeKey] when dismissed.
  ///
  /// This parent reducer runs first. If the child state transitions from
  /// non-`null` to `null`, child execution is skipped and a
  /// [Effect.cancelScope] for [scopeKey] is emitted automatically.
  Reducer<A, S, P> optional<CA, CS, CP>({
    required Reducer<CA, CS, CP> child,
    required Object scopeKey,
    required CS? Function(S parent) getState,
    required S Function(S parent, CS? child) setState,
    required CA? Function(A parent) extractAction,
    required A Function(CA child) embedAction,
    P Function(CP childEffect)? embedPresentation,
  }) =>
      (state, action) {
        final prevChild = getState(state);
        final (afterParent, parentEffect) = this(state, action);
        final nextChild = getState(afterParent);
        if (prevChild != null && nextChild == null) {
          return (afterParent, Effect.merge([parentEffect, Effect.cancelScope(scopeKey)]));
        }
        final childAction = extractAction(action);
        if (nextChild == null || childAction == null) return (afterParent, parentEffect);
        final (updatedChild, rawEffect) = child(nextChild, childAction);
        final mapped = rawEffect.map(
          action: embedAction,
          presentation: embedPresentation,
          scopeKey: scopeKey,
        );
        return (setState(afterParent, updatedChild), Effect.merge([parentEffect, mapped]));
      };

  /// Composes a keyed collection of child reducers, cancelling removed keys automatically.
  Reducer<A, S, P> keyed<K, CA, CS, CP>({
    required Reducer<CA, CS, CP> child,
    required Object scopeKey,
    required Map<K, CS> Function(S parent) getStates,
    required S Function(S parent, Map<K, CS> states) setStates,
    required (K, CA)? Function(A parent) extractAction,
    required A Function(K key, CA child) embedAction,
    P Function(CP childEffect)? embedPresentation,
  }) =>
      (state, action) {
        final prevKeys = getStates(state).keys.toSet();
        final (afterParent, parentEffect) = this(state, action);
        final nextStates = getStates(afterParent);
        final cancels = [
          for (final removed in prevKeys.difference(nextStates.keys.toSet()))
            Effect<A, P>.cancelScope((scopeKey, removed)),
        ];
        final extracted = extractAction(action);
        if (extracted == null) {
          return (afterParent, Effect.merge([parentEffect, ...cancels]));
        }
        final (key, childAction) = extracted;
        final currentChild = nextStates[key];
        if (currentChild == null) {
          return (afterParent, Effect.merge([parentEffect, ...cancels]));
        }
        final (updated, rawEffect) = child(currentChild, childAction);
        final mapped = rawEffect.map(
          action: (mappedAction) => embedAction(key, mappedAction),
          presentation: embedPresentation,
          scopeKey: (scopeKey, key),
        );
        return (
          setStates(afterParent, {...nextStates, key: updated}),
          Effect.merge([parentEffect, ...cancels, mapped]),
        );
      };
}

/// Adds [debounced] and [throttled] modifiers to any [EventTransformer].
extension EventTransformerExtension<E> on EventTransformer<E> {
  /// Debounces incoming events by [duration] before applying this transformer.
  EventTransformer<E> debounced(Duration duration) =>
      (events, mapper) => call(events.debounce(duration), mapper);

  /// Throttles incoming events by [duration] before applying this transformer.
  EventTransformer<E> throttled(Duration duration, {bool trailing = false}) =>
      (events, mapper) => call(events.throttle(duration, trailing: trailing), mapper);
}

/// Returns an [EventTransformer] combining debounce with [concurrency.restartable].
EventTransformer<E> debounceRestartable<E>(Duration duration) =>
    concurrency.restartable<E>().debounced(duration);

/// Opt-in observer mixin extending [BlocObserver] with presentation and result hooks.
mixin FlowObserverMixin on BlocObserver {
  /// Called whenever [bloc] emits a one-off presentation [effect].
  void onPresentation(BlocBase<Object?> bloc, Object? effect) {}

  /// Called whenever an asynchronous effect finishes with [result].
  void onEffectCompleted(BlocBase<Object?> bloc, Result result) {}
}

/// Unified mixin adding pure reducers, value effects, and buffered presentation to any [Bloc].
mixin FlowMixin<A, S, P> on Bloc<A, S> implements PresentationSource<P> {
  final PresentationChannel<P> _presentationChannel = PresentationChannel<P>();
  final Map<Object, Set<CancelToken>> _scopedTokens = {};

  @override
  Stream<P> get presentation => _presentationChannel;

  /// Computes the next state and [Effect] synchronously from [state] and [action].
  FlowTransition<S, A, P> reduce(S state, A action);

  /// Registers [SubAction] to run through [reduce] with an optional [transformer].
  @protected
  void onFlow<SubAction extends A>({EventTransformer<SubAction>? transformer}) {
    on<SubAction>(_handleAction, transformer: transformer);
  }

  /// Registers the default root flow (`onFlow<A>`) for simple blocs.
  @protected
  void initFlow({A? initialAction, EventTransformer<A>? transformer}) {
    onFlow<A>(transformer: transformer ?? concurrency.concurrent());
    if (initialAction != null) add(initialAction);
  }

  /// Emits a one-off UI [effect] unless this bloc is closed.
  @protected
  void emitPresentation(P effect) {
    if (isClosed) return;
    final observer = Bloc.observer;
    if (observer is FlowObserverMixin) observer.onPresentation(this, effect);
    _presentationChannel.emit(effect);
  }

  Future<void> _handleAction(A action, Emitter<S> emit) async {
    final (nextState, effect) = reduce(state, action);
    emit(nextState);
    await _dispatchEffect(effect, emit);
  }

  Future<void> _dispatchEffect(Effect<A, P> effect, Emitter<S> emit) async {
    switch (effect) {
      case NoneEffect():
        return;
      case SendEffect(:final action):
        if (!isClosed) add(action);
      case PresentEffect(:final effect):
        emitPresentation(effect);
      case CancelScopeEffect(:final scopeKey):
        _cancelScope(scopeKey);
      case final RunEffect<A, P> run:
        await _executeRun(run, emit);
      case MergeEffect(:final effects):
        final runs = <RunEffect<A, P>>[];
        for (final child in effects) {
          switch (child) {
            case NoneEffect():
              continue;
            case SendEffect(:final action):
              if (!isClosed) add(action);
            case PresentEffect(:final effect):
              emitPresentation(effect);
            case CancelScopeEffect(:final scopeKey):
              _cancelScope(scopeKey);
            case final RunEffect<A, P> run:
              runs.add(run);
            case MergeEffect():
              await _dispatchEffect(child, emit);
          }
        }
        if (runs.length == 1) {
          await _executeRun(runs.first, emit);
        } else if (runs.length > 1) {
          await Future.wait([for (final run in runs) _executeRun(run, emit)]);
        }
    }
  }

  void _cancelScope(Object scopeKey) {
    final tokens = _scopedTokens.remove(scopeKey);
    if (tokens == null) return;
    for (final token in List.of(tokens)) {
      token.cancel();
    }
  }

  Future<void> _executeRun(RunEffect<A, P> run, Emitter<S> emit) async {
    final token = CancelToken();
    final controller = StreamController<void>(onCancel: token.cancel);

    // Connect scope-cancellation directly to the stream controller so emit.onEach exits immediately.
    token.whenCancelled.then((_) {
      if (!controller.isClosed) controller.close();
    });

    for (final key in run.scopeKeys) {
      _scopedTokens.putIfAbsent(key, () => <CancelToken>{}).add(token);
    }

    final context = _LiveEffectContext<A, P>(
      cancelToken: token,
      send: (action) {
        if (!isClosed && !token.isCancelled) add(action);
      },
      present: (effect) {
        if (!isClosed && !token.isCancelled) emitPresentation(effect);
      },
    );

    unawaited(() async {
      try {
        await run.body(context);
        if (!token.isCancelled) _notifyResult(Result.success);
      } catch (error, stackTrace) {
        if (!token.isCancelled && !isClosed) {
          _notifyResult(Result.failure);
          final onError = run.onError;
          if (onError != null && error is! Error) {
            add(onError(error, stackTrace));
          } else {
            addError(error, stackTrace);
          }
        }
      } finally {
        for (final key in run.scopeKeys) {
          final bucket = _scopedTokens[key];
          bucket?.remove(token);
          if (bucket != null && bucket.isEmpty) _scopedTokens.remove(key);
        }
        if (!controller.isClosed) await controller.close();
      }
    }());

    await emit.onEach<void>(controller.stream, onData: (_) {});
  }

  void _notifyResult(Result result) {
    final observer = Bloc.observer;
    if (observer is FlowObserverMixin) observer.onEffectCompleted(this, result);
  }

  @override
  Future<void> close() async {
    final allBuckets = List.of(_scopedTokens.values);
    _scopedTokens.clear();
    for (final bucket in allBuckets) {
      for (final token in List.of(bucket)) {
        token.cancel();
      }
    }
    await _presentationChannel.close();
    return super.close();
  }
}

final class _LiveEffectContext<A, P> implements EffectContext<A, P> {
  const _LiveEffectContext({
    required this.cancelToken,
    required void Function(A action) send,
    required void Function(P effect) present,
  })  : _send = send,
        _present = present;

  final void Function(A action) _send;
  final void Function(P effect) _present;

  @override
  final CancelToken cancelToken;

  @override
  bool get isCancelled => cancelToken.isCancelled;

  @override
  void send(A action) => _send(action);

  @override
  void present(P effect) => _present(effect);
}

/// Default convenience [Bloc] base class that registers a root flow automatically.
///
/// Use [FlowBloc] for standard features where implementing [reduce] alone is sufficient.
abstract base class FlowBloc<A, S, P> extends Bloc<A, S> with FlowMixin<A, S, P> {
  /// Creates a [FlowBloc] starting at [initialState].
  FlowBloc(super.initialState, {A? initialAction, EventTransformer<A>? transformer}) {
    initFlow(initialAction: initialAction, transformer: transformer);
  }
}

/// Strict [Bloc] base class requiring explicit per-action registration in [registerFlows].
///
/// Unlike [FlowBloc], [ExplicitFlowBloc] installs no implicit root fallback so
/// every action subtype and its concurrency policy are declared explicitly.
abstract base class ExplicitFlowBloc<A, S, P> extends Bloc<A, S> with FlowMixin<A, S, P> {
  /// Creates an [ExplicitFlowBloc] starting at [initialState].
  ExplicitFlowBloc(super.initialState, {A? initialAction}) {
    registerFlows();
    if (initialAction != null) add(initialAction);
  }

  /// Registers all handled action subtypes and transformers via [onFlow].
  @protected
  void registerFlows();
}

/// One-line alias for a [FlowBloc] that emits no UI presentation effects.
typedef StateFlowBloc<A, S> = FlowBloc<A, S, Object>;

/// One-line alias for an [ExplicitFlowBloc] that emits no UI presentation effects.
typedef ExplicitStateFlowBloc<A, S> = ExplicitFlowBloc<A, S, Object>;

/// One-line alias for a [FlowMixin] that emits no UI presentation effects.
typedef StateFlowMixin<A, S> = FlowMixin<A, S, Object>;
