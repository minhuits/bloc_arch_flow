// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart';

/// One-off presentation effect for [CounterCubit].
sealed class CounterUiEffect {
  const CounterUiEffect();
}

/// Shows a SnackBar when a milestone count is reached.
final class ShowMilestoneSnackBar extends CounterUiEffect {
  /// Creates a [ShowMilestoneSnackBar] effect.
  const ShowMilestoneSnackBar(this.count);

  /// The reached count.
  final int count;
}

/// Simple Track A cubit using [PresentationMixin].
final class CounterCubit extends Cubit<AsyncSnapshot<int>> with PresentationMixin<CounterUiEffect> {
  /// Creates a [CounterCubit] initialized with `0`.
  CounterCubit() : super(const AsyncSnapshot<int>.withData(ConnectionState.done, 0));

  /// Increments the counter and emits a presentation effect on every 5th tap.
  void increment() {
    final next = (state.data ?? 0) + 1;
    emit(AsyncSnapshot<int>.withData(ConnectionState.done, next));
    if (next % 5 == 0) emitPresentation(ShowMilestoneSnackBar(next));
  }
}

/// Minimal runnable example demonstrating [PresentationListener] and [AsyncSnapshotExtension].
class CounterExampleApp extends StatelessWidget {
  /// Creates a [CounterExampleApp].
  const CounterExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        home: BlocProvider(
          create: (_) => CounterCubit(),
          child: MultiBlocListener(
            listeners: [
              PresentationListener<CounterCubit, CounterUiEffect>(
                listener: (context, effect) => switch (effect) {
                  ShowMilestoneSnackBar(:final count) => ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Milestone reached: $count!')),
                    ),
                },
              ),
            ],
            child: Scaffold(
              body: Center(
                child: BlocBuilder<CounterCubit, AsyncSnapshot<int>>(
                  builder: (context, snapshot) => snapshot.when(
                    data: (count) => Text('Count: $count'),
                    error: (error, _) => Text('Error: $error'),
                    loading: () => const CircularProgressIndicator(),
                  ),
                ),
              ),
              floatingActionButton: Builder(
                builder: (context) => FloatingActionButton(
                  onPressed: () => context.read<CounterCubit>().increment(),
                  child: const Icon(Icons.add),
                ),
              ),
            ),
          ),
        ),
      );
}

void main() => runApp(const CounterExampleApp());
