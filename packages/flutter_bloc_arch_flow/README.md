# flutter_bloc_arch_flow

Flutter bindings for [`bloc_arch_flow`](https://pub.dev/packages/bloc_arch_flow) built on [`flutter_bloc`](https://pub.dev/packages/flutter_bloc) and [`nested`](https://pub.dev/packages/nested).

- **Re-exports `bloc_arch_flow`** — one import for both pure Dart reducers/effects and Flutter UI helpers.
- **`PresentationListener<B, P>`**: `SingleChildStatefulWidget` that plugs directly into standard `MultiBlocListener`, drains pre-mount FIFO effects once, and re-subscribes safely on provider swaps.
- **`ConnectionStateExtension`**: `.isBusy`, `.when`, `.maybeWhen`, `.toSnapshot` on Flutter's built-in `ConnectionState`.
- **`AsyncSnapshotExtension<T>`**: `.isRefreshing`, `.when`, `.maybeWhen`, `.mapData` on Flutter's built-in `AsyncSnapshot<T>`.
- **`BlocContextExtension`**: `context.sendAction<B, A>`, `context.showBlocDialog<B, T>`, and `context.showBlocBottomSheet<B, T>`.

## Why `flutter_bloc_arch_flow`?

Keep 100% of your `flutter_bloc` widgets (`BlocProvider`, `BlocBuilder`, `MultiBlocListener`, `bloc_test`) and solve the most frequent Flutter Bloc friction points with zero lock-in:
- **One-off UI events without state pollution**: Drop `PresentationListener` straight into `MultiBlocListener` (drains pre-mount buffered effects once).
- **No `ProviderNotFoundException` in overlays**: Propagate blocs into dialogs and bottom sheets with `context.showBlocDialog` / `context.showBlocBottomSheet`.
- **Ergonomic async UI without custom wrapper classes**: Match Flutter's built-in `AsyncSnapshot` with `.when`, `.maybeWhen`, `.isRefreshing`, and `.mapData`.
- **Adopt incrementally**: Start with Track A (`Cubit + PresentationMixin`) on one screen, and use Track B (`ExplicitFlowBloc`) only on complex async features.

## Installation

```yaml
dependencies:
  bloc: ^9.0.0
  bloc_concurrency: ^0.3.2
  flutter_bloc: ^9.1.1
  flutter_bloc_arch_flow: ^2.0.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  bloc_test: ^10.0.0
  fake_async: ^1.3.1
```

## Quick Start

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart';

MultiBlocListener(
  listeners: [
    PresentationListener<CounterCubit, CounterUiEffect>(
      listener: (context, effect) => switch (effect) {
        ShowMilestoneSnackBar(:final count) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Milestone reached: $count!')),
        ),
      },
    ),
  ],
  child: BlocBuilder<CounterCubit, AsyncSnapshot<int>>(
    builder: (context, snapshot) => snapshot.when(
      data: (count) => Text('Count: $count'),
      error: (error, _) => Text('Error: $error'),
      loading: () => const CircularProgressIndicator(),
    ),
  ),
);
```

## Documentation & Example App

- Full 2-Track Hybrid guide and runnable 2-tab Flutter app: [Repository README](https://github.com/minhuits/bloc_arch_flow#readme)
- Bundled AI Agent Skill (`SKILL.md`): [`skills/bloc-arch-flow`](https://github.com/minhuits/bloc_arch_flow/tree/master/skills/bloc-arch-flow)
