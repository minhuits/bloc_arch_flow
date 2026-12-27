// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart';
import 'package:flutter_test/flutter_test.dart';

sealed class _UiAction {
  const _UiAction();
}

final class _Increment extends _UiAction {
  const _Increment();
}

final class _TriggerToast extends _UiAction {
  const _TriggerToast(this.message);
  final String message;
}

final class _DemoBloc extends FlowBloc<_UiAction, int, String> {
  _DemoBloc({super.initialAction}) : super(0);

  @override
  FlowTransition<int, _UiAction, String> reduce(int state, _UiAction action) => switch (action) {
        _Increment() => (state + 1).pure(),
        _TriggerToast(:final message) => state.present(message),
      };
}

void main() {
  group('ConnectionStateExtension', () {
    test('isBusy is true only for waiting and active', () {
      expect(ConnectionState.none.isBusy, isFalse);
      expect(ConnectionState.waiting.isBusy, isTrue);
      expect(ConnectionState.active.isBusy, isTrue);
      expect(ConnectionState.done.isBusy, isFalse);
    });

    test('when matches all four branches exhaustively', () {
      String label(ConnectionState state) => state.when(
            none: () => 'none',
            waiting: () => 'waiting',
            active: () => 'active',
            done: () => 'done',
          );

      expect(label(ConnectionState.none), equals('none'));
      expect(label(ConnectionState.waiting), equals('waiting'));
      expect(label(ConnectionState.active), equals('active'));
      expect(label(ConnectionState.done), equals('done'));
    });

    test('maybeWhen invokes matched branch or orElse fallback', () {
      expect(
        ConnectionState.none.maybeWhen(none: () => 'empty', orElse: () => 'other'),
        equals('empty'),
      );
      expect(
        ConnectionState.waiting.maybeWhen(waiting: () => 'busy', orElse: () => 'other'),
        equals('busy'),
      );
      expect(
        ConnectionState.active.maybeWhen(active: () => 'streaming', orElse: () => 'other'),
        equals('streaming'),
      );
      expect(
        ConnectionState.done.maybeWhen(done: () => 'finished', orElse: () => 'other'),
        equals('finished'),
      );
      expect(
        ConnectionState.done.maybeWhen(waiting: () => 'busy', orElse: () => 'idle'),
        equals('idle'),
      );
    });

    test('toSnapshot lifts error, data, or empty state accurately', () {
      final trace = StackTrace.current;

      final errorSnap = ConnectionState.done.toSnapshot<int>(
        data: 42,
        error: 'boom',
        stackTrace: trace,
      );
      expect(errorSnap.connectionState, equals(ConnectionState.done));
      expect(errorSnap.hasError, isTrue);
      expect(errorSnap.error, equals('boom'));
      expect(errorSnap.stackTrace, equals(trace));

      final dataSnap = ConnectionState.active.toSnapshot<int>(data: 42);
      expect(dataSnap.connectionState, equals(ConnectionState.active));
      expect(dataSnap.hasData, isTrue);
      expect(dataSnap.data, equals(42));

      final emptySnap = ConnectionState.waiting.toSnapshot<int>();
      expect(emptySnap.connectionState, equals(ConnectionState.waiting));
      expect(emptySnap.hasData, isFalse);
      expect(emptySnap.hasError, isFalse);
    });
  });

  group('AsyncSnapshotExtension', () {
    test('isRefreshing distinguishes reload with data/error from initial loading', () {
      expect(const AsyncSnapshot<int>.nothing().isRefreshing, isFalse);
      expect(const AsyncSnapshot<int>.waiting().isRefreshing, isFalse);
      expect(const AsyncSnapshot<int>.withData(ConnectionState.done, 1).isRefreshing, isFalse);
      expect(
        const AsyncSnapshot<int>.withData(ConnectionState.waiting, 1).isRefreshing,
        isTrue,
      );
      expect(
        const AsyncSnapshot<int>.withData(ConnectionState.active, 1).isRefreshing,
        isTrue,
      );
      expect(
        const AsyncSnapshot<int>.withError(ConnectionState.waiting, 'err').isRefreshing,
        isTrue,
      );
    });

    test('when branches on error, data, none, and loading in priority order', () {
      String match(AsyncSnapshot<int> snap, {String Function()? none}) => snap.when(
            data: (value) => 'data:$value',
            error: (err, _) => 'error:$err',
            loading: () => 'loading',
            none: none,
          );

      expect(
        match(const AsyncSnapshot<int>.withError(ConnectionState.done, 'fail')),
        equals('error:fail'),
      );
      expect(
        match(const AsyncSnapshot<int>.withData(ConnectionState.waiting, 7)),
        equals('data:7'),
      );
      expect(
        match(const AsyncSnapshot<int>.nothing(), none: () => 'idle'),
        equals('idle'),
      );
      expect(
        match(const AsyncSnapshot<int>.nothing()),
        equals('loading'),
      );
      expect(
        match(const AsyncSnapshot<int>.waiting(), none: () => 'idle'),
        equals('loading'),
      );
    });

    test('maybeWhen invokes matched handler or orElse fallback', () {
      expect(
        const AsyncSnapshot<int>.withData(ConnectionState.done, 3).maybeWhen(
          data: (v) => 'v:$v',
          orElse: () => 'else',
        ),
        equals('v:3'),
      );
      expect(
        const AsyncSnapshot<int>.withError(ConnectionState.done, 'e').maybeWhen(
          error: (e, _) => 'e:$e',
          orElse: () => 'else',
        ),
        equals('e:e'),
      );
      expect(
        const AsyncSnapshot<int>.nothing().maybeWhen(
          none: () => 'none',
          orElse: () => 'else',
        ),
        equals('none'),
      );
      expect(
        const AsyncSnapshot<int>.nothing().maybeWhen(
          loading: () => 'loading',
          orElse: () => 'else',
        ),
        equals('else'),
      );
      expect(
        const AsyncSnapshot<int>.waiting().maybeWhen(
          loading: () => 'loading',
          orElse: () => 'else',
        ),
        equals('loading'),
      );
      expect(
        const AsyncSnapshot<int>.waiting().maybeWhen(
          data: (v) => 'v:$v',
          orElse: () => 'else',
        ),
        equals('else'),
      );
    });

    test('mapData transforms data while preserving connectionState, error, and stackTrace', () {
      final mappedData = const AsyncSnapshot<int>.withData(ConnectionState.active, 10)
          .mapData((value) => 'n=$value');
      expect(mappedData.connectionState, equals(ConnectionState.active));
      expect(mappedData.data, equals('n=10'));

      final trace = StackTrace.current;
      final mappedError = AsyncSnapshot<int>.withError(ConnectionState.done, 'boom', trace)
          .mapData((value) => '$value');
      expect(mappedError.connectionState, equals(ConnectionState.done));
      expect(mappedError.error, equals('boom'));
      expect(mappedError.stackTrace, equals(trace));

      final mappedWaiting = const AsyncSnapshot<int>.waiting().mapData((value) => '$value');
      expect(mappedWaiting.connectionState, equals(ConnectionState.waiting));
      expect(mappedWaiting.hasData, isFalse);
      expect(mappedWaiting.hasError, isFalse);
    });
  });

  group('PresentationListener & MultiBlocListener integration', () {
    testWidgets('drains pre-mount buffered effects once inside MultiBlocListener', (tester) async {
      final bloc = _DemoBloc(initialAction: const _TriggerToast('boot-toast'));
      addTearDown(bloc.close);
      // Allow initialAction to run and buffer before widget mounts.
      await tester.pump();

      final receivedEffects = <String>[];
      final receivedStates = <int>[];

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(
            value: bloc,
            child: MultiBlocListener(
              listeners: [
                BlocListener<_DemoBloc, int>(
                  listener: (_, state) => receivedStates.add(state),
                ),
                PresentationListener<_DemoBloc, String>(
                  listener: (_, effect) => receivedEffects.add(effect),
                ),
              ],
              child: const Scaffold(body: Text('Home')),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(receivedEffects, equals(['boot-toast']));

      bloc
        ..add(const _Increment())
        ..add(const _TriggerToast('second'));
      await tester.pump();

      expect(receivedStates, equals([1]));
      expect(receivedEffects, equals(['boot-toast', 'second']));
    });

    testWidgets('respects listenWhen predicate', (tester) async {
      final bloc = _DemoBloc();
      addTearDown(bloc.close);
      final received = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: PresentationListener<_DemoBloc, String>(
            bloc: bloc,
            listenWhen: (effect) => effect.startsWith('ok:'),
            listener: (_, effect) => received.add(effect),
            child: const SizedBox.shrink(),
          ),
        ),
      );

      bloc
        ..add(const _TriggerToast('skip:1'))
        ..add(const _TriggerToast('ok:2'));
      await tester.pump();

      expect(received, equals(['ok:2']));
    });

    testWidgets('re-subscribes on didUpdateWidget when bloc changes and cleans up on dispose',
        (tester) async {
      final blocA = _DemoBloc();
      final blocB = _DemoBloc();
      addTearDown(blocA.close);
      addTearDown(blocB.close);
      final received = <String>[];

      Widget buildApp(_DemoBloc active) => MaterialApp(
            home: PresentationListener<_DemoBloc, String>(
              bloc: active,
              listener: (_, effect) => received.add(effect),
              child: const SizedBox.shrink(),
            ),
          );

      await tester.pumpWidget(buildApp(blocA));
      blocA.add(const _TriggerToast('fromA'));
      await tester.pump();
      expect(received, equals(['fromA']));

      // Switch to blocB.
      await tester.pumpWidget(buildApp(blocB));
      blocA.add(const _TriggerToast('ignoredA'));
      blocB.add(const _TriggerToast('fromB'));
      await tester.pump();
      expect(received, equals(['fromA', 'fromB']));

      // Unmount widget -> no further callbacks delivered.
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      blocB.add(const _TriggerToast('afterDispose'));
      await tester.pump();
      expect(received, equals(['fromA', 'fromB']));
    });

    testWidgets(
      're-subscribes via didChangeDependencies when ancestor BlocProvider.value swaps bloc',
      (tester) async {
        final blocA = _DemoBloc();
        final blocB = _DemoBloc();
        addTearDown(blocA.close);
        addTearDown(blocB.close);
        final received = <String>[];
        var listenerBuilds = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: _ProviderSwapHost(
              bloc: blocA,
              onEffect: received.add,
              onBuild: () => listenerBuilds++,
            ),
          ),
        );

        blocA.add(const _TriggerToast('fromA'));
        await tester.pump();
        expect(received, equals(['fromA']));

        // State emissions on the same bloc must NOT trigger extra listener rebuilds.
        final buildsBeforeIncrement = listenerBuilds;
        blocA.add(const _Increment());
        await tester.pump();
        expect(listenerBuilds, equals(buildsBeforeIncrement));

        // Swap ancestor BlocProvider.value to blocB while PresentationListener stays in a const subtree.
        await tester.pumpWidget(
          MaterialApp(
            home: _ProviderSwapHost(
              bloc: blocB,
              onEffect: received.add,
              onBuild: () => listenerBuilds++,
            ),
          ),
        );

        blocA.add(const _TriggerToast('ignoredAfterSwap'));
        blocB.add(const _TriggerToast('fromB'));
        await tester.pump();
        expect(received, equals(['fromA', 'fromB']));
      },
    );
  });

  group('BlocContextExtension', () {
    testWidgets('context.sendAction, showBlocDialog, and showBlocBottomSheet propagate bloc safely',
        (tester) async {
      final bloc = _DemoBloc();
      addTearDown(bloc.close);

      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider.value(
            value: bloc,
            child: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    BlocBuilder<_DemoBloc, int>(
                      builder: (_, count) => Text('count:$count'),
                    ),
                    ElevatedButton(
                      onPressed: () => context.sendAction<_DemoBloc, _UiAction>(const _Increment()),
                      child: const Text('Send'),
                    ),
                    ElevatedButton(
                      onPressed: () => context.showBlocDialog<_DemoBloc, void>(
                        builder: (dialogCtx) => AlertDialog(
                          title: const Text('Dialog'),
                          actions: [
                            TextButton(
                              onPressed: () {
                                dialogCtx.sendAction<_DemoBloc, _UiAction>(const _Increment());
                                Navigator.of(dialogCtx).pop();
                              },
                              child: const Text('IncInDialog'),
                            ),
                          ],
                        ),
                      ),
                      child: const Text('OpenDialog'),
                    ),
                    ElevatedButton(
                      onPressed: () => context.showBlocBottomSheet<_DemoBloc, void>(
                        builder: (sheetCtx) => ElevatedButton(
                          onPressed: () {
                            sheetCtx.sendAction<_DemoBloc, _UiAction>(const _Increment());
                            Navigator.of(sheetCtx).pop();
                          },
                          child: const Text('IncInSheet'),
                        ),
                      ),
                      child: const Text('OpenSheet'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      // 1) context.sendAction
      expect(find.text('count:0'), findsOneWidget);
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(find.text('count:1'), findsOneWidget);

      // 2) context.showBlocDialog
      await tester.tap(find.text('OpenDialog'));
      await tester.pumpAndSettle();
      expect(find.text('Dialog'), findsOneWidget);
      await tester.tap(find.text('IncInDialog'));
      await tester.pumpAndSettle();
      expect(find.text('count:2'), findsOneWidget);

      // 3) context.showBlocBottomSheet
      await tester.tap(find.text('OpenSheet'));
      await tester.pumpAndSettle();
      expect(find.text('IncInSheet'), findsOneWidget);
      await tester.tap(find.text('IncInSheet'));
      await tester.pumpAndSettle();
      expect(find.text('count:3'), findsOneWidget);
    });
  });
}

final class _ProviderSwapHost extends StatelessWidget {
  const _ProviderSwapHost({
    required this.bloc,
    required this.onEffect,
    required this.onBuild,
  });

  final _DemoBloc bloc;
  final void Function(String effect) onEffect;
  final VoidCallback onBuild;

  static void Function(String effect)? activeOnEffect;
  static VoidCallback? activeOnBuild;

  @override
  Widget build(BuildContext context) {
    activeOnEffect = onEffect;
    activeOnBuild = onBuild;
    return BlocProvider<_DemoBloc>.value(
      value: bloc,
      child: const _ConstListenerSubtree(),
    );
  }
}

final class _ConstListenerSubtree extends StatelessWidget {
  const _ConstListenerSubtree();

  static void _handleEffect(BuildContext context, String effect) {
    _ProviderSwapHost.activeOnEffect?.call(effect);
  }

  @override
  Widget build(BuildContext context) {
    _ProviderSwapHost.activeOnBuild?.call();
    return const PresentationListener<_DemoBloc, String>(
      listener: _handleEffect,
      child: SizedBox.shrink(),
    );
  }
}
