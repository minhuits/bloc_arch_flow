import 'package:bloc_arch_flow/flutter.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// One-off UI presentation effects for Track A (simple Cubit + PresentationMixin).
sealed class CounterUiEffect {
  const CounterUiEffect();
}

final class ShowMilestoneSnackBar extends CounterUiEffect {
  const ShowMilestoneSnackBar(this.count);
  final int count;
}

final class OpenResetConfirmDialog extends CounterUiEffect {
  const OpenResetConfirmDialog();
}

/// Track A: Standard [Cubit] enhanced with [PresentationMixin] for buffered
/// one-off UI effects without changing the standard `flutter_bloc` workflow.
final class CounterCubit extends Cubit<int>
    with PresentationMixin<CounterUiEffect> {
  CounterCubit() : super(0);

  void increment() {
    final next = state + 1;
    emit(next);
    if (next % 5 == 0) {
      emitPresentation(ShowMilestoneSnackBar(next));
    }
  }

  void decrement() => emit(state - 1);

  void requestReset() => emitPresentation(const OpenResetConfirmDialog());

  void confirmReset() => emit(0);
}

class TrackACounterTab extends StatelessWidget {
  const TrackACounterTab({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CounterCubit(),
      child: MultiBlocListener(
        listeners: [
          PresentationListener<CounterCubit, CounterUiEffect>(
            listener: (context, effect) {
              switch (effect) {
                case ShowMilestoneSnackBar(:final count):
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(content: Text('Milestone reached: $count!')),
                    );
                case OpenResetConfirmDialog():
                  context.showBlocDialog<CounterCubit, void>(
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Reset Counter?'),
                      content: const Text(
                        'This dialog reads CounterCubit safely via showBlocDialog.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () {
                            dialogContext.read<CounterCubit>().confirmReset();
                            Navigator.of(dialogContext).pop();
                          },
                          child: const Text('Confirm Reset'),
                        ),
                      ],
                    ),
                  );
              }
            },
          ),
        ],
        child: Builder(
          builder: (context) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Track A: Cubit + PresentationMixin',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Increment to 5 for a buffered SnackBar, or tap Reset for showBlocDialog.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  BlocBuilder<CounterCubit, int>(
                    builder: (_, count) => Text(
                      '$count',
                      key: const Key('track_a_count'),
                      style: Theme.of(context).textTheme.displayMedium,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.outlined(
                        key: const Key('track_a_decrement'),
                        onPressed: () =>
                            context.read<CounterCubit>().decrement(),
                        icon: const Icon(Icons.remove),
                      ),
                      const SizedBox(width: 12),
                      FilledButton.icon(
                        key: const Key('track_a_increment'),
                        onPressed: () =>
                            context.read<CounterCubit>().increment(),
                        icon: const Icon(Icons.add),
                        label: const Text('Increment'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        key: const Key('track_a_reset'),
                        onPressed: () =>
                            context.read<CounterCubit>().requestReset(),
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
