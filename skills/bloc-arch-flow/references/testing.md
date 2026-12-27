# Testing Patterns (`bloc_test` + `fake_async`)

Do not build custom test wrappers. Combine standard `flutter_test` / `test`, `bloc_test`, and `fake_async`.

## 1. Pure Reducer Unit Tests (Zero Async, Zero Mocks)

Because `reduce(state, action)` is synchronous and returns `(S, Effect<A, P>)`, test state transitions directly:

```dart
test('QueryChanged transitions to waiting and emits RunEffect', () {
  final (nextState, effect) = bloc.reduce(
    const CatalogState(),
    const QueryChanged('flutter'),
  );
  expect(nextState.query, equals('flutter'));
  expect(effect, isA<RunEffect<CatalogAction, CatalogEffect>>());
});
```

## 2. Buffered Presentation FIFO Verification

Effects emitted before a listener attaches remain buffered in FIFO order and complete with `emitsDone` on `bloc.close()`:

```dart
test('delivers pre-subscription presentation effects in FIFO order', () async {
  final cubit = CounterCubit();
  for (var i = 0; i < 10; i++) {
    cubit.increment();
  }

  final expectation = expectLater(
    cubit.presentation,
    emitsInOrder([
      const ShowMilestone(5),
      const ShowMilestone(10),
      emitsDone,
    ]),
  );

  await cubit.close();
  await expectation;
});
```

## 3. Deterministic 0ms Debounce + `restartable` + `droppable` (`fake_async`)

```dart
test('debounces queries and cancels superseded requests deterministically', () {
  fakeAsync((async) {
    final tokens = <CancelToken>[];
    final bloc = SearchBloc((query, token) {
      tokens.add(token);
      return Future<List<String>>.value(['$query-1']);
    });

    bloc.add(const QueryChanged('fl'));
    async.elapse(const Duration(milliseconds: 100));
    bloc.add(const QueryChanged('flutter'));
    async.elapse(const Duration(milliseconds: 250));
    async.flushMicrotasks();

    expect(tokens, hasLength(1));
    expect(bloc.state.items, equals(['flutter-1']));

    bloc.close();
    async.flushMicrotasks();
  });
});
```

## 4. `CancelScopeEffect` & `Error` Escalation Verification

- **Scope cancellation**: Emit an `Effect.run(..., scopeKey: #editor)` or `.optional` child effect, then dismiss the child (`non-null -> null`) and assert `token.isCancelled == true`.
- **Error boundary**: Throw a Dart `StateError` / `UncheckedError` inside `Effect.run` or `Effect.stream` even when `onError` is provided, and verify `BlocObserver.onError` receives it (never swallowed into an action).
- **Widget tests**: Mount `PresentationListener` inside `MultiBlocListener` and verify `didChangeDependencies` re-subscribes if an ancestor `BlocProvider.value` swaps bloc instances.
