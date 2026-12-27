[한국어](CHANGELOG-ko.md) | [English](CHANGELOG.md)

---

## 2.0.2 (`bloc_arch_flow`)

### Refactor & Docs

* Extracted `FlowObserverMixin` into `packages/bloc_arch_flow/lib/src/observer.dart` so `lib/src/` forms a 100% acyclic dependency graph (zero internal circular imports).
* Added on-demand pure reducer quick guide (`skills/bloc-arch-flow/references/pure-reducer-guide.md`) with official MVI (Cycle.js, Orbit MVI), Elm, TCA, and Bloc links.

---

## 2.0.1

### Docs & Tests

* Added **"Why `bloc_arch_flow`?"** problem→solution table and progressive adoption guidance to root and package `README` files.
* Added executable ecosystem integration tests (`error_guard` boundary, persistence mixin composition, `RepositoryProvider` DI + `AsyncSnapshotExtension` + `PresentationListener` navigation).
* Enhanced `skills/bloc-arch-flow` with `references/anti-patterns.md` (capabilities/non-goals & guardrails), `references/integrations.md`, `error-guard` skill delegation, and official documentation links.

---

## 2.0.0

### Breaking Changes

* **Complete v2.0 architecture redesign around `bloc` and `flutter_bloc`:** Removed legacy `MviCubit`, `TcaBloc`, `TcaEffect`, `TcaReducer`, `LogicState`, `BlocArchMvi`, `BlocArchTca`, and the custom `test_suite` classes.
* **Pub Workspace Monorepo Split:** Separated pure-Dart `packages/bloc_arch_flow` (zero Flutter SDK dependencies) from Flutter bindings `packages/flutter_bloc_arch_flow` (re-exporting `bloc_arch_flow`).
* **Agent Skill:** Added `skills/bloc-arch-flow/SKILL.md` (with `references/patterns.md` and `references/migration-v2.md`) to provide zero-codegen AI ergonomics instead of `build_runner`.
* **Dependency hygiene:** Removed `fpdart`, `flutter_test`, `bloc_test`, and `mocktail` from runtime `dependencies`.

### Feat

* **Track A — Buffered One-Off Presentation Channel:** Added `PresentationChannel<P>` (FIFO buffering, single-consumer assert, safe drain), `PresentationSource<P>`, `PresentationMixin<P> on Closable`, and `PresentationListener` (compatible with standard `MultiBlocListener`).
* **Track B — Pure Reducers & Value Effects:** Added `FlowMixin<A, S, P>`, `FlowBloc<A, S, P>`, `ExplicitFlowBloc<A, S, P>` (explicit per-action `registerFlows()` with no implicit fallback), and `StateFlowBloc`/`ExplicitStateFlowBloc`/`StateFlowMixin` aliases (zero `Never` types).
* **Value-Based `Effect<A, P>` & `CancelToken`:** Added `none`, `send`, `present`, `run`, `task`, `stream`, `cancelScope`, `merge`, `mergedWith`, and zero-cost `extension type CancelToken`.
* **Zero-Codegen Reducer Composition (`ReducerExtension`):** Added `.combinedWith`, `.scoped`, `.optional` (auto `cancelScope` on dismiss), and `.keyed` (auto `cancelScope` on removal).
* **Background Isolate Tasks:** Added `IsolateTask<M, R>`, `callback.inIsolate`, and `state.runInIsolate` with transparent Web fallback.
* **Ergonomics & Flutter Helpers:** Added `FlowStateExtension`, `FlowTransitionExtension`, `EventTransformerExtension` (`.debounced`, `.throttled`), `debounceRestartable`, `Result`, `ConnectionStateExtension` (`.isBusy`, `.when`, `.maybeWhen`, `.toSnapshot`), `AsyncSnapshotExtension` (`.isRefreshing`, `.when`, `.maybeWhen`, `.mapData`), `FlowObserverMixin`, and `BlocContextExtension` (`sendAction`, `showBlocDialog`, `showBlocBottomSheet`).
* **Rebuilt Example App & Docs:** Replaced `example/` with a 2-tab Track A + Track B demo app (zero `fpdart`/`freezed`) and passing widget tests, plus full v2.0 documentation and migration guide.

---

## 1.1.0

### Feat

* **Introduce a new testing framework:** Added `BlocTestSuite` and dedicated test suite base classes (
  `MviCubitTestSuite`, `TcaBlocTestSuite`) to provide a more structured and declarative way of writing tests. This
  improves test maintainability and readability.
* **Add test utility mixin:** Introduced `TestSuiteUtilityMixin` with helper methods like `whenSuccessTask` and
  `whenFailureTask` to simplify mocking asynchronous operations in tests.
* **Implement specialized test functions:** Added pattern-specific test functions (`testCubitGroup`, `testSideEffect`,
  `testPureState` for MVI; `testReducer` for TCA) to clearly define the purpose of each test case and enhance test
  expressiveness.

### Refactor

* **Improve core architecture:** Refactored the internal structure of `BlocArchMvi` and `BlocArchTca` to better align
  with the new testing framework and upcoming 2.0.0 release changes.
* **Enhance type safety:** Applied more specific generic constraints to test suite classes to provide compile-time
  safety and prevent common type errors.
* **Deprecate old APIs:** Marked deprecated classes and methods with clear messages to guide users toward the new,
  improved APIs. This prepares for a breaking change in the next major release (2.0.0).

### Chore

* **Update dependencies:** Ensured compatibility with the latest versions of the `bloc` and `fpdart` packages.
* **Add documentation:** Improved documentation and code comments for all new classes and methods.

---

## 1.0.3

### Style

Refactored Dart code formatting for consistency.

### Docs

Fixed incorrect documentation.

## 1.0.2

### Style

- Updated Dart code formatting to ensure consistency across the project.

## 1.0.1

### Docs

- Updated documentation links.

## 1.0.0

- Initial release.
- Added MVI and TCA BLoC implementations.
- Included comprehensive test suites.