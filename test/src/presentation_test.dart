import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_arch_flow/bloc_arch_flow.dart';
import 'package:error_guard/error_guard.dart';
import 'package:flutter_test/flutter_test.dart';

final class _TestObserver extends BlocObserver with FlowObserverMixin {
  final List<(BlocBase<Object?>, Object?)> presentations = [];

  @override
  void onPresentation(BlocBase<Object?> bloc, Object? effect) {
    presentations.add((bloc, effect));
  }
}

final class _CounterCubit extends Cubit<int> with PresentationMixin<String> {
  _CounterCubit() : super(0);

  void incrementAndNotify(String message) {
    emit(state + 1);
    emitPresentation(message);
  }

  void notifyOnly(String message) => emitPresentation(message);
}

sealed class _TestEvent {
  const _TestEvent();
}

final class _NotifyEvent extends _TestEvent {
  const _NotifyEvent(this.message);
  final String message;
}

final class _NotifyBloc extends Bloc<_TestEvent, int> with PresentationMixin<String> {
  _NotifyBloc() : super(0) {
    on<_NotifyEvent>((event, emit) {
      emit(state + 1);
      emitPresentation(event.message);
    });
  }
}

void main() {
  group('PresentationChannel', () {
    test('buffers effects before subscription and drains in strict FIFO order', () async {
      final channel = PresentationChannel<String>();

      channel
        ..emit('first')
        ..emit('second')
        ..emit('third');

      expect(channel.hasListener, isFalse);
      expect(channel.bufferedCount, equals(3));

      final received = <String>[];
      final sub = channel.listen(received.add);
      expect(channel.hasListener, isTrue);

      await Future<void>.delayed(Duration.zero);
      expect(received, equals(['first', 'second', 'third']));
      expect(channel.bufferedCount, equals(0));

      await sub.cancel();
      await channel.close();
    });

    test('preserves strict FIFO order when emitting while buffered drain is pending', () async {
      final channel = PresentationChannel<int>();
      channel
        ..emit(1)
        ..emit(2);

      final received = <int>[];
      final sub = channel.listen(received.add);
      // Emit synchronously before the scheduled microtask drains [1, 2].
      channel.emit(3);

      await Future<void>.delayed(Duration.zero);
      expect(received, equals([1, 2, 3]));

      await sub.cancel();
      await channel.close();
    });

    test('supports safe re-subscription after cancel', () async {
      final channel = PresentationChannel<String>();
      final first = <String>[];
      final sub1 = channel.listen(first.add);

      channel.emit('a');
      expect(first, equals(['a']));
      await sub1.cancel();
      expect(channel.hasListener, isFalse);

      channel
        ..emit('b')
        ..emit('c');
      expect(channel.bufferedCount, equals(2));

      final second = <String>[];
      final sub2 = channel.listen(second.add);
      await Future<void>.delayed(Duration.zero);
      expect(second, equals(['b', 'c']));

      await sub2.cancel();
      await channel.close();
    });

    test('preserves remaining buffered effects when listener cancels mid-drain', () async {
      final channel = PresentationChannel<String>();
      channel
        ..emit('navigate')
        ..emit('toast-after-navigate')
        ..emit('third');

      final firstListener = <String>[];
      StreamSubscription<String>? sub1;
      sub1 = channel.listen((effect) {
        firstListener.add(effect);
        // Simulate widget unmount/cancel triggered by the first effect.
        if (effect == 'navigate') {
          unawaited(sub1?.cancel());
        }
      });

      await Future<void>.delayed(Duration.zero);
      expect(firstListener, equals(['navigate']));
      expect(channel.bufferedCount, equals(2));

      final secondListener = <String>[];
      final sub2 = channel.listen(secondListener.add);
      await Future<void>.delayed(Duration.zero);
      expect(secondListener, equals(['toast-after-navigate', 'third']));

      await sub2.cancel();
      await channel.close();
    });

    test('applies BufferOverflowPolicy.dropOldest', () async {
      final channel = PresentationChannel<int>(
        maxBufferSize: 2,
        overflowPolicy: BufferOverflowPolicy.dropOldest,
      );
      channel
        ..emit(1)
        ..emit(2)
        ..emit(3);

      final received = <int>[];
      final sub = channel.listen(received.add);
      await Future<void>.delayed(Duration.zero);
      expect(received, equals([2, 3]));

      await sub.cancel();
      await channel.close();
    });

    test('applies BufferOverflowPolicy.dropNewest', () async {
      final channel = PresentationChannel<int>(
        maxBufferSize: 2,
        overflowPolicy: BufferOverflowPolicy.dropNewest,
      );
      channel
        ..emit(1)
        ..emit(2)
        ..emit(3);

      final received = <int>[];
      final sub = channel.listen(received.add);
      await Future<void>.delayed(Duration.zero);
      expect(received, equals([1, 2]));

      await sub.cancel();
      await channel.close();
    });

    test('throws UncheckedError when maxBufferSize is zero or negative', () {
      expect(
        () => PresentationChannel<int>(maxBufferSize: 0),
        throwsA(
          isA<UncheckedError<int>>()
              .having((e) => e.prefix, 'prefix', 'PresentationChannel')
              .having((e) => e.stackTrace, 'stackTrace', isNotNull),
        ),
      );
      expect(
        () => PresentationChannel<int>(maxBufferSize: -1),
        throwsA(isA<UncheckedError<int>>()),
      );
    });

    test('applies BufferOverflowPolicy.throwError with structured UncheckedError', () async {
      final channel = PresentationChannel<int>(
        maxBufferSize: 2,
        overflowPolicy: BufferOverflowPolicy.throwError,
      );
      channel
        ..emit(1)
        ..emit(2);

      expect(
        () => channel.emit(3),
        throwsA(
          isA<UncheckedError<int>>()
              .having((e) => e.prefix, 'prefix', 'PresentationChannel')
              .having((e) => e.stackTrace, 'stackTrace', isNotNull),
        ),
      );
      await channel.close();
    });

    test('asserts on multiple concurrent listeners by default and allows when enabled', () async {
      final strictChannel = PresentationChannel<int>();
      final sub1 = strictChannel.listen((_) {});
      expect(() => strictChannel.listen((_) {}), throwsA(isA<AssertionError>()));
      await sub1.cancel();
      await strictChannel.close();

      final multiChannel = PresentationChannel<int>(allowMultipleListeners: true);
      final a = <int>[];
      final b = <int>[];
      final subA = multiChannel.listen(a.add);
      final subB = multiChannel.listen(b.add);
      multiChannel.emit(42);
      expect(a, equals([42]));
      expect(b, equals([42]));
      await subA.cancel();
      await subB.cancel();
      await multiChannel.close();
    });

    test('flushes buffered effects on close and completes with emitsDone', () async {
      final channel = PresentationChannel<String>();
      channel
        ..emit('one')
        ..emit('two');

      final expectation = expectLater(channel, emitsInOrder(<Object>['one', 'two', emitsDone]));
      await channel.close();
      await expectation;

      expect(channel.isClosed, isTrue);
      // Post-close emit and listen are safe no-ops.
      channel.emit('ignored');
      expect(channel.bufferedCount, equals(0));
      await expectLater(channel, emitsDone);
    });
  });

  group('PresentationMixin', () {
    BlocObserver? previousObserver;

    setUp(() {
      previousObserver = Bloc.observer;
    });

    tearDown(() {
      final previous = previousObserver;
      if (previous != null) Bloc.observer = previous;
    });

    test('works with Cubit and notifies FlowObserverMixin.onPresentation', () async {
      final observer = _TestObserver();
      Bloc.observer = observer;

      final cubit = _CounterCubit()..incrementAndNotify('saved');
      final expectation = expectLater(
        cubit.presentation,
        emitsInOrder(<Object>['saved', 'done', emitsDone]),
      );
      cubit.incrementAndNotify('done');
      await cubit.close();
      await expectation;

      // Post-close emitPresentation is ignored safely.
      cubit.notifyOnly('ignored');
      expect(observer.presentations.map((e) => e.$2), equals(['saved', 'done']));
    });

    test('works with standard Bloc', () async {
      final bloc = _NotifyBloc()..add(const _NotifyEvent('hello'));
      final expectation = expectLater(
        bloc.presentation,
        emitsInOrder(<Object>['hello', emitsDone]),
      );
      await Future<void>.delayed(Duration.zero);
      await bloc.close();
      await expectation;
    });
  });
}
