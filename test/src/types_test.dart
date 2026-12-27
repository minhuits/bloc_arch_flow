import 'package:bloc_arch_flow/bloc_arch_flow.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Result', () {
    test('exposes isSuccess and isFailure getters', () {
      expect(Result.success.isSuccess, isTrue);
      expect(Result.success.isFailure, isFalse);
      expect(Result.failure.isSuccess, isFalse);
      expect(Result.failure.isFailure, isTrue);
    });

    test('when matches exhaustively', () {
      expect(
        Result.success.when(success: () => 'ok', failure: () => 'err'),
        equals('ok'),
      );
      expect(
        Result.failure.when(success: () => 'ok', failure: () => 'err'),
        equals('err'),
      );
    });

    test('maybeWhen invokes matched branch or orElse fallback', () {
      expect(
        Result.success.maybeWhen(success: () => 'ok', orElse: () => 'fallback'),
        equals('ok'),
      );
      expect(
        Result.failure.maybeWhen(success: () => 'ok', orElse: () => 'fallback'),
        equals('fallback'),
      );
      expect(
        Result.failure.maybeWhen(failure: () => 'err', orElse: () => 'fallback'),
        equals('err'),
      );
      expect(
        Result.success.maybeWhen(failure: () => 'err', orElse: () => 'fallback'),
        equals('fallback'),
      );
    });
  });

  group('FlowConnectionState', () {
    test('isBusy is true only for waiting and active', () {
      expect(FlowConnectionState.none.isBusy, isFalse);
      expect(FlowConnectionState.waiting.isBusy, isTrue);
      expect(FlowConnectionState.active.isBusy, isTrue);
      expect(FlowConnectionState.done.isBusy, isFalse);
    });

    test('when matches all four states exhaustively', () {
      String match(FlowConnectionState state) => state.when(
            none: () => 'none',
            waiting: () => 'waiting',
            active: () => 'active',
            done: () => 'done',
          );

      expect(match(FlowConnectionState.none), equals('none'));
      expect(match(FlowConnectionState.waiting), equals('waiting'));
      expect(match(FlowConnectionState.active), equals('active'));
      expect(match(FlowConnectionState.done), equals('done'));
    });

    test('maybeWhen invokes matched handler or orElse fallback', () {
      expect(
        FlowConnectionState.waiting.maybeWhen(waiting: () => 'loading', orElse: () => 'other'),
        equals('loading'),
      );
      expect(
        FlowConnectionState.active.maybeWhen(active: () => 'streaming', orElse: () => 'other'),
        equals('streaming'),
      );
      expect(
        FlowConnectionState.done.maybeWhen(done: () => 'finished', orElse: () => 'other'),
        equals('finished'),
      );
      expect(
        FlowConnectionState.none.maybeWhen(done: () => 'finished', orElse: () => 'other'),
        equals('other'),
      );
    });
  });
}
