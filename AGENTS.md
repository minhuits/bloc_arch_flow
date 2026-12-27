---
description: Common workspace rules for bloc_arch_flow Pub Workspace (architecture, Dart 3 standards, naming, error_guard, CI, and Git/tag conventions).
---

# `bloc_arch_flow` Workspace Common Rules

> Package-specific rules live in:
> - `packages/bloc_arch_flow/AGENTS.md` (pure Dart core)
> - `packages/flutter_bloc_arch_flow/AGENTS.md` (Flutter bindings)

## 1. Architecture & Workspace Principles
- **Enhance `bloc` and `flutter_bloc` — do not replace them.** Absorb MVI (buffered one-off presentation channel) and TCA (pure synchronous reducers, value effects, closure composition) strengths without reinventing `Bloc`, `BlocProvider`, `BlocBuilder`, or `MultiBlocListener`.
- **Pub Workspace Monorepo (`sdk: ">=3.6.0 <4.0.0"`):**
  - `packages/bloc_arch_flow`: Pure Dart package (`0` Flutter SDK dependencies).
  - `packages/flutter_bloc_arch_flow`: Flutter UI bindings re-exporting `bloc_arch_flow`.
  - `example`: Runnable 2-tab Flutter app demonstrating Track A and Track B.
  - `skills/bloc-arch-flow/`: User-facing Agent Skill (`SKILL.md` + `references/`) replacing `build_runner` codegen.
- **Minimal Custom Code & Dependency Hygiene:**
  - Prefer established `pub.dev` packages (`bloc`, `bloc_concurrency`, `stream_transform`, `error_guard`, `meta`, `flutter_bloc`, `nested`) and Flutter built-ins (`ConnectionState`, `AsyncSnapshot`).
  - Never add test packages (`test`, `flutter_test`, `bloc_test`, `mocktail`, `fake_async`) to runtime `dependencies`.
  - Never reintroduce `fpdart`, `build_runner`, or `freezed` requirements.
- **2-Track Hybrid Design:**
  - **Track A:** `Cubit`/`Bloc` + `PresentationMixin<P>` for simple screens.
  - **Track B:** `FlowBloc` / `ExplicitFlowBloc` / `FlowMixin` (and `StateFlow*` aliases) for pure-reducer domains.

## 2. Dart 3 & Type Safety Invariants
- **No `late` keyword** anywhere in `packages/`, `example/`, `skills/`, or documentation.
- **No `Never` type** — use `Object` for unused type parameters (e.g., `typedef StateFlowBloc<A, S> = FlowBloc<A, S, Object>;`).
- **Prefer `switch` and Pattern Matching over Multi-Branch `if-else`:**
  - Use `switch` expressions/statements with Object, Record, List, and null-check (`?`) patterns to eliminate `!` null assertions and `as` type casts in `lib/`.
  - Keep simple single boolean guards as `if` (do not write `switch (cond) { true => ..., false => ... }`).
- **Dart 3.6 Compatibility:** Do not use Dart 3.7+ wildcard parameter syntax `(_, _)` in code; use named parameters or `(_, __)` where needed.
- **Import Prefixes (`as`):** Follow Dart variable naming rules — no `_` prefix and no cryptic abbreviations (e.g., `import 'package:bloc_concurrency/bloc_concurrency.dart' as concurrency;`).

## 3. Naming Conventions
- Priority order: **1. Effective Dart → 2. Swift API Design Guidelines → 3. Java/Kotlin**.
- Omit redundant `Flow-` prefixes unless needed for disambiguation (`Result`, `Effect`, `Reducer`, `PresentationListener`, `EventTransformerExtension`, `IsolateCallbackExtension`, `BlocContextExtension`).
- Suffix all extensions with `Extension`.
- Document all public APIs with concise `///` Dartdoc comments (`public_member_api_docs`, `comment_references`).

## 4. Error Handling (`error_guard`)
- Separate recoverable failures (`Exception` / `CheckedException`) from programmer bugs (`Error` / `UncheckedError`).
- **Never swallow Dart `Error` / `UncheckedError`** (`error is! Error`); always escalate them to `Bloc.onError`.
- Always use `errorMessage:` (never the deprecated `message:` parameter) with `error_guard`.

## 5. Verification, Release & Git Rules
- **Pre-commit / Pre-release Gates:**
  1. `./scripts/publish.sh` (`--dry-run` default: runs `flutter pub get`, `dart format --set-exit-if-changed`, `dart analyze --fatal-infos --fatal-warnings`, `dart test`, `flutter test`, `example` tests, and `pub publish --dry-run` for both packages).
  2. `./scripts/coverage.sh` for combined LCOV coverage (`coverage/lcov.info`, `coverage/summary.md`).
- **Documentation Sync:** Keep root `README.md`, `README-ko.md`, `CHANGELOG.md`, `CHANGELOG-ko.md`, per-package `README.md`/`CHANGELOG.md`, and `skills/bloc-arch-flow/` synchronized on public API changes.
- **Git & Tag Conventions:**
  - Default branch: `master`.
  - Release tags follow `<package>-v<version>` (annotated): `bloc_arch_flow-v2.0.0`, `flutter_bloc_arch_flow-v2.0.0`.
  - Pushing `<package>-v*` tags triggers `.github/workflows/publish.yml` (pub.dev OIDC).
  - Never `git push`, publish to `pub.dev`, or modify remote GitHub resources unless explicitly instructed by the user.
