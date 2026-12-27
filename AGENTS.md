---
description: Architecture, Dart 3 coding standards, naming, error handling, and verification rules for bloc_arch_flow.
---

# `bloc_arch_flow` Agent Rules

## 1. Architecture & Dependency Boundaries
- **Enhance `bloc` and `flutter_bloc` — do not replace them.** Absorb MVI (buffered one-off presentation channel) and TCA (pure synchronous reducers, value effects, closure composition) strengths without reinventing `Bloc`, `BlocProvider`, `BlocBuilder`, or `MultiBlocListener`.
- **Strict Pure-Dart vs. Flutter Split:**
  - `lib/bloc_arch_flow.dart` and `lib/src/**` MUST have **0** imports of `package:flutter`, `package:flutter_bloc`, or `package:nested`.
  - Flutter UI bindings (`PresentationListener`, `ConnectionStateExtension`, `AsyncSnapshotExtension`, `BlocContextExtension`) belong exclusively in `lib/flutter.dart`.
- **Flat Source Layout:** Keep core files directly under `lib/src/` (no redundant `lib/src/core/` nesting).
- **Minimal Custom Code & Dependency Hygiene:**
  - Reuse vetted `pub.dev` packages (`bloc`, `bloc_concurrency`, `stream_transform`, `error_guard`, `meta`, `flutter_bloc`, `nested`) and Flutter built-ins (`ConnectionState`, `AsyncSnapshot`) instead of duplicating types.
  - Never add test packages (`flutter_test`, `bloc_test`, `mocktail`, `fake_async`) to runtime `dependencies`.
  - Never reintroduce `fpdart` or require `freezed`.
- **2-Track Hybrid Design:**
  - **Track A:** `Cubit`/`Bloc` + `PresentationMixin<P>` for simple screens.
  - **Track B:** `FlowBloc` / `ExplicitFlowBloc` / `FlowMixin` (and `StateFlow*` aliases) for pure-reducer domains.

## 2. Dart 3 & Type Safety Invariants
- **No `late` keyword** anywhere in `lib/`, `test/`, `example/`, or documentation.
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
- Before committing, verify all gates pass in both root and `example/`:
  1. `dart format --output=none --set-exit-if-changed lib/ test/ example/lib/ example/test/`
  2. `dart analyze --fatal-infos --fatal-warnings` (root and `example/`)
  3. `flutter test` (root and `example/`)
  4. Zero `late`, zero `Never`, and zero Flutter imports in `lib/src/` and `lib/bloc_arch_flow.dart`.
- Keep `README.md`, `README-ko.md`, `CHANGELOG.md`, and `CHANGELOG-ko.md` synchronized whenever public APIs change.
- Never `git push` or perform remote GitHub writes unless explicitly instructed by the user.
