# bloc_arch_flow

Pure Dart extensions for [`bloc`](https://pub.dev/packages/bloc) adding buffered one-off presentation channels (`PresentationMixin`, `PresentationChannel`), pure synchronous reducers (`FlowBloc`, `ExplicitFlowBloc`, `FlowMixin`), value-based `Effect`s, zero-codegen reducer composition (`.scoped`, `.optional`, `.keyed`), and background `IsolateTask` execution.

- **Zero Flutter SDK dependencies** (runs anywhere Dart runs: CLI, backend, domain packages, Flutter).
- For Flutter widgets and `ConnectionState`/`AsyncSnapshot` extensions, use [`flutter_bloc_arch_flow`](https://github.com/minhuits/bloc_arch_flow/tree/main/packages/flutter_bloc_arch_flow).
- Full guide, examples, and Agent Skill: see the [root README](https://github.com/minhuits/bloc_arch_flow#readme).
