# Guardrails, Anti-Patterns & Package Boundaries

## 1. What `bloc_arch_flow` Can and Cannot Do

### Can Do (In Scope)
- **One-off UI effects on any `Cubit`/`Bloc`**: FIFO-buffered, single-consumer `PresentationMixin<P>` + `PresentationListener` inside standard `MultiBlocListener`.
- **Pure synchronous reducers & declarative effects**: `FlowBloc` / `ExplicitFlowBloc` / `FlowMixin` returning `(nextState, effect)` records with `Effect.task`, `Effect.stream`, `Effect.run`, `Effect.merge`, and `Effect.cancelScope`.
- **Explicit concurrency & auto-cancellation**: Delegates `restartable`, `droppable`, `sequential`, `debounced`, `throttled` to `bloc_concurrency` + `stream_transform` with immediate `CancelToken` cancellation via `emit.onEach`.
- **Zero-codegen feature composition**: `.combinedWith`, `.scoped`, `.optional` (auto `cancelScope` on `non-null -> null`), and `.keyed` (auto `cancelScope` on key removal).
- **Pure Dart & safe background isolates**: `packages/bloc_arch_flow` has 0 Flutter dependencies; `IsolateTask` / `state.runInIsolate` offloads CPU work via `Isolate.run` on IO and falls back inline on Web.
- **Flutter async UI & overlay helpers**: `ConnectionStateExtension`, `AsyncSnapshotExtension` (`.when`, `.isRefreshing`, `.mapData`), `context.sendAction`, `context.showBlocDialog`, `context.showBlocBottomSheet`.

### Cannot / Does Not Do (Intentional Non-Goals)
| Need | Not Included Here | Recommended Companion / Docs |
| :--- | :--- | :--- |
| **DI / Service Locator** | No DI container | [`RepositoryProvider`](https://bloclibrary.dev/), [`get_it`](https://pub.dev/packages/get_it), constructor injection |
| **Routing / Deep Linking** | No router | [`go_router`](https://pub.dev/packages/go_router) or Flutter `Navigator` inside `PresentationListener` |
| **State Persistence / Local DB** | No storage engine | [`hydrated_bloc`](https://pub.dev/packages/hydrated_bloc) (`HydratedMixin`), [`shared_preferences`](https://pub.dev/packages/shared_preferences), [`drift`](https://pub.dev/packages/drift) |
| **Immutable Data / JSON Codegen** | No `build_runner` | Manual Dart 3 `class`, [`freezed`](https://pub.dev/packages/freezed), [`dart_mappable`](https://pub.dev/packages/dart_mappable), or [`json_serializable`](https://pub.dev/packages/json_serializable) |
| **Structured Error Modeling** | Delegated to `error_guard` | Use the **`error-guard`** skill ([error-guard skill](https://github.com/minhuits/error_guard/tree/master/skills/error-guard)) |
| **Global Reactive Provider Graph** | Not Riverpod | Standard [`flutter_bloc`](https://bloclibrary.dev/) widget-tree scoping (`BlocProvider`) |
| **True Web Worker Multithreading** | No Web Worker pool | `runInIsolate` transparently runs inline on Web (`Future.sync`) |

---

## 2. Common Anti-Patterns & Fixes

### 1) Running `async` work directly inside `reduce()`
- **Avoid**: Calling `await repository.fetch()` or firing unawaited futures inside `reduce(state, action)`.
- **Fix**: Keep `reduce` 100% pure and synchronous; return `state.withEffect(Effect.task(...))` or `Effect.stream(...)`.

### 2) Adding a new action subtype to `ExplicitFlowBloc` without `registerFlows()`
- **Avoid**: Adding a new `SubAction` to your `sealed class` and forgetting `onFlow<SubAction>()` in `registerFlows()` — `ExplicitFlowBloc` intentionally has **no implicit root fallback**, so dispatching it throws `StateError`.
- **Fix**: Register every handled subtype (and its concurrency transformer) in `registerFlows()`.

### 3) Capturing `this` or `Bloc` inside `runInIsolate` / `IsolateTask`
- **Avoid**: Passing an instance method or closure that captures `this`, `Bloc`, or a `StreamController` to an isolate (crashes with `Illegal argument in isolate message`).
- **Fix**: Extract a **top-level or `static` pure function** taking only sendable data `M`:
  `state.runInIsolate(topLevelParseFn, rawJson, onSuccess: ..., onFailure: ...)`.

### 4) Expecting `onFailure` / `onError` to swallow Dart `Error` / `UncheckedError`
- **Avoid**: Throwing `StateError` or `error_guard` `UncheckedError` for expected business failures and expecting `Effect.task(onFailure: ...)` to catch it.
- **Fix**: Delegate `CheckedException` vs `UncheckedError` authoring to the **`error-guard`** skill; in `bloc_arch_flow`, `CheckedException` routes to `onFailure` while `Error`/`UncheckedError` always escalates to `Bloc.onError`.

### 5) Using `AsyncSnapshot<T?>` (nullable `T`) with `AsyncSnapshotExtension.when`
- **Avoid**: Treating `AsyncSnapshot<int?>.withData(ConnectionState.done, null)` as `data` — Flutter defines `hasData` as `data != null`, so `null` data falls through to `loading()`.
- **Fix**: Prefer non-nullable `T` in `AsyncSnapshot<T>`, or represent empty results explicitly (e.g. empty list `[]` or a dedicated state type).

### 6) Setting `Bloc.observer` after constructing a Bloc in tests
- **Avoid**: Creating `final bloc = MyBloc();` and then assigning `Bloc.observer = testObserver;` (`BlocBase` caches `Bloc.observer` in its constructor).
- **Fix**: Always assign `Bloc.observer` **before** instantiating the bloc under test, and restore the original observer in `addTearDown`.
