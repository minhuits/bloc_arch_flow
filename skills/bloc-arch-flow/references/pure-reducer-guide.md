# Pure Reducer Quick Guide (On-Demand Learning Reference)

> **Agent Rule:** Only walk through this guide when the user explicitly asks to learn or understand Track B / pure reducers. Otherwise, recommend letting the agent scaffold and wire the reducer directly.

## 1. 3-Line Concept

1. `reduce(state, action) -> (nextState, effect)` is a **pure synchronous function** that computes the next state without running async work directly.
2. Side effects (`Effect.task`, `Effect.stream`, `Effect.present`, `Effect.run`) are returned as **values** and executed by `FlowMixin` with automatic lifecycle cancellation.
3. Complex features are assembled by composing small pure reducers (`.scoped`, `.optional`, `.keyed`) instead of coupling multiple Blocs together.

## 2. Core Function Roles

| Function | Role |
| :--- | :--- |
| `reduce(state, action) -> (nextState, effect)` | Purely transitions `state` and declares what `Effect` should run next (`state.pure()`, `state.withEffect(...)`, `state.present(...)`). |
| `.scoped(...)` | Attaches an **always-present** child reducer (child runs before parent so parent can react to child delegate actions). |
| `.optional(...)` | Attaches a **nullable** child reducer (e.g. modal/sheet); when parent sets child `non-null -> null`, emits `Effect.cancelScope` automatically. |
| `.keyed(...)` | Attaches a **`Map<K, CS>` collection** of child reducers; removing a key automatically emits `Effect.cancelScope((scopeKey, key))`. |

## 3. Minimal Usage

```dart
// 1) Pure reducer returning (nextState, effect):
FlowTransition<SearchState, SearchAction, SearchEffect> reduce(
  SearchState state,
  SearchAction action,
) =>
    switch (action) {
      QueryChanged(:final query) => state.copyWith(query: query).withEffect(
            Effect.task(
              (token) => repo.search(query, cancelToken: token),
              onSuccess: SearchLoaded.new,
              onFailure: (error, _) => SearchFailed(error.toString()),
            ),
          ),
      SearchLoaded(:final items) => state.copyWith(items: items).pure(),
      SearchFailed(:final message) => state.present(ShowToast(message)),
    };

// 2) Composing an optional child reducer (auto-cancels child effects on close):
final composed = coreReduce.optional(
  child: detailReducer,
  scopeKey: 'detail',
  getState: (s) => s.detail,
  setState: (s, d) => s.copyWith(detail: d),
  extractAction: (a) => a is DetailActionWrapped ? a.child : null,
  embedAction: DetailActionWrapped.new,
);
```

## 4. Official Paradigm Guides (For Deeper Study)

- **Model-View-Intent (MVI) & One-Off Side Effects:** [Cycle.js — Model-View-Intent (André Staltz)](https://cycle.js.org/model-view-intent.html) · [Orbit MVI](https://orbit-mvi.org/)
- **Pure Reducers & Unidirectional Flow:** [The Elm Architecture (Elm Guide)](https://guide.elm-lang.org/architecture/)
- **Value Effects & Reducer Composition:** [The Composable Architecture (Point-Free)](https://github.com/pointfreeco/swift-composable-architecture)
- **Bloc Runtime & Concurrency:** [Bloc Library Official Docs](https://bloclibrary.dev/)
