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
}
