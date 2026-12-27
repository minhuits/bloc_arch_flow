[한국어](README-ko.md) | [English](README.md)

---

# bloc_arch_flow (v2.0.1)

`bloc_arch_flow` evolves [`bloc`](https://pub.dev/packages/bloc) and [`flutter_bloc`](https://pub.dev/packages/flutter_bloc) by absorbing the best ideas from **MVI** (buffered one-off UI presentation effects) and **TCA** (pure synchronous reducers, value-based effects, and closure reducer composition) while staying 100% idiomatic to Dart 3 and Flutter.

- **Pure Dart Core (`packages/bloc_arch_flow`)**: Zero Flutter SDK dependencies (even in `dev_dependencies`). Depends only on `bloc`, `bloc_concurrency`, `error_guard`, `stream_transform`, and `meta`.
- **Thin Flutter Package (`packages/flutter_bloc_arch_flow`)**: Re-exports `bloc_arch_flow` and reuses `flutter_bloc` (`BlocProvider`, `BlocBuilder`, `BlocSelector`, `MultiBlocListener`, `context.select`) and `nested` without reinventing widgets.
- **Agent-Native Ergonomics (`skills/bloc-arch-flow`)**: Ships an Agent Skill (`SKILL.md`) instead of `build_runner` codegen — zero `.g.dart` clutter, zero `analyzer` conflicts, zero `fpdart`/`freezed` lock-in, zero `Never` types.

---

## Why `bloc_arch_flow`?

Built for existing `bloc` / `flutter_bloc` teams who want to fix recurring pain points **without rewriting their app** or migrating away from `BlocProvider`, `BlocBuilder`, `MultiBlocListener`, and `bloc_test`:

| Common `bloc` / `flutter_bloc` Pain Point | `bloc_arch_flow` Solution |
| :--- | :--- |
| One-off SnackBars/navigation pollute `State` or drop before mount | `with PresentationMixin<P>` + `PresentationListener` (FIFO buffered) |
| `ProviderNotFoundException` inside dialogs and bottom sheets | `context.showBlocDialog` / `context.showBlocBottomSheet` |
| Repetitive loading/error/refresh UI branching | `AsyncSnapshotExtension` (`.when`, `.isRefreshing`, `.mapData`) & `ConnectionStateExtension` |
| Missing `restartable`/`droppable` causing race conditions or duplicate submits | `ExplicitFlowBloc` (no implicit root fallback) + `debounceRestartable` |
| Leaked API/stream work when a modal closes or list item is removed | `.optional` / `.keyed` auto-emitting `Effect.cancelScope` |
| Heavy JSON/crypto blocking UI or crashing isolates via closure capture | `state.runInIsolate(topLevelFn, message, ...)` with Web fallback |

- **Progressive Adoption (Zero Lock-in):** Adopt on a single screen with Track A (`Cubit + PresentationMixin`), and opt into Track B (`FlowBloc` / `ExplicitFlowBloc`) only where async complexity demands it.
- **When you don't need it:** If your app is just a few simple CRUD screens with minimal one-off UI events or cancellation needs, plain `Cubit` is already enough.

---

## Packages (`bloc` vs `flutter_bloc` Separation)

| Package | Target | Dependencies |
| :--- | :--- | :--- |
| [`bloc_arch_flow`](packages/bloc_arch_flow/) | Pure Dart business logic, domain modules, CLI/server | `bloc`, `bloc_concurrency`, `error_guard`, `stream_transform`, `meta` (0 Flutter SDK deps) |
| [`flutter_bloc_arch_flow`](packages/flutter_bloc_arch_flow/) | Flutter UI layer (re-exports `bloc_arch_flow`) | `flutter`, `bloc_arch_flow`, `flutter_bloc`, `nested` |
| [`skills/bloc-arch-flow`](skills/bloc-arch-flow/SKILL.md) | AI coding assistant workflow skill | Track A/B scaffolding, `.scoped`/`.optional`/`.keyed`, Isolate, Flutter UI, tests, v1→v2 migration |

---

## Installation

### Pure Dart package / CLI / server

```yaml
dependencies:
  bloc: ^9.0.0
  bloc_concurrency: ^0.3.2
  bloc_arch_flow: ^2.0.1

dev_dependencies:
  test: ^1.25.0
  bloc_test: ^10.0.0
  fake_async: ^1.3.1
```

### Flutter app / package

```yaml
dependencies:
  bloc: ^9.0.0
  bloc_concurrency: ^0.3.2
  flutter_bloc: ^9.1.1
  flutter_bloc_arch_flow: ^2.0.1

dev_dependencies:
  flutter_test:
    sdk: flutter
  bloc_test: ^10.0.0
  fake_async: ^1.3.1
```

---

## 2-Track Hybrid Architecture Guide

Choose the lightest track that fits each feature—both share the exact same `PresentationChannel` and `flutter_bloc` ecosystem.

### Track A: Simple Screens — `Cubit` / `Bloc` + `PresentationMixin<P>`

Add buffered, single-consumer one-off UI effects (SnackBars, navigation, dialogs) to any standard `Cubit` or `Bloc` in one line. Effects emitted before a widget mounts are buffered in FIFO order and drained safely once `PresentationListener` subscribes.

```dart
import 'package:bloc_arch_flow/bloc_arch_flow.dart';
import 'package:bloc/bloc.dart';

sealed class CounterUiEffect {
  const CounterUiEffect();
}

final class ShowMilestoneSnackBar extends CounterUiEffect {
  const ShowMilestoneSnackBar(this.count);
  final int count;
}

final class CounterCubit extends Cubit<int> with PresentationMixin<CounterUiEffect> {
  CounterCubit() : super(0);

  void increment() {
    final next = state + 1;
    emit(next);
    if (next % 5 == 0) emitPresentation(ShowMilestoneSnackBar(next));
  }
}
```

Attach `PresentationListener` directly inside standard `flutter_bloc` `MultiBlocListener`, and propagate blocs across dialogs with `context.showBlocDialog`:

```dart
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart';

MultiBlocListener(
  listeners: [
    PresentationListener<CounterCubit, CounterUiEffect>(
      listener: (context, effect) => switch (effect) {
        ShowMilestoneSnackBar(:final count) =>
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Milestone reached: $count!')),
          ),
      },
    ),
  ],
  child: BlocBuilder<CounterCubit, int>(
    builder: (context, count) => Text('$count'),
  ),
);

// Safely access CounterCubit inside a dialog without ProviderNotFoundException:
await context.showBlocDialog<CounterCubit, void>(
  builder: (dialogContext) => AlertDialog(
    title: const Text('Reset?'),
    actions: [
      TextButton(
        onPressed: () {
          dialogContext.read<CounterCubit>().emit(0);
          Navigator.of(dialogContext).pop();
        },
        child: const Text('Confirm'),
      ),
    ],
  ),
);
```

---

### Track B: Complex Domains — `FlowBloc` & `ExplicitFlowBloc`

Pure synchronous reducers returning a Dart 3 Record `FlowTransition<S, A, P> = (S state, Effect<A, P> effect)`.

**3-Line Mental Model:**
1. **`reduce(state, action) -> (nextState, effect)`** computes `nextState` synchronously and describes async work as a declarative `Effect` value (never `await` inside `reduce`).
2. **`FlowMixin`** emits `nextState` first, then executes the `Effect` with automatic cancellation via `bloc_concurrency`, `CancelToken`, and `bloc.close()`.
3. **Composition combinators** wire child reducers without codegen: **`.scoped`** (always-present child), **`.optional`** (nullable child; auto-cancels on `non-null -> null`), and **`.keyed`** (`Map<K, CS>` collection; auto-cancels on key removal).

```dart
// Minimal usage: pure reduce + optional child composition
FlowTransition<S, A, P> coreReduce(S s, A a) => switch (a) {
  LoadTapped() => s.copyWith(loading: true).withEffect(Effect.task(...)),
  _ => s.pure(),
};
final composed = coreReduce.optional(child: detailReduce, scopeKey: 'detail', ...);
```

> **Further Reading:** [The Elm Architecture](https://guide.elm-lang.org/architecture/) · [The Composable Architecture (TCA)](https://github.com/pointfreeco/swift-composable-architecture) · [Bloc Core Concepts](https://bloclibrary.dev/)
> **Tip:** For day-to-day work, let your AI coding agent scaffold Track B reducers and `.scoped`/`.optional`/`.keyed` wiring with [`skills/bloc-arch-flow`](skills/bloc-arch-flow/SKILL.md) — and ask the agent for a guided walkthrough whenever you want to learn the paradigm in depth.

#### `FlowBloc` vs `ExplicitFlowBloc` (Unhandled Action Behavior)

| Class | Registration | Unhandled Action Behavior | Best For |
| :--- | :--- | :--- | :--- |
| **`FlowBloc<A, S, P>`** | Automatic root `onFlow<A>(transformer: concurrent())` | Every subtype of `A` is routed to `reduce`. | Standard pure-reducer features without per-action transformers. |
| **`ExplicitFlowBloc<A, S, P>`** | Explicit `onFlow<SubAction>(transformer: ...)` in `registerFlows()` | **No implicit root fallback** — dispatching an unregistered action throws standard `bloc` `StateError`. | Complex features where every action's concurrency policy (`restartable`, `droppable`, `sequential`) must be explicit. |
| **`FlowMixin<A, S, P>`** | Mix onto any `Bloc<A, S>` (`HydratedBloc`, `ReplayBloc`, etc.) | Call `initFlow()` or `onFlow<SubAction>()` in constructor. | Custom `Bloc` subclasses. |

*(For blocs without UI presentation effects, use `StateFlowBloc<A, S>`, `ExplicitStateFlowBloc<A, S>`, or `StateFlowMixin<A, S>` — zero `Never` types required.)*

```dart
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart';

String computeSummary(List<String> items) => '${items.length} items';

final class CatalogBloc extends ExplicitFlowBloc<CatalogAction, CatalogState, CatalogUiEffect> {
  CatalogBloc() : super(const CatalogState());

  @override
  void registerFlows() {
    onFlow<QueryChanged>(
      transformer: restartable<QueryChanged>().debounced(const Duration(milliseconds: 250)),
    );
    onFlow<AddToCartTapped>(transformer: droppable());
    onFlow<ComputeSummaryTapped>(transformer: restartable());
    onFlow<SearchCompleted>();
    onFlow<SummaryComputed>();
  }

  @override
  FlowTransition<CatalogState, CatalogAction, CatalogUiEffect> reduce(
    CatalogState state,
    CatalogAction action,
  ) =>
      switch (action) {
        QueryChanged(:final query) => state
            .copyWith(query: query, connection: ConnectionState.waiting)
            .withEffect(
              Effect.task(
                (token) => searchCatalog(query, cancelToken: token),
                onSuccess: SearchCompleted.new,
                onFailure: (e, _) => SearchFailed(e.toString()),
              ),
            ),
        ComputeSummaryTapped() => state
            .copyWith(connection: ConnectionState.active)
            .runInIsolate(
              computeSummary,
              state.itemNames,
              onSuccess: SummaryComputed.new,
              onFailure: (e, _) => SearchFailed(e.toString()),
            ),
        SearchCompleted(:final items) => state
            .copyWith(items: items, connection: ConnectionState.done)
            .pure(),
        SummaryComputed(:final summary) => state
            .copyWith(summary: summary, connection: ConnectionState.done)
            .pure(),
        _ => state.pure(),
      };
}
```

---

## Core Utilities & Extensions

### 1. Transition & Effect Ergonomics
- **`FlowStateExtension`**: `state.pure()`, `state.withEffect(effect)`, `state.send(action)`, `state.present(uiEffect)`, `state.runInIsolate(callback, message, onSuccess: ..., onFailure: ...)`
- **`FlowTransitionExtension`**: `.mapState(...)`, `.andEffect(...)`, `.andPresent(...)`
- **`Effect`**: `.none()`, `.send(action)`, `.present(uiEffect)`, `.run(body)`, `.task(work, onSuccess:, onFailure:)`, `.stream(create, onData:)`, `.cancelScope(scopeKey)`, `.merge([...])`, `.mergedWith(other)`
- **`CancelToken`**: Zero-cost `extension type` backed by `Completer<void>` (`isCancelled`, `whenCancelled`, `cancel()`).

### 2. Zero-Codegen Reducer Composition (`ReducerExtension`)
Compose pure `Reducer<A, S, P>` functions with closure combinators:
- `.combinedWith(other)` — chains reducers and merges effects.
- `.scoped(...)` — composes an always-present child reducer (child runs before parent for `DelegateAction` handling).
- `.optional(...)` — composes a nullable child reducer (parent runs first; `non-null -> null` automatically emits `Effect.cancelScope(scopeKey)` to cancel all active child effects/streams).
- `.keyed(...)` — composes a `Map<K, CS>` of child reducers (`getStates:`/`setStates:`) and cancels removed keys automatically.

### 3. Background Isolate Execution (`IsolateTask`)
Offload CPU-bound work safely using top-level/static functions (runs via `Isolate.run` on IO/mobile/desktop and transparently falls back inline on Web):
- `state.runInIsolate(topLevelFn, message, onSuccess: ..., onFailure: ...)`
- `topLevelFn.inIsolate(message, onSuccess: ..., onFailure: ...)`
- `IsolateTask(topLevelFn, message).toEffect(...)`

### 4. Lifecycle Enums, Transformers, Observer, & Context Helpers
- **`Result`** (`success`, `failure`, `.when` / `.maybeWhen`) in pure Dart `bloc_arch_flow`, plus **`ConnectionStateExtension`** (`.isBusy`, `.when`, `.maybeWhen`, `.toSnapshot`) and **`AsyncSnapshotExtension`** (`.isRefreshing`, `.when`, `.maybeWhen`, `.mapData`) in `flutter_bloc_arch_flow`.
- **`EventTransformerExtension`**: `restartable<E>().debounced(duration)`, `concurrent<E>().throttled(duration)`, and `debounceRestartable<E>(duration)`.
- **`FlowObserverMixin on BlocObserver`**: Adds `onPresentation(bloc, effect)` and `onEffectCompleted(bloc, result)` hooks.
- **`BlocContextExtension`**: `context.sendAction<B, A>(action)`, `context.showBlocDialog<B, T>(...)`, `context.showBlocBottomSheet<B, T>(...)`.

---

## Testing

Use standard `bloc_test`, `fake_async`, and `expectLater(bloc.presentation, ...)`—no custom test suite wrapper required:

```dart
test('emits buffered presentation effect', () async {
  final cubit = CounterCubit();
  for (var i = 0; i < 5; i++) {
    cubit.increment();
  }
  // Buffered before subscription — still received in FIFO order!
  await expectLater(cubit.presentation, emits(isA<ShowMilestoneSnackBar>()));
  await cubit.close();
});
```

---

## Migration Guide: v1.1.0 → v2.0.0

v2.0.0 is a clean, breaking redesign removing `fpdart`, runtime test dependencies, `Action.none` boilerplate, and the v1.1.0 1-hop reducer limitation.

| v1.1.0 | v2.0.0 |
| :--- | :--- |
| `MviCubit<Intent, State, Effect>` | `Cubit<State> with PresentationMixin<Effect>` (Track A) |
| `emitEffect(effect)` / `effects` | `emitPresentation(effect)` / `presentation` + `PresentationListener` |
| `TcaBloc<Action, State, Env>` | `FlowBloc<Action, State, UiEffect>` or `ExplicitFlowBloc<Action, State, UiEffect>` (inject dependencies via constructor) |
| `TcaReducer.pure(newState: s, action: Action.none)` | `s.pure()` (no dummy `none` action needed!) |
| `TcaEffect` (`fpdart` `TaskEither`) | `Effect.task` / `Effect.run` / `Effect.stream` |
| `parallelEffectBuilder` | `Effect.merge([...])` / `.mergedWith(...)` |
| `TcaBlocTestSuite` / `MviCubitTestSuite` | Standard `bloc_test` + `fake_async` + `expectLater(bloc.presentation, ...)` |

See [`example/`](example/) for a complete runnable 2-tab Flutter app covering both Track A and Track B.
