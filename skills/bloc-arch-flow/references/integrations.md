# Verified Ecosystem Integration Recipes

All patterns below are verified by executable tests in:
- `packages/bloc_arch_flow/test/integrations_test.dart`
- `packages/flutter_bloc_arch_flow/test/integrations_test.dart`

## 1. `error_guard` Boundary + `ExplicitFlowBloc`

> **Skill Delegation:** For `error_guard` API details (`throwCheckedIf`, `throwUncheckedIf`, `ErrorMessage`, `CustomCheckedException`), use the dedicated **`error-guard`** skill ([error-guard skill](https://github.com/minhuits/error_guard/tree/master/skills/error-guard)).

`bloc_arch_flow` enforces a strict error boundary inside `Effect.run`, `Effect.task`, and `Effect.stream`:
- Recoverable `Exception` / `CheckedException` → routed to `onFailure` / `onError`.
- Programmer `Error` / `UncheckedError` → **never swallowed**, always escalated to `Bloc.onError`.

```dart
final class OrderBloc extends ExplicitFlowBloc<OrderAction, OrderState, String> {
  OrderBloc(this._submit) : super(const OrderState());
  final Future<String> Function(int amount) _submit;

  @override
  void registerFlows() {
    onFlow<SubmitOrder>(transformer: droppable());
    onFlow<OrderSucceeded>();
    onFlow<OrderFailed>();
  }

  @override
  FlowTransition<OrderState, OrderAction, String> reduce(
    OrderState state,
    OrderAction action,
  ) =>
      switch (action) {
        SubmitOrder(:final amount) => state.withEffect(
            Effect.task(
              (_) => _submit(amount), // CheckedException -> onFailure; UncheckedError -> Bloc.onError
              onSuccess: OrderSucceeded.new,
              onFailure: (error, _) => OrderFailed(error.toString()),
            ),
          ),
        OrderSucceeded(:final orderId) =>
          OrderState(lastOrderId: orderId).present('Order $orderId confirmed'),
        OrderFailed(:final message) => OrderState(errorMessage: message).present('Failed'),
      };
}
```

## 2. Persistence Mixin (`hydrated_bloc`) + `FlowBloc`

> Official docs: [`hydrated_bloc`](https://pub.dev/packages/hydrated_bloc) | [`bloc`](https://bloclibrary.dev/)

`FlowBloc` and `ExplicitFlowBloc` inherit directly from `Bloc<A, S>`, so persistence mixins (`HydratedMixin<S>` from `hydrated_bloc` or custom `on BlocBase<S>` storage mixins) compose with a single `with` clause:

```dart
final class ThemeBloc extends FlowBloc<ThemeAction, bool, String>
    with HydratedMixin<bool> {
  ThemeBloc() : super(false) {
    hydrate();
  }

  @override
  FlowTransition<bool, ThemeAction, String> reduce(bool state, ThemeAction action) =>
      switch (action) {
        ToggleDark() => (!state).present(!state ? 'dark' : 'light'),
      };

  @override
  bool? fromJson(Map<String, dynamic> json) => switch (json['dark']) {
        final bool dark => dark,
        _ => null,
      };

  @override
  Map<String, dynamic>? toJson(bool state) => {'dark': state};
}
```

## 3. `RepositoryProvider` DI + `AsyncSnapshotExtension` + Navigation (`Navigator` / `go_router`)

> Official docs: [`flutter_bloc`](https://bloclibrary.dev/) | [`go_router`](https://pub.dev/packages/go_router) | [`get_it`](https://pub.dev/packages/get_it)

Inject dependencies via standard `RepositoryProvider` (or `get_it`), store async screen data in Flutter's built-in `AsyncSnapshot<T>`, and handle one-off navigation inside `PresentationListener`:

```dart
RepositoryProvider<ItemRepository>(
  create: (_) => ItemRepository(),
  child: BlocProvider<CatalogBloc>(
    create: (context) => CatalogBloc(context.read<ItemRepository>()),
    child: MultiBlocListener(
      listeners: [
        PresentationListener<CatalogBloc, CatalogNavEffect>(
          listener: (context, effect) => switch (effect) {
            // Works identically with Navigator.of(context).push(...) or context.go('/items/$item')
            OpenItemDetail(:final item) => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => DetailPage(item: item)),
              ),
          },
        ),
      ],
      child: BlocBuilder<CatalogBloc, AsyncSnapshot<List<String>>>(
        builder: (context, snapshot) => snapshot.when(
          data: (items) => ListView(
            children: [
              for (final item in items)
                ListTile(
                  title: Text(item),
                  onTap: () => context.sendAction<CatalogBloc, CatalogAction>(
                    ItemTapped(item),
                  ),
                ),
            ],
          ),
          error: (error, _) => Text('Error: $error'),
          loading: () => const CircularProgressIndicator(),
          none: () => const Text('Idle'),
        ),
      ),
    ),
  ),
);
```
