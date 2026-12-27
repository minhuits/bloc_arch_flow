# flutter_bloc_arch_flow

Flutter bindings for [`bloc_arch_flow`](https://github.com/minhuits/bloc_arch_flow/tree/main/packages/bloc_arch_flow) built on [`flutter_bloc`](https://pub.dev/packages/flutter_bloc) and [`nested`](https://pub.dev/packages/nested).

- Re-exports all of `package:bloc_arch_flow/bloc_arch_flow.dart`.
- **`PresentationListener<B, P>`**: `SingleChildStatefulWidget` compatible with standard `MultiBlocListener` (drains pre-mount FIFO effects and re-subscribes safely on provider swaps).
- **`ConnectionStateExtension`**: `.isBusy`, `.when`, `.maybeWhen`, `.toSnapshot`.
- **`AsyncSnapshotExtension<T>`**: `.isRefreshing`, `.when`, `.maybeWhen`, `.mapData`.
- **`BlocContextExtension`**: `context.sendAction`, `context.showBlocDialog`, `context.showBlocBottomSheet`.
- Full guide, runnable example, and Agent Skill: see the [root README](https://github.com/minhuits/bloc_arch_flow#readme).
