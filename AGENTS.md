---
description: Architecture, Dart 3 coding standards, naming, error handling, and verification rules for the bloc_arch_flow Pub Workspace monorepo.
---

# `bloc_arch_flow` Agent Rules

## 1. Architecture & Monorepo Boundaries
- **Enhance `bloc` and `flutter_bloc` — do not replace them.** Absorb MVI (buffered one-off presentation channel) and TCA (pure synchronous reducers, value effects, closure composition) strengths without reinventing `Bloc`, `BlocProvider`, `BlocBuilder`, or `MultiBlocListener`.
- **Pub Workspace Monorepo (`sdk: >=3.6.0 <4.0.0`):**
  - `packages/bloc_arch_flow`: **Pure Dart package** with **0** `flutter`, `flutter_bloc`, or `nested` dependencies (even in `dev_dependencies` — uses `package:test` and `package:lints`).
  - `packages/flutter_bloc_arch_flow`: **Flutter package** re-exporting `bloc_arch_flow` and providing `PresentationListener`, `ConnectionStateExtension`, `AsyncSnapshotExtension`, and `BlocContextExtension`.
  - `example`: Runnable 2-tab Flutter app demonstrating Track A and Track B via `flutter_bloc_arch_flow`.
  - `skills/bloc-arch-flow/`: User-facing Agent Skill replacing `build_runner` codegen for ergonomics.
- **Flat Source Layout:** Keep core files directly under `packages/bloc_arch_flow/lib/src/` (no `core/` nesting).
- **Minimal Custom Code & Dependency Hygiene:**
  - Reuse vetted `pub.dev` packages (`bloc`, `bloc_concurrency`, `stream_transform`, `error_guard`, `meta`, `flutter_bloc`, `nested`) and Flutter built-ins (`ConnectionState`, `AsyncSnapshot`).
  - Never add test packages (`test`, `flutter_test`, `bloc_test`, `mocktail`, `fake_async`) to runtime `dependencies`.
  - Never reintroduce `fpdart`, `build_runner`, or `freezed` requirements.
- **2-Track Hybrid Design:**
  - **Track A:** `Cubit`/`Bloc` + `PresentationMixin<P>` for simple screens.
  - **Track B:** `FlowBloc` / `ExplicitFlowBloc` / `FlowMixin` (and `StateFlow*` aliases) for pure-reducer domains.

## 2. Dart 3 & Type Safety Invariants
- **No `late` keyword** anywhere in `packages/`, `example/`, `skills/`, or docs.
- **No `Never` type** — use `Object` for unused type parameters (e.g., `typedef StateFlowBloc<A, S> = FlowBloc<A, S, Object>;`).
- **Prefer `switch` and Pattern Matching over Multi-Branch `if-else`:**
  - Use `switch` expressions/statements with Object, Record, List, and null-check (`?`) patterns to avoid `!` null assertions and `as` type casts across `lib/`.
  - Keep simple single boolean guards as `if` (do not use boolean `switch (cond) { true => ..., false => ... }`).
- **Import Prefixes (`as`):** Follow standard Dart variable naming rules — no `_` prefix and no cryptic abbreviations (e.g., `import 'package:bloc_concurrency/bloc_concurrency.dart' as concurrency;`).

## 3. Naming Conventions
- Follow priority order: **1. Effective Dart → 2. Swift API Design Guidelines → 3. Java/Kotlin**.
- Omit redundant `Flow-` prefixes unless needed for disambiguation (`Result`, `Effect`, `Reducer`, `PresentationListener`, `EventTransformerExtension`, `IsolateCallbackExtension`, `BlocContextExtension`).
- Name all extensions with the `*Extension` suffix.
- Provide concise `///` Dartdoc comments on all public APIs.

## 4. Error Handling (`error_guard`)
- Distinguish recoverable exceptions (`Exception` / `CheckedException`) from programmer errors (`Error` / `UncheckedError`).
- **Never swallow Dart `Error` / `UncheckedError`** in `Effect.run`, `Effect.stream`, or `FlowMixin._executeRun` (`error is! Error`); always escalate them to `Bloc.onError`.
- Use `errorMessage:` (never the deprecated `message:` parameter) when constructing `error_guard` errors.

## 5. Verification & Git Workflow
- Before committing, verify all gates pass across every workspace package:
  1. `dart format --output=none --set-exit-if-changed packages/bloc_arch_flow/lib packages/bloc_arch_flow/test packages/flutter_bloc_arch_flow/lib packages/flutter_bloc_arch_flow/test example/lib example/test`
  2. `dart analyze --fatal-infos --fatal-warnings` in `packages/bloc_arch_flow`, `packages/flutter_bloc_arch_flow`, and `example`
  3. `dart test` in `packages/bloc_arch_flow` (pure Dart!)
  4. `flutter test` in `packages/flutter_bloc_arch_flow` and `example`
  5. Zero `late`, zero `Never`, and zero Flutter imports/dependencies in `packages/bloc_arch_flow/`.
- Keep `README.md`, `README-ko.md`, `CHANGELOG.md`, `CHANGELOG-ko.md`, package docs, and `skills/bloc-arch-flow/` synchronized whenever public APIs change.
- Never `git push` or perform remote GitHub writes unless explicitly instructed by the user.
