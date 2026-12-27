# Flutter UI Bindings (`package:bloc_arch_flow/flutter.dart`)

Always reuse standard `flutter_bloc` widgets (`BlocProvider`, `BlocBuilder`, `BlocSelector`, `MultiBlocListener`, `context.select`) alongside the thin helpers in `bloc_arch_flow/flutter.dart`.

## 1. `PresentationListener` inside `MultiBlocListener`

`PresentationListener<B, P>` extends `SingleChildStatefulWidget` (`nested`), so it drops straight into `MultiBlocListener` without extra nesting. Pre-mount effects are buffered in FIFO order and delivered once.

```dart
MultiBlocListener(
  listeners: [
    BlocListener<CatalogBloc, CatalogState>(
      listenWhen: (prev, next) => prev.cartCount != next.cartCount,
      listener: (context, state) {
        // React to state changes if needed.
      },
    ),
    PresentationListener<CatalogBloc, CatalogEffect>(
      listener: (context, effect) => switch (effect) {
        ShowSnackBar(:final message) => ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(message)),
          ),
        NavigateToDetail(:final id) => Navigator.of(context).pushNamed('/detail/$id'),
      },
    ),
  ],
  child: const CatalogView(),
);
```

## 2. `AsyncSnapshotExtension` & `ConnectionStateExtension`

Use Flutter's built-in `AsyncSnapshot<T>` directly in Bloc state (or lift `ConnectionState` via `.toSnapshot(...)`) instead of hand-rolling custom async wrapper classes.

```dart
// Option A: State holds AsyncSnapshot<List<Item>> directly
BlocBuilder<CatalogBloc, CatalogState>(
  builder: (context, state) => Column(
    children: [
      if (state.itemsSnapshot.isRefreshing) const LinearProgressIndicator(),
      Expanded(
        child: state.itemsSnapshot.when(
          data: (items) => ItemList(items),
          error: (error, _) => ErrorRetryView(error: error),
          loading: () => const Center(child: CircularProgressIndicator()),
          none: () => const EmptySearchPrompt(),
        ),
      ),
    ],
  ),
);

// Option B: State separates ConnectionState + data + error
final snapshot = state.connection.toSnapshot(
  data: state.items,
  error: state.error,
);

// Projecting data while preserving connectionState, error, and stackTrace:
final countSnapshot = state.itemsSnapshot.mapData((items) => items.length);
```

## 3. `BlocContextExtension` (Dispatch & Overlay Propagation)

Dialogs and modal bottom sheets create a new route subtree outside the caller's `BlocProvider`. Use `showBlocDialog` and `showBlocBottomSheet` to propagate the bloc safely without `ProviderNotFoundException`:

```dart
// 1-line action dispatch
context.sendAction<CatalogBloc, CatalogAction>(const RefreshRequested());

// Dialog with automatic BlocProvider.value propagation
await context.showBlocDialog<CatalogBloc, void>(
  builder: (dialogContext) => AlertDialog(
    title: const Text('Clear cart?'),
    actions: [
      TextButton(
        onPressed: () {
          dialogContext.sendAction<CatalogBloc, CatalogAction>(const ClearCartConfirmed());
          Navigator.of(dialogContext).pop();
        },
        child: const Text('Confirm'),
      ),
    ],
  ),
);
```
