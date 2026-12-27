---
name: bloc-arch-flow
description: >-
  Guides designing, implementing, composing, testing, and migrating features with
  `bloc_arch_flow` (pure Dart) and `flutter_bloc_arch_flow` (Flutter). Use when
  adding Track A (`PresentationMixin`) or Track B (`FlowBloc`, `ExplicitFlowBloc`,
  `StateFlowBloc`), writing `Effect.task`/`Effect.stream` with `error_guard`
  boundaries, wiring `.scoped`/`.optional`/`.keyed` reducer composition, offloading
  work with `runInIsolate`/`IsolateTask`, integrating `PresentationListener`,
  `ConnectionStateExtension`, or `AsyncSnapshotExtension`, or migrating from v1.1.0.
---

# `bloc_arch_flow` Workflow Guide

Use this skill to scaffold idiomatic Dart 3 state management on top of `bloc` and
`flutter_bloc` without `build_runner`, `fpdart`, `freezed` lock-in, or custom test suites.

## 1. Choose the Package & Track

| Need | Package | Track / Entry Point |
| :--- | :--- | :--- |
| Pure Dart domain / CLI / server logic | `package:bloc_arch_flow/bloc_arch_flow.dart` | Pure Dart core (0 Flutter dependencies) |
| Flutter UI + Bloc integration | `package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart` | Re-exports `bloc_arch_flow` + Flutter widgets & extensions |

### Track A vs. Track B Decision
- **Track A (Simple screens, ~80%)**: Use standard `Cubit<S>` or `Bloc<A, S>` + `with PresentationMixin<P>`.
  - Best for forms, counters, detail screens needing buffered one-off SnackBars, dialogs, or navigation via `PresentationListener`.
- **Track B (Complex async / composed domains, ~20%)**:
  - `FlowBloc<A, S, P>` — automatic root `onFlow<A>(transformer: concurrent())`; implement `reduce(state, action)` only.
  - `ExplicitFlowBloc<A, S, P>` — **no implicit root fallback**; declare every `onFlow<SubAction>(transformer: ...)` in `registerFlows()` so concurrency policies (`restartable`, `droppable`, `sequential`, `debounceRestartable`) are never omitted.
  - `FlowMixin<A, S, P>` — mix onto custom `Bloc` subclasses (`HydratedBloc`, `ReplayBloc`).
  - No UI presentation effects needed? Use `StateFlowBloc<A, S>`, `ExplicitStateFlowBloc<A, S>`, or `StateFlowMixin<A, S>` (uses `Object`, never `Never`).

## 2. Core Implementation Rules

1. **Keep `reduce(S state, A action)` 100% pure and synchronous.**
   - Return Dart 3 Record transitions via `FlowStateExtension`: `state.pure()`, `state.withEffect(...)`, `state.send(action)`, `state.present(uiEffect)`, `state.runInIsolate(...)`.
   - Chain post-processing via `FlowTransitionExtension`: `.mapState(...)`, `.andEffect(...)`, `.andPresent(...)`.
2. **Use value `Effect` factories, never manual `StreamSubscription` fields.**
   - Single async request: `Effect.task((token) => ..., onSuccess: ..., onFailure: ...)`.
   - Long-lived stream: `Effect.stream(() => ..., onData: ..., onError: ..., onDone: ...)`.
   - Concurrent fan-out: `Effect.merge([...])` or `effectA.mergedWith(effectB)`.
   - Never swallow Dart `Error` / `UncheckedError` (`error_guard` boundary escalates them to `Bloc.onError`).
3. **Compose features with zero-codegen `ReducerExtension` combinators.**
   - `.combinedWith(other)` — sequential reducer chaining + merged effects.
   - `.scoped(...)` — always-present child (child runs before parent for delegate actions).
   - `.optional(...)` — nullable child; parent `non-null -> null` automatically emits `Effect.cancelScope(scopeKey)`.
   - `.keyed(...)` — `Map<K, CS>` collection; removed keys automatically emit `Effect.cancelScope((scopeKey, removedKey))`.
4. **Offload CPU-heavy work safely with `IsolateTask` / `runInIsolate`.**
   - Always extract a **top-level or static function** so closures never capture `Bloc` or `this`.
   - Call `state.runInIsolate(topLevelFn, message, onSuccess: ..., onFailure: ...)` (runs via `Isolate.run` on IO and falls back inline on Web).
5. **Wire Flutter UI with `flutter_bloc` + `flutter_bloc_arch_flow`.**
   - Place `PresentationListener<B, P>` directly inside standard `MultiBlocListener`.
   - Use `context.sendAction<B, A>(action)`, `context.showBlocDialog<B, T>(...)`, and `context.showBlocBottomSheet<B, T>(...)` across overlay boundaries.
   - Use `ConnectionStateExtension` (`isBusy`, `when`, `maybeWhen`, `toSnapshot`) and `AsyncSnapshotExtension` (`isRefreshing`, `when`, `maybeWhen`, `mapData`) instead of custom loading enums.
6. **Follow Dart 3 code hygiene.**
   - Avoid `late`, `Never`, `!` null-assertions, and `as` casts; prefer `switch` expressions with Object/Record/List/null-check (`?`) patterns.

## 3. Companion Skills & Official Docs (Delegate, Do Not Duplicate)

- **`error_guard`**: Delegate `CheckedException`/`UncheckedError`/`ErrorMessage` patterns to the dedicated **`error-guard`** skill ([error-guard skill](https://github.com/minhuits/error_guard/tree/master/skills/error-guard)); only apply the `bloc_arch_flow` boundary rule here (`Exception` → `onFailure`, `Error` → `Bloc.onError`).
- **General Dart/Flutter workflows**: When installed, delegate to official skills (`dart-use-pattern-matching`, `dart-add-unit-test`, `flutter-add-widget-test`, `flutter-setup-declarative-routing`, `dart-run-static-analysis`).
- **Companion packages without dedicated skills**: Follow official docs — [`bloc` / `flutter_bloc` / `bloc_test`](https://bloclibrary.dev/), [`bloc_concurrency`](https://pub.dev/packages/bloc_concurrency), [`stream_transform`](https://pub.dev/packages/stream_transform), [`hydrated_bloc`](https://pub.dev/packages/hydrated_bloc), [`go_router`](https://pub.dev/packages/go_router), [`get_it`](https://pub.dev/packages/get_it), [`fake_async`](https://pub.dev/packages/fake_async).
- **Pure reducer paradigm & learning guidance**: By default, scaffold and wire `reduce`/`Effect`/`.scoped`/`.optional`/`.keyed` directly for the user. Only when the user explicitly asks to learn the paradigm, walk them through the 3-line mental model (`reduce` purity → `Effect` execution/cancellation → `.scoped`/`.optional`/`.keyed` composition) and link official references: [The Elm Architecture](https://guide.elm-lang.org/architecture/), [The Composable Architecture (TCA)](https://github.com/pointfreeco/swift-composable-architecture), and [Bloc Core Concepts](https://bloclibrary.dev/).

## 4. Detailed Recipes, Guardrails & Migration References

- Read [anti-patterns.md](./references/anti-patterns.md) for what this package can/cannot do and common pitfalls (`reduce` purity, `registerFlows()` omissions, isolate closure capture, `error_guard` boundary, `AsyncSnapshot<T?>`, `Bloc.observer` test ordering).
- Read [patterns.md](./references/patterns.md) when scaffolding Track A, Track B (`ExplicitFlowBloc`), `.scoped`/`.optional`/`.keyed` composition, `IsolateTask`, Flutter `AsyncSnapshot` UI, or deterministic tests (`bloc_test` + `fake_async`).
- Read [integrations.md](./references/integrations.md) for verified `error_guard`, persistence (`HydratedMixin` pattern), `RepositoryProvider` DI, and `PresentationListener` navigation (`Navigator`/`go_router`) recipes.
- Read [migration-v2.md](./references/migration-v2.md) when migrating code from `bloc_arch_flow` v1.1.0 (`MviCubit`, `TcaBloc`, `fpdart`, `TcaBlocTestSuite`).

## 5. Verification Checklist

After implementing or refactoring a feature:
1. Run `dart analyze --fatal-infos --fatal-warnings`.
2. Confirm invariants: **0** `late`, **0** `Never`, and **0** `package:flutter` imports in pure-Dart domain packages.
3. Run `dart test` (pure Dart packages) or `flutter test` (Flutter packages).
4. Verify pure reducers directly by calling `bloc.reduce(state, action)` and inspecting the returned `(nextState, effect)` Record, plus `blocTest` / `fakeAsync` / `expectLater(bloc.presentation, emitsInOrder([...]))`.
