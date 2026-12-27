import 'dart:async';

import 'package:bloc_arch_flow/bloc_arch_flow.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';

/// One-off UI presentation effect emitted by [CounterBloc].
sealed class CounterEffect {
  const CounterEffect();
}

/// Notification effect emitted when the counter reaches a milestone.
final class MilestoneReached extends CounterEffect {
  /// Creates a [MilestoneReached] effect.
  const MilestoneReached(this.count);

  /// The reached milestone count.
  final int count;
}

/// Actions handled by [CounterBloc].
sealed class CounterAction {
  const CounterAction();
}

/// Requests an asynchronous increment.
final class IncrementRequested extends CounterAction {
  /// Creates an [IncrementRequested] action.
  const IncrementRequested();
}

/// Completed increment carrying the delta to apply.
final class IncrementCompleted extends CounterAction {
  /// Creates an [IncrementCompleted] action.
  const IncrementCompleted(this.delta);

  /// The increment delta.
  final int delta;
}

/// Pure-reducer Track B bloc demonstrating [ExplicitFlowBloc] and [Effect.task].
final class CounterBloc extends ExplicitFlowBloc<CounterAction, int, CounterEffect> {
  /// Creates a [CounterBloc].
  CounterBloc() : super(0);

  @override
  void registerFlows() {
    onFlow<IncrementRequested>(transformer: droppable());
    onFlow<IncrementCompleted>();
  }

  @override
  FlowTransition<int, CounterAction, CounterEffect> reduce(int state, CounterAction action) =>
      switch (action) {
        IncrementRequested() => state.withEffect(
            Effect.task(
              (_) async => 1,
              onSuccess: IncrementCompleted.new,
              onFailure: (error, stackTrace) => const IncrementCompleted(0),
            ),
          ),
        IncrementCompleted(:final delta) => switch (state + delta) {
            final next when next > 0 && next % 2 == 0 => next.present(MilestoneReached(next)),
            final next => next.pure(),
          },
      };
}

Future<void> main() async {
  final bloc = CounterBloc();
  final subscription = bloc.presentation.listen((effect) {
    if (effect is MilestoneReached) {
      // Handle one-off presentation effect (e.g. logging or notification).
      assert(effect.count.isEven);
    }
  });

  bloc.add(const IncrementRequested());
  await Future<void>.delayed(const Duration(milliseconds: 10));
  bloc.add(const IncrementRequested());
  await Future<void>.delayed(const Duration(milliseconds: 10));

  await subscription.cancel();
  await bloc.close();
}
