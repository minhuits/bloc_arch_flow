# Changelog

## 2.0.0

* Complete pure-Dart v2.0 redesign around `package:bloc` with zero Flutter SDK dependencies.
* Added `PresentationChannel`, `PresentationSource`, and `PresentationMixin` (Track A).
* Added `FlowMixin`, `FlowBloc`, `ExplicitFlowBloc`, `StateFlowBloc`, `ExplicitStateFlowBloc`, `StateFlowMixin`, `Effect`, `CancelToken`, `ReducerExtension` (`.combinedWith`, `.scoped`, `.optional`, `.keyed`), `IsolateTask`, `EventTransformerExtension`, `Result`, and `FlowObserverMixin` (Track B).
* Integrated `error_guard` boundary so Dart `Error` / `UncheckedError` instances are never swallowed.
