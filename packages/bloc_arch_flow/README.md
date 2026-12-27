# bloc_arch_flow

Pure Dart extensions for [`bloc`](https://pub.dev/packages/bloc) that absorb the strengths of **MVI** (buffered one-off presentation channels) and **TCA** (pure synchronous reducers, value-based effects, and zero-codegen closure composition) while staying 100% idiomatic to Dart 3.

- **Zero Flutter SDK dependencies** — runs in pure Dart domain modules, CLI tools, backend servers, and Flutter apps.
- **2-Track Hybrid Design**:
  - **Track A**: `Cubit` / `Bloc` + `with PresentationMixin<P>` for buffered, single-consumer one-off effects.
  - **Track B**: `FlowBloc` / `ExplicitFlowBloc` / `FlowMixin` (+ `StateFlow*` aliases) for pure synchronous `reduce(S, A) -> (S, Effect)` transitions.
- **Zero Lock-in**: No `fpdart`, no `freezed` requirement, no `build_runner` codegen, and no `Never` types.
- **Flutter Widgets**: Install [`flutter_bloc_arch_flow`](https://pub.dev/packages/flutter_bloc_arch_flow) (which re-exports `bloc_arch_flow`) for `PresentationListener`, `ConnectionStateExtension`, `AsyncSnapshotExtension`, and `BlocContextExtension`.

## Why `bloc_arch_flow`?

Enhance existing `bloc` apps incrementally without rewriting them:
- **No lost one-off effects**: Add `with PresentationMixin<P>` to any `Cubit`/`Bloc` for FIFO-buffered presentation events.
- **Pure, testable reducers**: Separate synchronous state transitions from async `Effect`s (`task`, `stream`, `run`, `merge`).
- **Explicit concurrency & auto-cancellation**: Use `ExplicitFlowBloc` to prevent forgotten `restartable`/`droppable` policies, and `.optional`/`.keyed` to auto-cancel effects when child states are dismissed.
- **Safe background isolates**: Offload CPU-heavy work via `state.runInIsolate` with transparent Web fallback.
- **When you don't need it**: For a handful of simple CRUD screens, plain `Cubit` is already enough—opt into Track A or Track B only where it pays off.

## Installation

```yaml
dependencies:
  bloc: ^9.0.0
  bloc_concurrency: ^0.3.2
  bloc_arch_flow: ^2.0.0

dev_dependencies:
  test: ^1.25.0
  bloc_test: ^10.0.0
  fake_async: ^1.3.1
```

## Quick Start

### Track A: `Cubit` + `PresentationMixin<P>`

```dart
import 'package:bloc/bloc.dart';
import 'package:bloc_arch_flow/bloc_arch_flow.dart';

final class CounterCubit extends Cubit<int> with PresentationMixin<String> {
  CounterCubit() : super(0);

  void increment() {
    final next = state + 1;
    emit(next);
    if (next % 5 == 0) emitPresentation('Milestone: $next');
  }
}
```

### Track B: `ExplicitFlowBloc` + Pure Reducer + `Effect.task`

```dart
import 'package:bloc_arch_flow/bloc_arch_flow.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';

final class SearchBloc extends ExplicitFlowBloc<SearchAction, SearchState, SearchEffect> {
  SearchBloc() : super(const SearchState());

  @override
  void registerFlows() {
    onFlow<QueryChanged>(
      transformer: restartable<QueryChanged>().debounced(const Duration(milliseconds: 250)),
    );
    onFlow<SearchCompleted>();
  }

  @override
  FlowTransition<SearchState, SearchAction, SearchEffect> reduce(
    SearchState state,
    SearchAction action,
  ) =>
      switch (action) {
        QueryChanged(:final query) => state.copyWith(query: query).withEffect(
              Effect.task(
                (token) => fetchResults(query, cancelToken: token),
                onSuccess: SearchCompleted.new,
                onFailure: (error, _) => SearchFailed(error),
              ),
            ),
        SearchCompleted(:final items) => state.copyWith(items: items).pure(),
      };
}
```

## Documentation & Agent Skill

- Full guide, reducer composition (`.scoped`, `.optional`, `.keyed`), `IsolateTask`, and v1 → v2 migration: [Repository README](https://github.com/minhuits/bloc_arch_flow#readme)
- Bundled AI Agent Skill (`SKILL.md`): [`skills/bloc-arch-flow`](https://github.com/minhuits/bloc_arch_flow/tree/master/skills/bloc-arch-flow)
