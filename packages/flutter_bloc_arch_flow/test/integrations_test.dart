// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart';
import 'package:flutter_test/flutter_test.dart';

// --- RepositoryProvider DI + Navigator/Router + AsyncSnapshotExtension integration ---

final class _ItemRepository {
  Future<List<String>> fetchItems() async => ['Alpha', 'Beta'];
}

sealed class _CatalogAction {
  const _CatalogAction();
}

final class _LoadRequested extends _CatalogAction {
  const _LoadRequested();
}

final class _ItemsLoaded extends _CatalogAction {
  const _ItemsLoaded(this.items);
  final List<String> items;
}

final class _LoadFailed extends _CatalogAction {
  const _LoadFailed(this.error, this.stackTrace);
  final Object error;
  final StackTrace stackTrace;
}

final class _ItemTapped extends _CatalogAction {
  const _ItemTapped(this.item);
  final String item;
}

sealed class _CatalogNavEffect {
  const _CatalogNavEffect();
}

final class _OpenItemDetail extends _CatalogNavEffect {
  const _OpenItemDetail(this.item);
  final String item;
}

final class _CatalogBloc
    extends ExplicitFlowBloc<_CatalogAction, AsyncSnapshot<List<String>>, _CatalogNavEffect> {
  _CatalogBloc(this._repository)
      : super(
          const AsyncSnapshot<List<String>>.nothing(),
          initialAction: const _LoadRequested(),
        );

  final _ItemRepository _repository;

  @override
  void registerFlows() {
    onFlow<_LoadRequested>();
    onFlow<_ItemsLoaded>();
    onFlow<_LoadFailed>();
    onFlow<_ItemTapped>();
  }

  @override
  FlowTransition<AsyncSnapshot<List<String>>, _CatalogAction, _CatalogNavEffect> reduce(
    AsyncSnapshot<List<String>> state,
    _CatalogAction action,
  ) =>
      switch (action) {
        _LoadRequested() => state.inState(ConnectionState.waiting).withEffect(
              Effect.task(
                (_) => _repository.fetchItems(),
                onSuccess: _ItemsLoaded.new,
                onFailure: _LoadFailed.new,
              ),
            ),
        _ItemsLoaded(:final items) =>
          AsyncSnapshot<List<String>>.withData(ConnectionState.done, items).pure(),
        _LoadFailed(:final error, :final stackTrace) =>
          AsyncSnapshot<List<String>>.withError(ConnectionState.done, error, stackTrace).pure(),
        _ItemTapped(:final item) => state.present(_OpenItemDetail(item)),
      };
}

void main() {
  testWidgets(
    'RepositoryProvider DI + AsyncSnapshotExtension + PresentationListener navigation flow',
    (tester) async {
      await tester.pumpWidget(
        RepositoryProvider<_ItemRepository>(
          create: (_) => _ItemRepository(),
          child: MaterialApp(
            home: BlocProvider<_CatalogBloc>(
              create: (context) => _CatalogBloc(context.read<_ItemRepository>()),
              child: MultiBlocListener(
                listeners: [
                  PresentationListener<_CatalogBloc, _CatalogNavEffect>(
                    listener: (context, effect) => switch (effect) {
                      _OpenItemDetail(:final item) => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => Scaffold(body: Text('Detail:$item')),
                          ),
                        ),
                    },
                  ),
                ],
                child: Scaffold(
                  body: BlocBuilder<_CatalogBloc, AsyncSnapshot<List<String>>>(
                    builder: (context, snapshot) => snapshot.when(
                      data: (items) => ListView(
                        children: [
                          for (final item in items)
                            ListTile(
                              title: Text(item),
                              onTap: () => context.sendAction<_CatalogBloc, _CatalogAction>(
                                _ItemTapped(item),
                              ),
                            ),
                        ],
                      ),
                      error: (error, _) => Text('Error:$error'),
                      loading: () => const CircularProgressIndicator(),
                      none: () => const Text('Idle'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);

      await tester.tap(find.text('Alpha'));
      await tester.pumpAndSettle();
      expect(find.text('Detail:Alpha'), findsOneWidget);
    },
  );
}
