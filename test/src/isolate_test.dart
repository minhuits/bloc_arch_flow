import 'dart:io';

import 'package:bloc_arch_flow/bloc_arch_flow.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_test/flutter_test.dart';

int _sumRange(int n) {
  var total = 0;
  for (var i = 1; i <= n; i++) {
    total += i;
  }
  return total;
}

String _delayedEcho((String value, int delayMs) input) {
  sleep(Duration(milliseconds: input.$2));
  return input.$1;
}

int _failingCompute(int value) {
  throw FormatException('invalid:$value');
}

sealed class _ComputeAction {
  const _ComputeAction();
}

final class _RunSum extends _ComputeAction {
  const _RunSum(this.n);
  final int n;
}

final class _RunEcho extends _ComputeAction {
  const _RunEcho(this.value, this.delayMs);
  final String value;
  final int delayMs;
}

final class _RunFail extends _ComputeAction {
  const _RunFail(this.value);
  final int value;
}

final class _Computed extends _ComputeAction {
  const _Computed(this.result);
  final String result;
}

final class _ComputeFailed extends _ComputeAction {
  const _ComputeFailed(this.error);
  final String error;
}

final class _ComputeBloc extends ExplicitStateFlowBloc<_ComputeAction, String> {
  _ComputeBloc() : super('idle');

  @override
  void registerFlows() {
    onFlow<_RunSum>();
    onFlow<_RunEcho>(transformer: restartable());
    onFlow<_RunFail>();
    onFlow<_Computed>();
    onFlow<_ComputeFailed>();
  }

  @override
  FlowTransition<String, _ComputeAction, Object> reduce(String state, _ComputeAction action) =>
      switch (action) {
        _RunSum(:final n) => 'loading'.runInIsolate(
            _sumRange,
            n,
            onSuccess: (total) => _Computed('sum:$total'),
            onFailure: (e, _) => _ComputeFailed('$e'),
          ),
        _RunEcho(:final value, :final delayMs) => 'echoing:$value'.withEffect(
            _delayedEcho.inIsolate(
              (value, delayMs),
              onSuccess: (v) => _Computed('echo:$v'),
              onFailure: (e, _) => _ComputeFailed('$e'),
            ),
          ),
        _RunFail(:final value) => 'loading'.runInIsolate(
            _failingCompute,
            value,
            onSuccess: (v) => _Computed('$v'),
            onFailure: (e, _) => _ComputeFailed('$e'),
          ),
        _Computed(:final result) => result.pure(),
        _ComputeFailed(:final error) => 'error:$error'.pure(),
      };
}

void main() {
  group('IsolateTask & IsolateCallbackExtension', () {
    test('IsolateTask.run executes top-level callback in a background isolate', () async {
      const task = IsolateTask<int, int>(_sumRange, 100);
      expect(await task.run(), equals(5050));
    });

    test('state.runInIsolate runs in a background isolate and emits success state', () async {
      final bloc = _ComputeBloc();
      final states = <String>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const _RunSum(10));
      await expectLater(bloc.stream, emitsThrough('sum:55'));
      expect(states, equals(['loading', 'sum:55']));

      await sub.cancel();
      await bloc.close();
    });

    test('state.runInIsolate routes isolate exceptions to onFailure', () async {
      final bloc = _ComputeBloc()..add(const _RunFail(-1));
      await expectLater(bloc.stream, emitsThrough(contains('error:FormatException: invalid:-1')));
      await bloc.close();
    });

    test('restartable cancels stale background isolate result', () async {
      final bloc = _ComputeBloc();
      final states = <String>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const _RunEcho('stale', 250));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const _RunEcho('fresh', 10));

      // Wait longer than the slow first isolate to ensure stale result is discarded.
      await Future<void>.delayed(const Duration(milliseconds: 350));

      expect(states, contains('echo:fresh'));
      expect(states, isNot(contains('echo:stale')));
      expect(bloc.state, equals('echo:fresh'));

      await sub.cancel();
      await bloc.close();
    });
  });
}
