---
description: Package-specific rules for pure-Dart packages/bloc_arch_flow.
---

# `packages/bloc_arch_flow` Package Rules

Inherits all workspace rules from `../../AGENTS.md`.

## 1. Pure Dart Boundary (Hard Constraint)
- **Zero Flutter SDK dependencies** in both `dependencies` and `dev_dependencies` (`package:test` and `package:lints` only).
- **Zero imports** of `package:flutter`, `package:flutter_bloc`, or `package:nested` anywhere under `lib/`, `test/`, or `example/`.
- Keep `lib/src/` flat (`effect.dart`, `flow.dart`, `isolate.dart`, `isolate_runner_io.dart`, `isolate_runner_stub.dart`, `observer.dart`, `presentation.dart`, `types.dart`) — no nested `core/` folder and zero circular imports.

## 2. Core Runtime & API Rules
- **`PresentationMixin<P>`**: Constrain `on Closable implements PresentationSource<P>` (never `on BlocBase<Object?>`, which causes `conflicting_generic_interfaces` on `Cubit<T>`).
- **`PresentationChannel<P>`**: Guard invalid `maxBufferSize <= 0` and `BufferOverflowPolicy.throwError` via `error_guard` (`UncheckedError` with `errorMessage:`).
- **`Effect<A, P>` & `FlowMixin<A, S, P>`**:
  - Keep `reduce(S state, A action)` 100% pure and synchronous, returning `FlowTransition<S, A, P>`.
  - Preserve hierarchical `scopeKeys` mapping in `Effect.map` (`[scopeKey, for (final existing in scopeKeys) (scopeKey, existing)]`).
  - Never swallow `Error` / `UncheckedError` in `Effect.stream` or `FlowMixin._executeRun`.
- **`IsolateTask<M, R>`**: Keep `callback` and `message` separated as `const final class` with conditional import (`isolate_runner_stub.dart` / `isolate_runner_io.dart`) for Web safety.
- **No `FlowConnectionState`**: Do not duplicate Flutter's `ConnectionState` in pure Dart core; keep only `Result` in `lib/src/types.dart`.

## 3. Verification & Publish Commands
- Analyze: `dart analyze --fatal-infos --fatal-warnings`
- Test (pure Dart): `dart test`
- Example check: `dart run example/example.dart`
- Dry-run publish: `dart pub publish --dry-run` (must report `0 warnings`)
- Publish order: Always publish `bloc_arch_flow` **before** `flutter_bloc_arch_flow`.
