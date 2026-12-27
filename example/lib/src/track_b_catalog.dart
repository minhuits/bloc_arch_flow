import 'package:bloc_arch_flow/flutter.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Top-level pure function executed in a background isolate via `state.runInIsolate`.
String computeCatalogSummary(List<String> items) {
  if (items.isEmpty) return 'No items matched.';
  final totalChars = items.fold<int>(0, (sum, item) => sum + item.length);
  return '${items.length} items ($totalChars chars total)';
}

// ---------------------------------------------------------------------------
// Child 1: Always-present Filter Reducer (.scoped)
// ---------------------------------------------------------------------------

final class FilterState {
  const FilterState({this.onlyInStock = false});
  final bool onlyInStock;

  FilterState copyWith({bool? onlyInStock}) =>
      FilterState(onlyInStock: onlyInStock ?? this.onlyInStock);

  @override
  bool operator ==(Object other) =>
      other is FilterState && other.onlyInStock == onlyInStock;

  @override
  int get hashCode => onlyInStock.hashCode;
}

sealed class FilterAction {
  const FilterAction();
}

final class ToggleInStock extends FilterAction {
  const ToggleInStock();
}

final class FilterChangedDelegate extends FilterAction {
  const FilterChangedDelegate();
}

FlowTransition<FilterState, FilterAction, Object> filterReducer(
  FilterState state,
  FilterAction action,
) => switch (action) {
  ToggleInStock() =>
    state
        .copyWith(onlyInStock: !state.onlyInStock)
        .send(const FilterChangedDelegate()),
  FilterChangedDelegate() => state.pure(),
};

// ---------------------------------------------------------------------------
// Child 2: Optional Clear Confirmation Modal Reducer (.optional)
// ---------------------------------------------------------------------------

final class ConfirmModalState {
  const ConfirmModalState(this.message, {this.countdownRunning = false});
  final String message;
  final bool countdownRunning;

  ConfirmModalState copyWith({bool? countdownRunning}) => ConfirmModalState(
    message,
    countdownRunning: countdownRunning ?? this.countdownRunning,
  );

  @override
  bool operator ==(Object other) =>
      other is ConfirmModalState &&
      other.message == message &&
      other.countdownRunning == countdownRunning;

  @override
  int get hashCode => Object.hash(message, countdownRunning);
}

sealed class ConfirmModalAction {
  const ConfirmModalAction();
}

final class StartModalPreviewWork extends ConfirmModalAction {
  const StartModalPreviewWork();
}

final class ModalPreviewFinished extends ConfirmModalAction {
  const ModalPreviewFinished();
}

final class ConfirmModalAccepted extends ConfirmModalAction {
  const ConfirmModalAccepted();
}

final class ConfirmModalDismissed extends ConfirmModalAction {
  const ConfirmModalDismissed();
}

FlowTransition<ConfirmModalState, ConfirmModalAction, Object>
confirmModalReducer(ConfirmModalState state, ConfirmModalAction action) =>
    switch (action) {
      StartModalPreviewWork() =>
        state
            .copyWith(countdownRunning: true)
            .withEffect(
              Effect.stream(
                () => Stream<int>.periodic(
                  const Duration(seconds: 1),
                  (tick) => tick + 1,
                ).take(3),
                onData: (_) => const ModalPreviewFinished(),
              ),
            ),
      ModalPreviewFinished() => state.copyWith(countdownRunning: false).pure(),
      ConfirmModalAccepted() || ConfirmModalDismissed() => state.pure(),
    };

// ---------------------------------------------------------------------------
// Parent: Track B ExplicitFlowBloc
// ---------------------------------------------------------------------------

final class CatalogItem {
  const CatalogItem(this.id, this.name, {required this.inStock});
  final String id;
  final String name;
  final bool inStock;
}

const _allCatalogItems = [
  CatalogItem('1', 'Flutter Architecture Handbook', inStock: true),
  CatalogItem('2', 'Dart 3 Patterns Guide', inStock: true),
  CatalogItem('3', 'Async Concurrency Deep Dive', inStock: false),
  CatalogItem('4', 'Isolate Performance Cookbook', inStock: true),
];

final class CatalogState {
  const CatalogState({
    this.query = '',
    this.filter = const FilterState(),
    this.items = _allCatalogItems,
    this.connection = FlowConnectionState.none,
    this.lastResult,
    this.summary,
    this.cartCount = 0,
    this.confirmModal,
  });

  final String query;
  final FilterState filter;
  final List<CatalogItem> items;
  final FlowConnectionState connection;
  final Result? lastResult;
  final String? summary;
  final int cartCount;
  final ConfirmModalState? confirmModal;

  CatalogState copyWith({
    String? query,
    FilterState? filter,
    List<CatalogItem>? items,
    FlowConnectionState? connection,
    Result? lastResult,
    String? summary,
    int? cartCount,
    ConfirmModalState? confirmModal,
    bool clearModal = false,
    bool clearSummary = false,
  }) => CatalogState(
    query: query ?? this.query,
    filter: filter ?? this.filter,
    items: items ?? this.items,
    connection: connection ?? this.connection,
    lastResult: lastResult ?? this.lastResult,
    summary: clearSummary ? null : (summary ?? this.summary),
    cartCount: cartCount ?? this.cartCount,
    confirmModal: clearModal ? null : (confirmModal ?? this.confirmModal),
  );
}

sealed class CatalogAction {
  const CatalogAction();
}

final class QueryChanged extends CatalogAction {
  const QueryChanged(this.query);
  final String query;
}

final class SearchCompleted extends CatalogAction {
  const SearchCompleted(this.items);
  final List<CatalogItem> items;
}

final class SearchFailed extends CatalogAction {
  const SearchFailed(this.message);
  final String message;
}

final class AddToCartTapped extends CatalogAction {
  const AddToCartTapped(this.item);
  final CatalogItem item;
}

final class CartAdded extends CatalogAction {
  const CartAdded(this.itemName);
  final String itemName;
}

final class ComputeSummaryTapped extends CatalogAction {
  const ComputeSummaryTapped();
}

final class SummaryComputed extends CatalogAction {
  const SummaryComputed(this.summary);
  final String summary;
}

final class FilterActionWrapped extends CatalogAction {
  const FilterActionWrapped(this.action);
  final FilterAction action;
}

final class OpenClearModal extends CatalogAction {
  const OpenClearModal();
}

final class ConfirmModalActionWrapped extends CatalogAction {
  const ConfirmModalActionWrapped(this.action);
  final ConfirmModalAction action;
}

sealed class CatalogUiEffect {
  const CatalogUiEffect();
}

final class ShowCatalogSnackBar extends CatalogUiEffect {
  const ShowCatalogSnackBar(this.message);
  final String message;
}

/// Track B: Explicit [ExplicitFlowBloc] with per-action transformers,
/// `.scoped`/`.optional` composition, and background isolate `state.runInIsolate`.
final class CatalogBloc
    extends ExplicitFlowBloc<CatalogAction, CatalogState, CatalogUiEffect> {
  CatalogBloc({Duration debounceDuration = const Duration(milliseconds: 200)})
    : _debounceDuration = debounceDuration,
      _composed = _buildReducer(),
      super(const CatalogState());

  final Duration _debounceDuration;
  final Reducer<CatalogAction, CatalogState, CatalogUiEffect> _composed;

  static Reducer<CatalogAction, CatalogState, CatalogUiEffect>
  _buildReducer() => _coreReduce
      .scoped<FilterAction, FilterState, Object>(
        child: filterReducer,
        scopeKey: #filter,
        getState: (s) => s.filter,
        setState: (s, child) => s.copyWith(filter: child),
        extractAction: (a) => a is FilterActionWrapped ? a.action : null,
        embedAction: FilterActionWrapped.new,
      )
      .optional<ConfirmModalAction, ConfirmModalState, Object>(
        child: confirmModalReducer,
        scopeKey: #confirmModal,
        getState: (s) => s.confirmModal,
        setState: (s, child) =>
            s.copyWith(confirmModal: child, clearModal: child == null),
        extractAction: (a) => a is ConfirmModalActionWrapped ? a.action : null,
        embedAction: ConfirmModalActionWrapped.new,
      );

  @override
  void registerFlows() {
    onFlow<QueryChanged>(
      transformer: restartable<QueryChanged>().debounced(_debounceDuration),
    );
    onFlow<AddToCartTapped>(transformer: droppable());
    onFlow<ComputeSummaryTapped>(transformer: restartable());
    onFlow<SearchCompleted>();
    onFlow<SearchFailed>();
    onFlow<CartAdded>();
    onFlow<SummaryComputed>();
    onFlow<FilterActionWrapped>();
    onFlow<OpenClearModal>();
    onFlow<ConfirmModalActionWrapped>();
  }

  @override
  FlowTransition<CatalogState, CatalogAction, CatalogUiEffect> reduce(
    CatalogState state,
    CatalogAction action,
  ) => _composed(state, action);

  static FlowTransition<CatalogState, CatalogAction, CatalogUiEffect>
  _coreReduce(CatalogState state, CatalogAction action) => switch (action) {
    QueryChanged(:final query) =>
      state
          .copyWith(query: query, connection: FlowConnectionState.waiting)
          .withEffect(
            Effect.task(
              (_) async {
                await Future<void>.delayed(const Duration(milliseconds: 40));
                final lower = query.trim().toLowerCase();
                return _allCatalogItems
                    .where((item) => !state.filter.onlyInStock || item.inStock)
                    .where(
                      (item) =>
                          lower.isEmpty ||
                          item.name.toLowerCase().contains(lower),
                    )
                    .toList();
              },
              onSuccess: SearchCompleted.new,
              onFailure: (e, _) => SearchFailed(e.toString()),
            ),
          ),
    FilterActionWrapped(action: FilterChangedDelegate()) => state.send(
      QueryChanged(state.query),
    ),
    SearchCompleted(:final items) =>
      state
          .copyWith(
            items: items,
            connection: FlowConnectionState.done,
            lastResult: Result.success,
          )
          .pure(),
    SearchFailed(:final message) =>
      state
          .copyWith(
            connection: FlowConnectionState.done,
            lastResult: Result.failure,
          )
          .present(ShowCatalogSnackBar('Search failed: $message')),
    AddToCartTapped(:final item) => state.withEffect(
      Effect.task(
        (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          return item.name;
        },
        onSuccess: CartAdded.new,
        onFailure: (e, _) => SearchFailed(e.toString()),
      ),
    ),
    CartAdded(:final itemName) =>
      state
          .copyWith(cartCount: state.cartCount + 1, lastResult: Result.success)
          .present(ShowCatalogSnackBar('Added "$itemName" to cart')),
    ComputeSummaryTapped() =>
      state
          .copyWith(connection: FlowConnectionState.active)
          .runInIsolate(
            computeCatalogSummary,
            [for (final item in state.items) item.name],
            onSuccess: SummaryComputed.new,
            onFailure: (e, _) => SearchFailed(e.toString()),
          ),
    SummaryComputed(:final summary) =>
      state
          .copyWith(
            summary: summary,
            connection: FlowConnectionState.done,
            lastResult: Result.success,
          )
          .pure(),
    OpenClearModal() =>
      state
          .copyWith(
            confirmModal: const ConfirmModalState(
              'Clear search query and summary?',
            ),
          )
          .send(const ConfirmModalActionWrapped(StartModalPreviewWork())),
    ConfirmModalActionWrapped(action: ConfirmModalAccepted()) =>
      state
          .copyWith(
            query: '',
            items: _allCatalogItems,
            clearModal: true,
            clearSummary: true,
            connection: FlowConnectionState.none,
          )
          .present(const ShowCatalogSnackBar('Catalog cleared')),
    ConfirmModalActionWrapped(action: ConfirmModalDismissed()) =>
      state.copyWith(clearModal: true).pure(),
    _ => state.pure(),
  };
}

class TrackBCatalogTab extends StatelessWidget {
  const TrackBCatalogTab({
    super.key,
    this.debounceDuration = const Duration(milliseconds: 200),
  });

  final Duration debounceDuration;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CatalogBloc(debounceDuration: debounceDuration),
      child: MultiBlocListener(
        listeners: [
          PresentationListener<CatalogBloc, CatalogUiEffect>(
            listener: (context, effect) {
              switch (effect) {
                case ShowCatalogSnackBar(:final message):
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(SnackBar(content: Text(message)));
              }
            },
          ),
        ],
        child: BlocBuilder<CatalogBloc, CatalogState>(
          builder: (context, state) {
            final statusLabel = state.connection.when(
              none: () => 'Idle',
              waiting: () => 'Searching...',
              active: () => 'Computing in Isolate...',
              done: () => 'Done',
            );
            final resultLabel =
                state.lastResult?.when(
                  success: () => 'OK',
                  failure: () => 'ERR',
                ) ??
                '-';

            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('track_b_search'),
                          decoration: const InputDecoration(
                            labelText: 'Search catalog (debounced restartable)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (q) =>
                              context.sendAction<CatalogBloc, CatalogAction>(
                                QueryChanged(q),
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Chip(
                        key: const Key('track_b_cart_badge'),
                        label: Text('Cart: ${state.cartCount}'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilterChip(
                        key: const Key('track_b_in_stock'),
                        label: const Text('In-Stock Only (.scoped)'),
                        selected: state.filter.onlyInStock,
                        onSelected: (_) =>
                            context.sendAction<CatalogBloc, CatalogAction>(
                              const FilterActionWrapped(ToggleInStock()),
                            ),
                      ),
                      FilledButton.tonal(
                        key: const Key('track_b_compute'),
                        onPressed: () =>
                            context.sendAction<CatalogBloc, CatalogAction>(
                              const ComputeSummaryTapped(),
                            ),
                        child: const Text('Compute Summary (Isolate)'),
                      ),
                      OutlinedButton(
                        key: const Key('track_b_clear_modal'),
                        onPressed: () =>
                            context.sendAction<CatalogBloc, CatalogAction>(
                              const OpenClearModal(),
                            ),
                        child: const Text('Clear (.optional)'),
                      ),
                      Text(
                        '$statusLabel | $resultLabel',
                        key: const Key('track_b_status'),
                      ),
                    ],
                  ),
                  if (state.connection.isBusy) ...[
                    const SizedBox(height: 8),
                    const LinearProgressIndicator(),
                  ],
                  if (state.summary != null) ...[
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Isolate Summary: ${state.summary}',
                          key: const Key('track_b_summary'),
                        ),
                      ),
                    ),
                  ],
                  if (state.confirmModal != null) ...[
                    const SizedBox(height: 8),
                    Card(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                state.confirmModal!.message,
                                key: const Key('track_b_modal_banner'),
                              ),
                            ),
                            TextButton(
                              key: const Key('track_b_modal_dismiss'),
                              onPressed: () => context
                                  .sendAction<CatalogBloc, CatalogAction>(
                                    const ConfirmModalActionWrapped(
                                      ConfirmModalDismissed(),
                                    ),
                                  ),
                              child: const Text('Dismiss'),
                            ),
                            FilledButton(
                              key: const Key('track_b_modal_confirm'),
                              onPressed: () => context
                                  .sendAction<CatalogBloc, CatalogAction>(
                                    const ConfirmModalActionWrapped(
                                      ConfirmModalAccepted(),
                                    ),
                                  ),
                              child: const Text('Clear'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: state.items.length,
                      itemBuilder: (_, index) {
                        final item = state.items[index];
                        return ListTile(
                          title: Text(item.name),
                          subtitle: Text(
                            item.inStock ? 'In stock' : 'Out of stock',
                          ),
                          trailing: IconButton(
                            key: Key('track_b_add_${item.id}'),
                            icon: const Icon(Icons.add_shopping_cart),
                            onPressed: () =>
                                context.sendAction<CatalogBloc, CatalogAction>(
                                  AddToCartTapped(item),
                                ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
