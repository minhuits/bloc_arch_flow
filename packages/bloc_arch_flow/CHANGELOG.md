# Changelog

## 2.0.2

* **Refactor:** Extracted `FlowObserverMixin` into `lib/src/observer.dart`, eliminating the last internal circular import (`presentation.dart` ↔ `flow.dart`) for a 100% acyclic `lib/src/` DAG.
* **Agent Skill:** Added on-demand pure reducer quick guide and official MVI (Cycle.js, Orbit MVI), Elm, TCA, and Bloc paradigm links to `skills/bloc-arch-flow`.

## 2.0.1

* **Docs:** Added "Why `bloc_arch_flow`?" value proposition and progressive adoption guidance to `README.md`.
* **Tests:** Added executable pure-Dart ecosystem integration tests covering `error_guard` (`CheckedException` vs `UncheckedError` escalation) and `HydratedMixin`-style persistence composition.
* **Agent Skill:** Expanded `skills/bloc-arch-flow` with capability boundaries, anti-pattern guardrails, verified integration recipes, `error-guard` skill delegation, and official documentation links.

## 2.0.0

### Breaking Changes

* **Complete pure-Dart v2.0 redesign around `package:bloc`:** Removed legacy `MviCubit`, `TcaBloc`, `TcaEffect`, `TcaReducer`, `LogicState`, `BlocArchMvi`, `BlocArchTca`, and custom `test_suite` classes.
* **Zero Flutter SDK dependencies:** Moved Flutter UI bindings into the companion `flutter_bloc_arch_flow` package so `bloc_arch_flow` is 100% pure Dart.
* **Dependency hygiene:** Removed `fpdart`, `flutter_test`, `bloc_test`, and `mocktail` from runtime `dependencies`.

### Feat

* Added Track A `PresentationChannel`, `PresentationSource`, and `PresentationMixin`.
* Added Track B `FlowMixin`, `FlowBloc`, `ExplicitFlowBloc`, `StateFlowBloc`, `ExplicitStateFlowBloc`, and `StateFlowMixin`.
* Added value-based `Effect` (`none`, `send`, `present`, `run`, `task`, `stream`, `cancelScope`, `merge`, `mergedWith`), `CancelToken`, `ReducerExtension` (`.combinedWith`, `.scoped`, `.optional`, `.keyed`), `IsolateTask`, `EventTransformerExtension`, `Result`, and `FlowObserverMixin`.
* Integrated `error_guard` boundary so Dart `Error` and `UncheckedError` instances are never swallowed.

## 1.1.0

* Introduced `BlocTestSuite`, `MviCubitTestSuite`, `TcaBlocTestSuite`, and `TestSuiteUtilityMixin`.
* Deprecated legacy APIs ahead of the v2.0.0 redesign.

## 1.0.3

* Refactored Dart formatting and fixed documentation.

## 1.0.2

* Updated Dart code formatting.

## 1.0.1

* Updated documentation links.

## 1.0.0

* Initial release with MVI and TCA BLoC implementations.
