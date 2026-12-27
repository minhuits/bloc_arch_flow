---
name: bloc-arch-flow
description: >-
  Implements and refactors Flutter and Dart features with bloc_arch_flow v2.0
  (2-Track Hybrid architecture built on bloc and flutter_bloc). Use when creating
  or migrating Cubits with PresentationMixin, FlowBloc or ExplicitFlowBloc pure
  reducers, value-based Effects, IsolateTask background work, closure reducer
  composition (.scoped/.optional/.keyed), PresentationListener / AsyncSnapshotExtension
  UI bindings, or bloc_test + fake_async tests.
---

# `bloc_arch_flow` Development Skill

Use this skill to write idiomatic Dart 3 / Flutter code with `bloc_arch_flow` v2.0 while avoiding boilerplate, codegen (`build_runner`), and common concurrency or error-handling pitfalls.

## 1. Entry Point Selection

| Layer | Import | Rule |
| :--- | :--- | :--- |
| Pure Dart domain / BLoC logic | `package:bloc_arch_flow/bloc_arch_flow.dart` | Zero `flutter` / `flutter_bloc` / `nested` imports. |
| Flutter UI widgets & helpers | `package:bloc_arch_flow/flutter.dart` | Re-exports core + adds `PresentationListener`, `ConnectionStateExtension`, `AsyncSnapshotExtension`, `BlocContextExtension`. |

## 2. Track Selection (2-Track Hybrid)

Choose the lightest track that fits the feature:

- **Track A (`Cubit<S>` / `Bloc<E, S>` + `PresentationMixin<P>`)**: Simple screens that only need buffered, single-consumer one-off UI effects (SnackBars, navigation, dialogs) on top of standard `bloc`.
- **Track B (`FlowBloc` / `ExplicitFlowBloc` / `FlowMixin`)**: Complex domains needing pure synchronous `reduce(state, action) -> (nextState, effect)`, value-based `Effect<A, P>`, cancellation (`CancelToken`), background isolates (`runInIsolate`), or reducer composition.
  - Use **`FlowBloc<A, S, P>`** when a single root transformer (`concurrent()` by default) is sufficient.
  - Use **`ExplicitFlowBloc<A, S, P>`** when actions need distinct concurrency policies (`restartable`, `droppable`, `sequential`, `.debounced`, `.throttled`) — no implicit fallback ensures unregistered actions fail fast.
  - Use **`StateFlowBloc<A, S>`**, **`ExplicitStateFlowBloc<A, S>`**, or **`StateFlowMixin<A, S>`** when no UI presentation effect is needed (uses `Object`, never `Never`).

## 3. Core Recipes

### Track A: `Cubit` + `PresentationMixin<P>`
```dart
import 'package:bloc/bloc.dart';
import 'package:bloc_arch_flow/bloc_arch_flow.dart';

sealed class CounterEffect {
  const CounterEffect();
}

final class ShowMilestone extends CounterEffect {
  const ShowMilestone(this.count);
  final int count;
}

final class CounterCubit extends Cubit<int> with PresentationMixin<CounterEffect> {
  CounterCubit() : super(0);

  void increment() {
    final next = state + 1;
    emit(next);
    if (next % 5 == 0) emitPresentation(ShowMilestone(next));
  }
}
```

### Track B: Pure Reducer + `Effect` + `runInIsolate`
```dart
import 'package:bloc_arch_flow/bloc_arch_flow.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart' as concurrency;

// Top-level or static function required for Isolate safety.
int countMatches(List<String> items) => items.length;

final class SearchBloc extends ExplicitFlowBloc<SearchAction, SearchState, SearchEffect> {
  SearchBloc(this._search) : super(const SearchState());

  final Future<List<String>> Function(String query, CancelToken token) _search;

  @override
  void registerFlows() {
    onFlow<QueryChanged>(
      transformer: concurrency.restartable<QueryChanged>().debounced(
        const Duration(milliseconds: 250),
      ),
    );
    onFlow<SearchSucceeded>();
    onFlow<SearchFailed>();
    onFlow<CountRequested>(transformer: concurrency.restartable());
    onFlow<CountComputed>();
  }

  @override
  FlowTransition<SearchState, SearchAction, SearchEffect> reduce(
    SearchState state,
    SearchAction action,
  ) =>
      switch (action) {
        QueryChanged(:final query) => state.copyWith(query: query, isLoading: true).withEffect(
              Effect.task(
                (token) => _search(query, token),
                onSuccess: SearchSucceeded.new,
                onFailure: (error, _) => SearchFailed(error.toString()),
              ),
            ),
        SearchSucceeded(:final items) => state.copyWith(items: items, isLoading: false).pure(),
        SearchFailed(:final message) =>
          state.copyWith(isLoading: false).present(ShowSearchError(message)),
        CountRequested() => state.runInIsolate(
              countMatches,
              state.items,
              onSuccess: CountComputed.new,
              onFailure: (error, _) => SearchFailed(error.toString()),
            ),
        CountComputed(:final total) => state.copyWith(total: total).pure(),
      };
}
```

## 4. Non-Negotiable Invariants

- **Never use `late` or `Never`** — initialize fields directly or make them nullable; use `Object` for unused generic slots.
- **Prefer Dart 3 `switch` and pattern matching** over multi-branch `if-else`, avoiding `!` null assertions and `as` casts.
- **Keep `reduce` 100% pure and synchronous** — never call async APIs, mutate external state, or read `BuildContext` inside `reduce`.
- **Never swallow Dart `Error` / `UncheckedError`** — `Effect.run` / `Effect.stream` automatically route recoverable exceptions to `onError` while escalating `Error`s to `Bloc.onError`.
- **Always pass top-level or `static` functions to `IsolateTask` / `runInIsolate` / `.inIsolate`** so closures never capture the bloc instance.

## 5. Detailed References (Read On Demand)

- **Reducer composition & `ExplicitFlowBloc` wiring** (`.combinedWith`, `.scoped`, `.optional`, `.keyed`, `CancelScopeEffect`): read [composition.md](./references/composition.md).
- **Flutter UI bindings** (`PresentationListener`, `MultiBlocListener`, `ConnectionStateExtension`, `AsyncSnapshotExtension`, `BlocContextExtension`): read [flutter-ui.md](./references/flutter-ui.md).
- **Deterministic testing** (`bloc_test`, `fake_async`, `emitsInOrder`, isolate & scope cancellation): read [testing.md](./references/testing.md).

## 6. Verification Checklist

After implementing or refactoring a feature, run:
1. `dart format --output=none --set-exit-if-changed lib/ test/`
2. `dart analyze --fatal-infos --fatal-warnings`
3. `flutter test`
