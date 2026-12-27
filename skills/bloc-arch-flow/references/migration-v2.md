# Migration Guide: `bloc_arch_flow` v1.1.0 → v2.0.0

v2.0.0 splits pure Dart (`bloc_arch_flow`) from Flutter (`flutter_bloc_arch_flow`) and removes `fpdart`, runtime test dependencies, `Action.none` boilerplate, and the v1.1.0 1-hop reducer limitation.

## Dependency Changes

```yaml
# Pure Dart package:
dependencies:
  bloc: ^9.0.0
  bloc_concurrency: ^0.3.2
  bloc_arch_flow: ^2.0.0

# Flutter app/package (re-exports bloc_arch_flow):
dependencies:
  bloc: ^9.0.0
  bloc_concurrency: ^0.3.2
  flutter_bloc: ^9.1.1
  flutter_bloc_arch_flow: ^2.0.0
```

## API Mapping

| v1.1.0 | v2.0.0 |
| :--- | :--- |
| `MviCubit<Intent, State, Effect>` | `Cubit<State> with PresentationMixin<Effect>` (Track A) |
| `emitEffect(effect)` / `effects` | `emitPresentation(effect)` / `presentation` + `PresentationListener` |
| `TcaBloc<Action, State, Env>` | `FlowBloc<Action, State, UiEffect>` or `ExplicitFlowBloc<Action, State, UiEffect>` (constructor DI) |
| `TcaReducer.pure(newState: s, action: Action.none)` | `s.pure()` (no dummy `Action.none`) |
| `TcaEffect` (`fpdart` `TaskEither`) | `Effect.task` / `Effect.run` / `Effect.stream` |
| `parallelEffectBuilder` | `Effect.merge([...])` / `effectA.mergedWith(effectB)` |
| `TcaBlocTestSuite` / `MviCubitTestSuite` | Standard `bloc_test` + `fake_async` + `expectLater(bloc.presentation, ...)` |
| `package:bloc_arch_flow/flutter.dart` (pre-monorepo draft) | `package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart` |
