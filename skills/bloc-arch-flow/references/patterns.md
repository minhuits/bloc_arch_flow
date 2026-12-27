# `bloc_arch_flow` Code Patterns & Recipes

## 1. Track A: `Cubit` + `PresentationMixin` + `PresentationListener`

```dart
import 'package:bloc/bloc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart';

sealed class CounterEffect {
  const CounterEffect();
}

final class ShowMilestone extends CounterEffect {
  const ShowMilestone(this.value);
  final int value;
}

final class CounterCubit extends Cubit<int> with PresentationMixin<CounterEffect> {
  CounterCubit() : super(0);

  void increment() {
    final next = state + 1;
    emit(next);
    if (next % 5 == 0) emitPresentation(ShowMilestone(next));
  }
}

// UI wiring inside standard MultiBlocListener:
MultiBlocListener(
  listeners: [
    PresentationListener<CounterCubit, CounterEffect>(
      listener: (context, effect) => switch (effect) {
        ShowMilestone(:final value) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reached $value!')),
        ),
      },
    ),
  ],
  child: BlocBuilder<CounterCubit, int>(
    builder: (context, count) => Text('$count'),
  ),
);
```

## 2. Track B: `ExplicitFlowBloc` + Debounce + Isolate + `AsyncSnapshot`

```dart
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart';

// Top-level pure function for safe background isolate execution:
String summarizeItems(List<String> items) => '${items.length} items';

final class SearchBloc extends ExplicitFlowBloc<SearchAction, SearchState, SearchEffect> {
  SearchBloc(this._repository) : super(const SearchState());

  final SearchRepository _repository;

  @override
  void registerFlows() {
    onFlow<QueryChanged>(
      transformer: restartable<QueryChanged>().debounced(const Duration(milliseconds: 250)),
    );
    onFlow<SummarizeTapped>(transformer: droppable());
    onFlow<SearchSucceeded>();
    onFlow<SearchFailed>();
    onFlow<SummaryReady>();
  }

  @override
  FlowTransition<SearchState, SearchAction, SearchEffect> reduce(
    SearchState state,
    SearchAction action,
  ) =>
      switch (action) {
        QueryChanged(:final query) => state
            .copyWith(
              query: query,
              results: state.results.inState(ConnectionState.waiting),
            )
            .withEffect(
              Effect.task(
                (token) => _repository.search(query, cancelToken: token),
                onSuccess: SearchSucceeded.new,
                onFailure: (error, stackTrace) => SearchFailed(error, stackTrace),
              ),
            ),
        SearchSucceeded(:final items) => state
            .copyWith(results: AsyncSnapshot.withData(ConnectionState.done, items))
            .pure(),
        SearchFailed(:final error, :final stackTrace) => state
            .copyWith(results: AsyncSnapshot.withError(ConnectionState.done, error, stackTrace))
            .present(ShowErrorToast(error.toString())),
        SummarizeTapped() => state.runInIsolate(
              summarizeItems,
              state.results.data ?? const [],
              onSuccess: SummaryReady.new,
              onFailure: (error, stackTrace) => SearchFailed(error, stackTrace),
            ),
        SummaryReady(:final summary) => state.copyWith(summary: summary).pure(),
      };
}
```

### Rendering `AsyncSnapshot<T>` with `AsyncSnapshotExtension`

```dart
Column(
  children: [
    if (state.results.isRefreshing) const LinearProgressIndicator(),
    Expanded(
      child: state.results.when(
        data: (items) => ListView(children: [for (final item in items) Text(item)]),
        error: (error, _) => Text('Error: $error'),
        loading: () => const Center(child: CircularProgressIndicator()),
        none: () => const Center(child: Text('Type to search')),
      ),
    ),
  ],
);
```

## 3. Zero-Codegen Reducer Composition (`.scoped`, `.optional`, `.keyed`)

```dart
Reducer<ParentAction, ParentState, ParentEffect> buildParentReducer() =>
    _coreReduce
        .scoped(
          child: filterReducer,
          getState: (parent) => parent.filter,
          setState: (parent, filter) => parent.copyWith(filter: filter),
          extractAction: (action) => switch (action) {
            FilterActionWrapped(:final child) => child,
            _ => null,
          },
          embedAction: FilterActionWrapped.new,
        )
        .optional(
          child: detailReducer,
          scopeKey: 'detail-sheet',
          getState: (parent) => parent.detail,
          setState: (parent, detail) => parent.copyWith(detail: detail),
          extractAction: (action) => switch (action) {
            DetailActionWrapped(:final child) => child,
            _ => null,
          },
          embedAction: DetailActionWrapped.new,
          embedPresentation: DetailEffectWrapped.new,
        )
        .keyed(
          child: itemReducer,
          scopeKey: 'item-row',
          getStates: (parent) => parent.items,
          setStates: (parent, items) => parent.copyWith(items: items),
          extractAction: (action) => switch (action) {
            ItemActionWrapped(:final id, :final child) => (id, child),
            _ => null,
          },
          embedAction: ItemActionWrapped.new,
        );
```

## 4. Deterministic Testing (`bloc_test` + `fake_async` + `emitsInOrder`)

```dart
test('debounces search and emits presentation effects in FIFO order', () {
  fakeAsync((async) {
    final bloc = SearchBloc(fakeRepository);
    expectLater(
      bloc.presentation,
      emitsInOrder([isA<ShowErrorToast>(), emitsDone]),
    );

    bloc.add(const QueryChanged('fl'));
    async.elapse(const Duration(milliseconds: 100));
    bloc.add(const QueryChanged('flutter'));
    async.elapse(const Duration(milliseconds: 250));
    async.flushMicrotasks();

    expect(bloc.state.results.hasData, isTrue);
    bloc.close();
    async.flushMicrotasks();
  });
});
```
