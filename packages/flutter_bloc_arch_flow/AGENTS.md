---
description: Package-specific rules for Flutter packages/flutter_bloc_arch_flow.
---

# `packages/flutter_bloc_arch_flow` Package Rules

Inherits all workspace rules from `../../AGENTS.md`.

## 1. Thin Flutter Layer Boundary
- **Always re-export `package:bloc_arch_flow/bloc_arch_flow.dart`** from `lib/flutter_bloc_arch_flow.dart` so Flutter consumers need only one import.
- **Do not reinvent `flutter_bloc` widgets** (`BlocProvider`, `BlocBuilder`, `BlocSelector`, `MultiBlocListener`, `context.select`).
- Keep `flutter: ">=3.27.0"` aligned with `sdk: ">=3.6.0 <4.0.0"`.
- Retain `// ignore: deprecated_member_use` on `import 'package:flutter/material.dart';` for `>=3.27.0` / `>=3.47` compatibility until the minimum Flutter SDK drops `material.dart`.

## 2. Widget & Extension Rules
- **`PresentationListener<B, P>`**:
  - Extend `SingleChildStatefulWidget` (`package:nested`) so it composes natively inside `MultiBlocListener`.
  - Handle ancestor `BlocProvider.value` swaps in `didChangeDependencies()` and bind to provider identity via `context.select<B, B>((bloc) => bloc)` when `widget.bloc == null` without rebuilding on state emissions.
- **`ConnectionStateExtension` & `AsyncSnapshotExtension<T>`**:
  - Extend Flutter's built-in `ConnectionState` and `AsyncSnapshot<T>` directly — never introduce duplicate custom enums.
  - Exclude redundant helpers already covered by Flutter built-ins or existing extensions (e.g., `isNone`, `whenOrNull`, `toWaiting`, `result`).
  - Use Dart 3 `switch` pattern matching (`AsyncSnapshot(error: final err?, ...)`, `AsyncSnapshot(data: final value?)`, `switch ((error, data))`) with **0 `!` null assertions** and **0 `as` type casts**.
- **`BlocContextExtension`**: Keep overlay helpers (`showBlocDialog`, `showBlocBottomSheet`) propagating the bloc via `BlocProvider<B>.value`.

## 3. Verification & Publish Commands
- Analyze: `dart analyze --fatal-infos --fatal-warnings`
- Test: `flutter test`
- Dry-run publish: `flutter pub publish --dry-run` (must report `0 warnings`)
- Publish order: Always publish **after** `bloc_arch_flow` of the matching version is live on `pub.dev`.
