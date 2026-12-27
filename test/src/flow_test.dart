import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_arch_flow/bloc_arch_flow.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:error_guard/error_guard.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

// ── State FlowBloc & ExplicitFlowBloc fixtures ──

sealed class _CounterAction {
  const _CounterAction();
}

final class _Inc extends _CounterAction {
  const _Inc();
}

final class _Dec extends _CounterAction {
  const _Dec();
}

final class _Notify extends _CounterAction {
  const _Notify(this.msg);
  final String msg;
}

final class _UnhandledAction extends _CounterAction {
  const _UnhandledAction();
}

final class _SimpleCounterBloc extends StateFlowBloc<_CounterAction, int> {
  _SimpleCounterBloc({super.initialAction, super.transformer}) : super(0);

  @override
  FlowTransition<int, _CounterAction, Object> reduce(int state, _CounterAction action) =>
      switch (action) {
        _Inc() => (state + 1).pure(),
        _Dec() => (state - 1).pure(),
        _Notify() => state.pure(),
        _UnhandledAction() => state.pure(),
      };
}

final class _StrictCustomBloc extends ExplicitStateFlowBloc<_CounterAction, int> {
  _StrictCustomBloc({super.initialAction}) : super(0);

  @override
  void registerFlows() {
    onFlow<_Inc>();
  }

  @override
  FlowTransition<int, _CounterAction, Object> reduce(int state, _CounterAction action) =>
      switch (action) {
        _Inc() => (state + 1).pure(),
        _ => state.pure(),
      };
}

final class _MixinOnlyBloc extends Bloc<_CounterAction, int>
    with StateFlowMixin<_CounterAction, int> {
  _MixinOnlyBloc() : super(10) {
    initFlow();
  }

  @override
  FlowTransition<int, _CounterAction, Object> reduce(int state, _CounterAction action) =>
      switch (action) {
        _Inc() => (state + 1).pure(),
        _ => state.pure(),
      };
}

// ── Concurrency & Observer fixtures ──

sealed class _AsyncAction {
  const _AsyncAction();
}

final class _Search extends _AsyncAction {
  const _Search(this.query);
  final String query;
}

final class _Submit extends _AsyncAction {
  const _Submit(this.id);
  final int id;
}

final class _SequentialStep extends _AsyncAction {
  const _SequentialStep(this.label);
  final String label;
}

final class _ThrottledTap extends _AsyncAction {
  const _ThrottledTap(this.id);
  final int id;
}

final class _UncaughtFail extends _AsyncAction {
  const _UncaughtFail();
}

final class _CaughtFail extends _AsyncAction {
  const _CaughtFail();
}

final class _Done extends _AsyncAction {
  const _Done(this.value);
  final String value;
}

final class _AsyncFlowBloc extends ExplicitFlowBloc<_AsyncAction, List<String>, String> {
  _AsyncFlowBloc({
    this.onSearchStarted,
    this.submitCompleter,
    this.sequentialDelay = Duration.zero,
  }) : super(const []);

  final void Function(String query, CancelToken token)? onSearchStarted;
  final Completer<void>? submitCompleter;
  final Duration sequentialDelay;
  int submitReduceCalls = 0;

  @override
  void registerFlows() {
    onFlow<_Search>(transformer: debounceRestartable(const Duration(milliseconds: 200)));
    onFlow<_Submit>(transformer: droppable());
    onFlow<_SequentialStep>(transformer: sequential());
    onFlow<_ThrottledTap>(
      transformer: concurrent<_ThrottledTap>().throttled(const Duration(milliseconds: 150)),
    );
    onFlow<_UncaughtFail>();
    onFlow<_CaughtFail>();
    onFlow<_Done>();
  }

  FlowTransition<List<String>, _AsyncAction, String> _onSubmit(List<String> state, int id) {
    submitReduceCalls++;
    return [...state, 'submitting:$id'].withEffect(
      Effect.run((ctx) async {
        await (submitCompleter?.future ?? Future<void>.value());
        ctx.send(_Done('submitted:$id'));
      }),
    );
  }

  @override
  FlowTransition<List<String>, _AsyncAction, String> reduce(
    List<String> state,
    _AsyncAction action,
  ) =>
      switch (action) {
        _Search(:final query) => [...state, 'searching:$query'].withEffect(
            Effect.run((ctx) async {
              onSearchStarted?.call(query, ctx.cancelToken);
              await Future<void>.delayed(const Duration(milliseconds: 350));
              ctx
                ..send(_Done('result:$query'))
                ..present('found:$query');
            }),
          ),
        _Submit(:final id) => _onSubmit(state, id),
        _SequentialStep(:final label) => [...state, 'start:$label'].withEffect(
            Effect.run((ctx) async {
              if (sequentialDelay > Duration.zero) {
                await Future<void>.delayed(sequentialDelay);
              }
              ctx.send(_Done('end:$label'));
            }),
          ),
        _ThrottledTap(:final id) => [...state, 'tap:$id'].pure(),
        _UncaughtFail() => state.withEffect(
            Effect.run((_) async => throw StateError('uncaught')),
          ),
        _CaughtFail() => state.withEffect(
            Effect.run(
              (_) async => throw CheckedException.create(
                value: 'caught',
                prefix: 'AsyncFlow',
                errorMessage: const ErrorMessage('Recoverable failure.'),
              ),
              onError: (e, _) => _Done('recovered:$e'),
            ),
          ),
        _Done(:final value) => [...state, value].pure(),
      };
}

final class _RecordingObserver extends BlocObserver with FlowObserverMixin {
  final List<Object?> presentations = [];
  final List<Result> results = [];
  final List<Object> errors = [];

  @override
  void onPresentation(BlocBase<Object?> bloc, Object? effect) {
    presentations.add(effect);
  }

  @override
  void onEffectCompleted(BlocBase<Object?> bloc, Result result) {
    results.add(result);
  }

  @override
  void onError(BlocBase<Object?> bloc, Object error, StackTrace stackTrace) {
    errors.add(error);
    super.onError(bloc, error, stackTrace);
  }
}

// ── Composition (.combinedWith / .scoped / .optional / .keyed) fixtures ──

final class _FilterState {
  const _FilterState({this.onlyActive = false});
  final bool onlyActive;

  @override
  bool operator ==(Object other) => other is _FilterState && other.onlyActive == onlyActive;

  @override
  int get hashCode => onlyActive.hashCode;
}

sealed class _FilterAction {
  const _FilterAction();
}

final class _ToggleActive extends _FilterAction {
  const _ToggleActive();
}

final class _FilterChangedDelegate extends _FilterAction {
  const _FilterChangedDelegate();
}

FlowTransition<_FilterState, _FilterAction, Object> _filterReducer(
  _FilterState state,
  _FilterAction action,
) =>
    switch (action) {
      _ToggleActive() =>
        _FilterState(onlyActive: !state.onlyActive).send(const _FilterChangedDelegate()),
      _FilterChangedDelegate() => state.pure(),
    };

final class _ModalState {
  const _ModalState({this.ticks = 0});
  final int ticks;

  @override
  bool operator ==(Object other) => other is _ModalState && other.ticks == ticks;

  @override
  int get hashCode => ticks.hashCode;
}

sealed class _ModalAction {
  const _ModalAction();
}

final class _StartModalStream extends _ModalAction {
  const _StartModalStream();
}

final class _ModalTick extends _ModalAction {
  const _ModalTick(this.n);
  final int n;
}

final class _ParentState {
  const _ParentState({
    this.filter = const _FilterState(),
    this.modal,
    this.items = const {},
    this.log = const [],
  });

  final _FilterState filter;
  final _ModalState? modal;
  final Map<String, int> items;
  final List<String> log;

  _ParentState copyWith({
    _FilterState? filter,
    _ModalState? modal,
    bool clearModal = false,
    Map<String, int>? items,
    List<String>? log,
  }) =>
      _ParentState(
        filter: filter ?? this.filter,
        modal: clearModal ? null : (modal ?? this.modal),
        items: items ?? this.items,
        log: log ?? this.log,
      );
}

sealed class _ParentAction {
  const _ParentAction();
}

final class _FilterWrap extends _ParentAction {
  const _FilterWrap(this.action);
  final _FilterAction action;
}

final class _OpenModal extends _ParentAction {
  const _OpenModal();
}

final class _CloseModal extends _ParentAction {
  const _CloseModal();
}

final class _ModalWrap extends _ParentAction {
  const _ModalWrap(this.action);
  final _ModalAction action;
}

final class _AddKeyed extends _ParentAction {
  const _AddKeyed(this.id);
  final String id;
}

final class _RemoveKeyed extends _ParentAction {
  const _RemoveKeyed(this.id);
  final String id;
}

final class _KeyedWrap extends _ParentAction {
  const _KeyedWrap(this.id, this.action);
  final String id;
  final _ModalAction action;
}

final class _ComposedBloc extends FlowBloc<_ParentAction, _ParentState, String> {
  _ComposedBloc({
    required Stream<int> Function() modalStreamFactory,
    required Stream<int> Function(String id) keyedStreamFactory,
  })  : _reducer = _buildReducer(modalStreamFactory, keyedStreamFactory),
        super(const _ParentState());

  final Reducer<_ParentAction, _ParentState, String> _reducer;

  static Reducer<_ParentAction, _ParentState, String> _buildReducer(
    Stream<int> Function() modalStreamFactory,
    Stream<int> Function(String id) keyedStreamFactory,
  ) {
    FlowTransition<_ModalState, _ModalAction, Object> modalReducer(
      _ModalState state,
      _ModalAction action,
    ) =>
        switch (action) {
          _StartModalStream() => state.withEffect(
              Effect.stream(modalStreamFactory, onData: _ModalTick.new),
            ),
          _ModalTick(:final n) => _ModalState(ticks: n).pure(),
        };

    FlowTransition<int, _ModalAction, Object> keyedReducer(
      int state,
      _ModalAction action,
    ) =>
        switch (action) {
          _StartModalStream() => state.withEffect(
              Effect.stream(() => keyedStreamFactory('item_$state'), onData: _ModalTick.new),
            ),
          _ModalTick(:final n) => n.pure(),
        };

    FlowTransition<_ParentState, _ParentAction, String> core(
      _ParentState state,
      _ParentAction action,
    ) =>
        switch (action) {
          _FilterWrap(action: _FilterChangedDelegate()) => state.copyWith(
              log: [...state.log, 'filter:${state.filter.onlyActive}']).present('filter-updated'),
          _OpenModal() => state.copyWith(modal: const _ModalState()).pure(),
          _CloseModal() => state.copyWith(clearModal: true).pure(),
          _AddKeyed(:final id) => state.copyWith(items: {...state.items, id: 0}).pure(),
          _RemoveKeyed(:final id) =>
            state.copyWith(items: Map<String, int>.of(state.items)..remove(id)).pure(),
          _ => state.pure(),
        };

    return core
        .scoped(
          child: _filterReducer,
          getState: (s) => s.filter,
          setState: (s, c) => s.copyWith(filter: c),
          extractAction: (a) => a is _FilterWrap ? a.action : null,
          embedAction: _FilterWrap.new,
        )
        .optional(
          child: modalReducer,
          scopeKey: #modal,
          getState: (s) => s.modal,
          setState: (s, c) => s.copyWith(modal: c, clearModal: c == null),
          extractAction: (a) => a is _ModalWrap ? a.action : null,
          embedAction: _ModalWrap.new,
        )
        .keyed(
          child: keyedReducer,
          scopeKey: #items,
          getStates: (s) => s.items,
          setStates: (s, m) => s.copyWith(items: m),
          extractAction: (a) => a is _KeyedWrap ? (a.id, a.action) : null,
          embedAction: _KeyedWrap.new,
        );
  }

  @override
  FlowTransition<_ParentState, _ParentAction, String> reduce(
    _ParentState state,
    _ParentAction action,
  ) =>
      _reducer(state, action);
}

void main() {
  group('FlowBloc, ExplicitFlowBloc, and State typedefs', () {
    blocTest<_SimpleCounterBloc, int>(
      'FlowBloc supports initialAction and standard blocTest',
      build: () => _SimpleCounterBloc(
        initialAction: const _Inc(),
        transformer: sequential(),
      ),
      act: (bloc) => bloc
        ..add(const _Inc())
        ..add(const _Dec()),
      expect: () => [1, 2, 1],
    );

    test('ExplicitFlowBloc handles registered flows and throws StateError on unregistered',
        () async {
      final bloc = _StrictCustomBloc(initialAction: const _Inc());
      await expectLater(bloc.stream, emits(1));

      expect(
        () => bloc.add(const _UnhandledAction()),
        throwsA(isA<StateError>()),
      );
      await bloc.close();
    });

    blocTest<_MixinOnlyBloc, int>(
      'StateFlowMixin works standalone on any Bloc',
      build: _MixinOnlyBloc.new,
      act: (bloc) => bloc.add(const _Inc()),
      expect: () => [11],
    );
  });

  group('FlowStateExtension & FlowTransitionExtension', () {
    test('chains mapState, andEffect, and andPresent cleanly', () {
      final transition = 1
          .pure<String, String>()
          .mapState((s) => s + 1)
          .andEffect(const Effect.send('next'))
          .andPresent('toast');

      expect(transition.$1, equals(2));
      expect(transition.$2, isA<MergeEffect<String, String>>());
      expect((transition.$2 as MergeEffect<String, String>).effects, hasLength(2));
    });

    test('combinedWith chains reducers and merges effects', () {
      FlowTransition<int, String, String> r1(int s, String a) =>
          (s + 1).withEffect(const Effect.send('from1'));
      FlowTransition<int, String, String> r2(int s, String a) => (s * 10).present('from2');

      final combined = r1.combinedWith(r2);
      final (next, eff) = combined(1, 'go');
      expect(next, equals(20));
      expect(eff, isA<MergeEffect<String, String>>());
    });
  });

  group('Concurrency, Transformers, and FlowObserverMixin', () {
    BlocObserver? previousObserver;

    setUp(() {
      previousObserver = Bloc.observer;
    });

    tearDown(() {
      final previous = previousObserver;
      if (previous != null) Bloc.observer = previous;
    });

    test('debounceRestartable debounces and cancels previous CancelToken (0ms fake_async)', () {
      fakeAsync((async) {
        final tokens = <String, CancelToken>{};
        final bloc = _AsyncFlowBloc(onSearchStarted: (q, t) => tokens[q] = t);
        final effects = <String>[];
        final sub = bloc.presentation.listen(effects.add);

        // Rapid typing: 'a' is debounced away by 'ab'.
        bloc.add(const _Search('a'));
        async.elapse(const Duration(milliseconds: 100));
        bloc.add(const _Search('ab'));
        async.elapse(const Duration(milliseconds: 200));
        async.flushMicrotasks();

        expect(tokens.keys, equals(['ab']));
        expect(tokens['ab']!.isCancelled, isFalse);

        // New search arrives while 'ab' effect (350ms) is still in flight -> cancels 'ab'!
        async.elapse(const Duration(milliseconds: 50));
        bloc.add(const _Search('abc'));
        async.elapse(const Duration(milliseconds: 200));
        async.flushMicrotasks();

        expect(tokens['ab']!.isCancelled, isTrue);
        expect(tokens.containsKey('abc'), isTrue);

        // Let 'abc' finish (350ms).
        async.elapse(const Duration(milliseconds: 350));
        async.flushMicrotasks();

        expect(bloc.state, contains('result:abc'));
        expect(bloc.state, isNot(contains('result:ab')));
        expect(effects, equals(['found:abc']));

        sub.cancel();
        bloc.close();
      });
    });

    test('droppable drops duplicate events BEFORE reduce runs', () async {
      final completer = Completer<void>();
      final bloc = _AsyncFlowBloc(submitCompleter: completer);

      bloc
        ..add(const _Submit(1))
        ..add(const _Submit(2))
        ..add(const _Submit(3));

      await Future<void>.delayed(Duration.zero);
      expect(bloc.submitReduceCalls, equals(1));

      completer.complete();
      await expectLater(bloc.stream, emitsThrough(equals(['submitting:1', 'submitted:1'])));
      expect(bloc.submitReduceCalls, equals(1));
      await bloc.close();
    });

    test('sequential processes events strictly in order', () {
      fakeAsync((async) {
        final bloc = _AsyncFlowBloc(sequentialDelay: const Duration(milliseconds: 50));

        bloc
          ..add(const _SequentialStep('A'))
          ..add(const _SequentialStep('B'));

        async.elapse(const Duration(milliseconds: 200));
        async.flushMicrotasks();

        expect(bloc.state, equals(['start:A', 'end:A', 'start:B', 'end:B']));
        bloc.close();
      });
    });

    test('EventTransformerExtension.throttled limits rapid events (0ms fake_async)', () {
      fakeAsync((async) {
        final bloc = _AsyncFlowBloc();
        bloc
          ..add(const _ThrottledTap(1))
          ..add(const _ThrottledTap(2));
        async.elapse(const Duration(milliseconds: 50));
        bloc.add(const _ThrottledTap(3));
        async.elapse(const Duration(milliseconds: 150));
        bloc.add(const _ThrottledTap(4));
        async.flushMicrotasks();

        expect(bloc.state, equals(['tap:1', 'tap:4']));
        bloc.close();
      });
    });

    test('FlowObserverMixin receives onPresentation and onEffectCompleted (success/failure)',
        () async {
      final observer = _RecordingObserver();
      Bloc.observer = observer;

      final bloc = _AsyncFlowBloc();
      final sub = bloc.presentation.listen((_) {});

      bloc.add(const _CaughtFail());
      await expectLater(
        bloc.stream,
        emitsThrough(
          anyElement(
            allOf(
              startsWith('recovered:'),
              contains('AsyncFlow'),
              contains('Recoverable failure.'),
            ),
          ),
        ),
      );
      expect(observer.results, contains(Result.failure));

      bloc.add(const _SequentialStep('ok'));
      await expectLater(bloc.stream, emitsThrough(contains('end:ok')));
      expect(observer.results, contains(Result.success));

      // Uncaught error routes to addError -> observer.onError.
      bloc.add(const _UncaughtFail());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(observer.errors, isNotEmpty);

      await sub.cancel();
      await bloc.close();
    });
  });

  group('2-Track Hybrid Composition (.scoped / .optional / .keyed)', () {
    test('.scoped runs child first and lets parent react to DelegateAction', () async {
      final bloc = _ComposedBloc(
        modalStreamFactory: Stream<int>.empty,
        keyedStreamFactory: (_) => const Stream<int>.empty(),
      );
      final presented = <String>[];
      final sub = bloc.presentation.listen(presented.add);

      bloc.add(const _FilterWrap(_ToggleActive()));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.filter.onlyActive, isTrue);
      expect(bloc.state.log, equals(['filter:true']));
      expect(presented, equals(['filter-updated']));

      await sub.cancel();
      await bloc.close();
    });

    test('.optional cancels child Stream/RunEffect immediately on non-null -> null', () async {
      var modalStreamCancelled = false;
      final modalController = StreamController<int>(
        onCancel: () => modalStreamCancelled = true,
      );

      final bloc = _ComposedBloc(
        modalStreamFactory: () => modalController.stream,
        keyedStreamFactory: (_) => const Stream<int>.empty(),
      );

      bloc
        ..add(const _OpenModal())
        ..add(const _ModalWrap(_StartModalStream()));
      await Future<void>.delayed(Duration.zero);

      modalController.add(1);
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.modal?.ticks, equals(1));
      expect(modalStreamCancelled, isFalse);

      // Dismiss modal -> non-null -> null emits CancelScopeEffect(#modal) and cancels stream!
      bloc.add(const _CloseModal());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.modal, isNull);
      expect(modalStreamCancelled, isTrue);

      await bloc.close();
    });

    test('.keyed cancels only removed key effects and keeps surviving keys alive', () async {
      final cancelled = <String>[];
      final controllers = <String, StreamController<int>>{};
      var counter = 0;

      final bloc = _ComposedBloc(
        modalStreamFactory: Stream<int>.empty,
        keyedStreamFactory: (_) {
          final name = counter == 0 ? 'a' : 'b';
          counter++;
          final c = StreamController<int>(onCancel: () => cancelled.add(name));
          controllers[name] = c;
          return c.stream;
        },
      );

      bloc
        ..add(const _AddKeyed('a'))
        ..add(const _AddKeyed('b'))
        ..add(const _KeyedWrap('a', _StartModalStream()))
        ..add(const _KeyedWrap('b', _StartModalStream()));
      await Future<void>.delayed(Duration.zero);

      controllers['a']!.add(10);
      controllers['b']!.add(20);
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.items, equals({'a': 10, 'b': 20}));

      // Remove only 'a' -> 'a' stream is cancelled, 'b' stays alive!
      bloc.add(const _RemoveKeyed('a'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(cancelled, equals(['a']));
      expect(bloc.state.items.containsKey('a'), isFalse);

      controllers['b']!.add(25);
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.items['b'], equals(25));

      await bloc.close();
      expect(cancelled, equals(['a', 'b']));
    });

    test('2-level nested .optional cancels only inner scope while keeping outer alive', () async {
      var outerCancelled = false;
      var innerCancelled = false;
      final outerController = StreamController<int>(onCancel: () => outerCancelled = true);
      final innerController = StreamController<int>(onCancel: () => innerCancelled = true);

      final bloc = _NestedOptionalBloc(
        outerStreamFactory: () => outerController.stream,
        innerStreamFactory: () => innerController.stream,
      );

      bloc
        ..add(const _OpenOuter())
        ..add(const _OuterWrap(_StartOuterStream()))
        ..add(const _OuterWrap(_OpenInner()))
        ..add(const _OuterWrap(_InnerWrap(_StartInnerStream())));
      await Future<void>.delayed(Duration.zero);

      outerController.add(1);
      innerController.add(10);
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.outer?.outerTicks, equals(1));
      expect(bloc.state.outer?.inner?.innerTicks, equals(10));
      expect(outerCancelled, isFalse);
      expect(innerCancelled, isFalse);

      // Dismiss inner only -> inner stream is cancelled, outer stream stays alive!
      bloc.add(const _OuterWrap(_CloseInner()));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.outer, isNotNull);
      expect(bloc.state.outer?.inner, isNull);
      expect(innerCancelled, isTrue);
      expect(outerCancelled, isFalse);

      outerController.add(2);
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.outer?.outerTicks, equals(2));

      // Dismiss outer -> outer stream is cancelled too.
      bloc.add(const _CloseOuter());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.outer, isNull);
      expect(outerCancelled, isTrue);

      await bloc.close();
    });
  });

  group('error_guard boundary (CheckedException vs Error/UncheckedError)', () {
    BlocObserver? previousObserver;

    setUp(() {
      previousObserver = Bloc.observer;
    });

    tearDown(() {
      final previous = previousObserver;
      if (previous != null) Bloc.observer = previous;
    });

    test(
        'routes CheckedException to onError and escalates UncheckedError/StateError to Bloc.onError',
        () async {
      final observer = _RecordingObserver();
      Bloc.observer = observer;

      final streamController = StreamController<int>.broadcast();
      final bloc = _ErrorBoundaryBloc(() => streamController.stream);

      // 1) CheckedException in run, task, and stream -> recovered via onError/onFailure.
      bloc
        ..add(const _TriggerRunChecked())
        ..add(const _TriggerTaskChecked())
        ..add(const _StartBoundaryStream());
      await Future<void>.delayed(Duration.zero);

      streamController.addError(
        CheckedException.create(
          value: 'stream',
          prefix: 'Stream',
          errorMessage: const ErrorMessage('Recoverable stream failure.'),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state, contains('run:checked'));
      expect(bloc.state, contains('task:checked'));
      expect(bloc.state, contains('stream:checked'));
      expect(observer.errors, isEmpty);

      // 2) UncheckedError & StateError in run, task, and stream -> NEVER swallowed by onError!
      bloc
        ..add(const _TriggerRunUnchecked())
        ..add(const _TriggerTaskStateError());
      streamController.addError(
        'bad-stream'.toUncheckedError(
          prefix: 'Stream',
          errorMessage: const ErrorMessage('Invariant broken.'),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(bloc.state, isNot(contains('run:swallowed')));
      expect(bloc.state, isNot(contains('task:swallowed')));
      expect(bloc.state, isNot(contains('stream:swallowed')));
      expect(observer.errors.whereType<UncheckedError<Object?>>(), hasLength(2));
      expect(observer.errors.whereType<StateError>(), hasLength(1));

      await bloc.close();
      await streamController.close();
    });
  });
}

// ── 2-Level Nested .optional Regression Fixtures ──

final class _InnerState {
  const _InnerState({this.innerTicks = 0});
  final int innerTicks;
}

sealed class _InnerAction {
  const _InnerAction();
}

final class _StartInnerStream extends _InnerAction {
  const _StartInnerStream();
}

final class _InnerTick extends _InnerAction {
  const _InnerTick(this.value);
  final int value;
}

final class _OuterState {
  const _OuterState({this.outerTicks = 0, this.inner});
  final int outerTicks;
  final _InnerState? inner;

  _OuterState copyWith({int? outerTicks, _InnerState? inner, bool clearInner = false}) =>
      _OuterState(
        outerTicks: outerTicks ?? this.outerTicks,
        inner: clearInner ? null : (inner ?? this.inner),
      );
}

sealed class _OuterAction {
  const _OuterAction();
}

final class _StartOuterStream extends _OuterAction {
  const _StartOuterStream();
}

final class _OuterTick extends _OuterAction {
  const _OuterTick(this.value);
  final int value;
}

final class _OpenInner extends _OuterAction {
  const _OpenInner();
}

final class _CloseInner extends _OuterAction {
  const _CloseInner();
}

final class _InnerWrap extends _OuterAction {
  const _InnerWrap(this.action);
  final _InnerAction action;
}

final class _RootOptionalState {
  const _RootOptionalState({this.outer});
  final _OuterState? outer;
}

sealed class _RootOptionalAction {
  const _RootOptionalAction();
}

final class _OpenOuter extends _RootOptionalAction {
  const _OpenOuter();
}

final class _CloseOuter extends _RootOptionalAction {
  const _CloseOuter();
}

final class _OuterWrap extends _RootOptionalAction {
  const _OuterWrap(this.action);
  final _OuterAction action;
}

final class _NestedOptionalBloc extends StateFlowBloc<_RootOptionalAction, _RootOptionalState> {
  _NestedOptionalBloc({
    required Stream<int> Function() outerStreamFactory,
    required Stream<int> Function() innerStreamFactory,
  })  : _reducer = _build(outerStreamFactory, innerStreamFactory),
        super(const _RootOptionalState());

  final Reducer<_RootOptionalAction, _RootOptionalState, Object> _reducer;

  static Reducer<_RootOptionalAction, _RootOptionalState, Object> _build(
    Stream<int> Function() outerStreamFactory,
    Stream<int> Function() innerStreamFactory,
  ) {
    FlowTransition<_InnerState, _InnerAction, Object> innerReducer(
      _InnerState state,
      _InnerAction action,
    ) =>
        switch (action) {
          _StartInnerStream() => state.withEffect(
              Effect.stream(innerStreamFactory, onData: _InnerTick.new),
            ),
          _InnerTick(:final value) => _InnerState(innerTicks: value).pure(),
        };

    FlowTransition<_OuterState, _OuterAction, Object> outerCore(
      _OuterState state,
      _OuterAction action,
    ) =>
        switch (action) {
          _StartOuterStream() => state.withEffect(
              Effect.stream(outerStreamFactory, onData: _OuterTick.new),
            ),
          _OuterTick(:final value) => state.copyWith(outerTicks: value).pure(),
          _OpenInner() => state.copyWith(inner: const _InnerState()).pure(),
          _CloseInner() => state.copyWith(clearInner: true).pure(),
          _InnerWrap() => state.pure(),
        };

    final outerComposed = outerCore.optional(
      child: innerReducer,
      scopeKey: #inner,
      getState: (s) => s.inner,
      setState: (s, c) => s.copyWith(inner: c, clearInner: c == null),
      extractAction: (a) => a is _InnerWrap ? a.action : null,
      embedAction: _InnerWrap.new,
    );

    FlowTransition<_RootOptionalState, _RootOptionalAction, Object> rootCore(
      _RootOptionalState state,
      _RootOptionalAction action,
    ) =>
        switch (action) {
          _OpenOuter() => const _RootOptionalState(outer: _OuterState()).pure(),
          _CloseOuter() => const _RootOptionalState().pure(),
          _OuterWrap() => state.pure(),
        };

    return rootCore.optional(
      child: outerComposed,
      scopeKey: #outer,
      getState: (s) => s.outer,
      setState: (_, c) => _RootOptionalState(outer: c),
      extractAction: (a) => a is _OuterWrap ? a.action : null,
      embedAction: _OuterWrap.new,
    );
  }

  @override
  FlowTransition<_RootOptionalState, _RootOptionalAction, Object> reduce(
    _RootOptionalState state,
    _RootOptionalAction action,
  ) =>
      _reducer(state, action);
}

// ── error_guard Boundary Regression Fixtures ──

sealed class _BoundaryAction {
  const _BoundaryAction();
}

final class _TriggerRunChecked extends _BoundaryAction {
  const _TriggerRunChecked();
}

final class _TriggerRunUnchecked extends _BoundaryAction {
  const _TriggerRunUnchecked();
}

final class _TriggerTaskChecked extends _BoundaryAction {
  const _TriggerTaskChecked();
}

final class _TriggerTaskStateError extends _BoundaryAction {
  const _TriggerTaskStateError();
}

final class _StartBoundaryStream extends _BoundaryAction {
  const _StartBoundaryStream();
}

final class _BoundaryRecord extends _BoundaryAction {
  const _BoundaryRecord(this.entry);
  final String entry;
}

final class _ErrorBoundaryBloc extends StateFlowBloc<_BoundaryAction, List<String>> {
  _ErrorBoundaryBloc(this._streamFactory) : super(const []);

  final Stream<int> Function() _streamFactory;

  @override
  FlowTransition<List<String>, _BoundaryAction, Object> reduce(
    List<String> state,
    _BoundaryAction action,
  ) =>
      switch (action) {
        _TriggerRunChecked() => state.withEffect(
            Effect.run(
              (_) async => throw CheckedException.create(
                value: 'run',
                prefix: 'Run',
                errorMessage: const ErrorMessage('Expected failure.'),
              ),
              onError: (_, __) => const _BoundaryRecord('run:checked'),
            ),
          ),
        _TriggerRunUnchecked() => state.withEffect(
            Effect.run(
              (_) async => throw 'run'.toUncheckedError(
                prefix: 'Run',
                errorMessage: const ErrorMessage('Bug in run.'),
              ),
              onError: (_, __) => const _BoundaryRecord('run:swallowed'),
            ),
          ),
        _TriggerTaskChecked() => state.withEffect(
            Effect.task(
              (_) async => throw CheckedException.create(
                value: 'task',
                prefix: 'Task',
                errorMessage: const ErrorMessage('Expected task failure.'),
              ),
              onSuccess: (Object? _) => const _BoundaryRecord('task:ok'),
              onFailure: (_, __) => const _BoundaryRecord('task:checked'),
            ),
          ),
        _TriggerTaskStateError() => state.withEffect(
            Effect.task(
              (_) async => throw StateError('broken task invariant'),
              onSuccess: (Object? _) => const _BoundaryRecord('task:ok'),
              onFailure: (_, __) => const _BoundaryRecord('task:swallowed'),
            ),
          ),
        _StartBoundaryStream() => state.withEffect(
            Effect.stream(
              _streamFactory,
              onData: (n) => _BoundaryRecord('stream:$n'),
              onError: (e, _) => _BoundaryRecord(
                e is CheckedException ? 'stream:checked' : 'stream:swallowed',
              ),
            ),
          ),
        _BoundaryRecord(:final entry) => [...state, entry].pure(),
      };
}
