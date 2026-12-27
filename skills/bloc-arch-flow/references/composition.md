# Reducer Composition & `ExplicitFlowBloc` Recipes

Use these patterns to compose large features with zero code generation (`build_runner` is not required).

## 1. Choosing the Right Combinator (`ReducerExtension`)

| Combinator | Child Presence | Execution Order | Auto-Cancellation |
| :--- | :--- | :--- | :--- |
| `.combinedWith(other)` | Same state/action | `this` → `other` | None (merges effects) |
| `.scoped(...)` | Always present | Child → Parent (parent observes child delegate actions) | Optional `scopeKey` tag |
| `.optional(...)` | Nullable (`CS?`) | Parent → Child | Automatic `Effect.cancelScope(scopeKey)` on `non-null -> null` |
| `.keyed(...)` | Dynamic `Map<K, CS>` | Parent → Child | Automatic `Effect.cancelScope((scopeKey, removedKey))` on key removal |

## 2. `.scoped` — Always-Present Child Reducer

```dart
Reducer<ParentAction, ParentState, ParentEffect> buildParentReducer() =>
    _coreReduce.scoped<FilterAction, FilterState, Object>(
      child: filterReducer,
      getState: (parent) => parent.filter,
      setState: (parent, filter) => parent.copyWith(filter: filter),
      extractAction: (action) => switch (action) {
        FilterWrapped(:final child) => child,
        _ => null,
      },
      embedAction: FilterWrapped.new,
    );
```

## 3. `.optional` — Dismissible Child with Auto-Cancel

When the parent reducer sets the child field from non-null to `null`, `.optional` skips child execution and emits `Effect.cancelScope(scopeKey)`, cancelling all active `Effect.run` / `Effect.task` / `Effect.stream` tagged with that scope.

```dart
Reducer<ParentAction, ParentState, ParentEffect> buildEditorReducer() =>
    _coreReduce.optional<EditorAction, EditorState, EditorEffect>(
      child: editorReducer,
      scopeKey: #editor,
      getState: (parent) => parent.editor,
      setState: (parent, editor) => parent.copyWith(editor: editor),
      extractAction: (action) => switch (action) {
        EditorWrapped(:final child) => child,
        _ => null,
      },
      embedAction: EditorWrapped.new,
      embedPresentation: EditorUiEffect.new,
    );
```

## 4. `.keyed` — Dynamic Collection (`Map<K, CS>`) with Per-Item Cancel

```dart
Reducer<BoardAction, BoardState, BoardEffect> buildBoardReducer() =>
    _coreReduce.keyed<String, CardAction, CardState, CardEffect>(
      child: cardReducer,
      scopeKey: #cards,
      getStates: (parent) => parent.cards,
      setStates: (parent, cards) => parent.copyWith(cards: cards),
      extractAction: (action) => switch (action) {
        CardWrapped(:final id, :final child) => (id, child),
        _ => null,
      },
      embedAction: CardWrapped.new,
      embedPresentation: CardUiEffect.new,
    );
```

## 5. `ExplicitFlowBloc` Wiring (Avoid `late`!)

Compose the reducer via a plain constructor-initialized `final` field (never `late final`), and register every action subtype explicitly in `registerFlows()`:

```dart
final class CatalogBloc extends ExplicitFlowBloc<CatalogAction, CatalogState, CatalogEffect> {
  CatalogBloc(CatalogRepository repo)
      : _reducer = _buildReducer(repo),
        super(const CatalogState());

  final Reducer<CatalogAction, CatalogState, CatalogEffect> _reducer;

  @override
  void registerFlows() {
    onFlow<QueryChanged>(transformer: debounceRestartable(const Duration(milliseconds: 250)));
    onFlow<SubmitTapped>(transformer: concurrency.droppable());
    onFlow<FilterWrapped>();
    onFlow<EditorWrapped>();
    onFlow<SearchResponded>();
  }

  @override
  FlowTransition<CatalogState, CatalogAction, CatalogEffect> reduce(
    CatalogState state,
    CatalogAction action,
  ) =>
      _reducer(state, action);
}
```

> **Deadlock warning:** Never put `concurrency.sequential()` on a root `onFlow<A>` when using long-lived `Effect.stream` effects; subsequent `onData` actions would queue behind the active stream. Register per-action transformers on `ExplicitFlowBloc` instead.
