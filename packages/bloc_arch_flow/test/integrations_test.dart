import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:bloc_arch_flow/bloc_arch_flow.dart';
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:error_guard/error_guard.dart';
import 'package:test/test.dart';

// --- 1. error_guard (CheckedException vs UncheckedError) integration ---

sealed class _OrderAction {
  const _OrderAction();
}

final class _SubmitOrder extends _OrderAction {
  const _SubmitOrder(this.amount);
  final int amount;
}

final class _OrderSucceeded extends _OrderAction {
  const _OrderSucceeded(this.orderId);
  final String orderId;
}

final class _OrderFailed extends _OrderAction {
  const _OrderFailed(this.message);
  final String message;
}

final class _OrderState {
  const _OrderState({this.lastOrderId, this.errorMessage});
  final String? lastOrderId;
  final String? errorMessage;
}

final class _OrderBloc extends ExplicitFlowBloc<_OrderAction, _OrderState, String> {
  _OrderBloc(this._submit) : super(const _OrderState());

  final Future<String> Function(int amount) _submit;

  @override
  void registerFlows() {
    onFlow<_SubmitOrder>(transformer: droppable());
    onFlow<_OrderSucceeded>();
    onFlow<_OrderFailed>();
  }

  @override
  FlowTransition<_OrderState, _OrderAction, String> reduce(
    _OrderState state,
    _OrderAction action,
  ) =>
      switch (action) {
        _SubmitOrder(:final amount) => state.withEffect(
            Effect.task(
              (_) => _submit(amount),
              onSuccess: _OrderSucceeded.new,
              onFailure: (error, _) => _OrderFailed(error.toString()),
            ),
          ),
        _OrderSucceeded(:final orderId) =>
          _OrderState(lastOrderId: orderId).present('Order $orderId confirmed'),
        _OrderFailed(:final message) => _OrderState(errorMessage: message).present('Failed'),
      };
}

// --- 2. HydratedMixin-style persistence mixin integration ---

mixin _JsonStorageMixin<S> on BlocBase<S> {
  Map<String, Object?>? _saved;

  S? fromJson(Map<String, Object?> json);
  Map<String, Object?> toJson(S state);

  void hydrate(Map<String, Object?>? initialStorage) {
    _saved = initialStorage;
    if (initialStorage case final json?) {
      final restored = fromJson(json);
      if (restored != null) emit(restored);
    }
  }

  Map<String, Object?>? get persistedSnapshot => _saved;

  @override
  void onChange(Change<S> change) {
    super.onChange(change);
    _saved = toJson(change.nextState);
  }
}

sealed class _ThemeAction {
  const _ThemeAction();
}

final class _ToggleDark extends _ThemeAction {
  const _ToggleDark();
}

final class _ThemeBloc extends FlowBloc<_ThemeAction, bool, String> with _JsonStorageMixin<bool> {
  _ThemeBloc({Map<String, Object?>? initialStorage}) : super(false) {
    hydrate(initialStorage);
  }

  @override
  FlowTransition<bool, _ThemeAction, String> reduce(bool state, _ThemeAction action) =>
      switch (action) {
        _ToggleDark() => (!state).present(!state ? 'dark' : 'light'),
      };

  @override
  bool? fromJson(Map<String, Object?> json) => switch (json['dark']) {
        final bool dark => dark,
        _ => null,
      };

  @override
  Map<String, Object?> toJson(bool state) => {'dark': state};
}

void main() {
  group('Ecosystem integrations (pure Dart)', () {
    test('error_guard routes CheckedException to onFailure and escalates UncheckedError', () async {
      final escalated = <Object>[];
      final originalObserver = Bloc.observer;
      Bloc.observer = _CapturingObserver(
        onErrorCallback: (bloc, error, stackTrace) => escalated.add(error),
      );
      final bloc = _OrderBloc((amount) async {
        amount.throwUncheckedIf(
          (value) => value < 0,
          prefix: 'OrderRepository',
          errorMessage: const ErrorMessage('Amount must be non-negative.'),
        );
        amount.throwCheckedIf(
          (value) => value == 0,
          prefix: 'OrderRepository',
          errorMessage: const ErrorMessage('Empty cart.'),
        );
        return 'ORD-$amount';
      });

      addTearDown(() async {
        Bloc.observer = originalObserver;
        await bloc.close();
      });

      // 1) Recoverable CheckedException -> handled by onFailure, never escalated.
      final effectsFuture = expectLater(
        bloc.presentation,
        emitsInOrder(['Failed', 'Order ORD-100 confirmed']),
      );

      bloc.add(const _SubmitOrder(0));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.errorMessage, contains('Empty cart.'));
      expect(escalated, isEmpty);

      // 2) Happy path -> succeeds and emits presentation effect.
      bloc.add(const _SubmitOrder(100));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.lastOrderId, equals('ORD-100'));
      await effectsFuture;

      // 3) Programmer UncheckedError -> never swallowed by onFailure, escalates to Bloc.onError.
      bloc.add(const _SubmitOrder(-1));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(escalated, hasLength(1));
      expect(escalated.single, isA<UncheckedError<Object?>>());
    });

    test('FlowBloc composes cleanly with HydratedMixin-style storage mixin', () async {
      final bloc = _ThemeBloc(initialStorage: {'dark': true});
      addTearDown(bloc.close);

      expect(bloc.state, isTrue);

      final effectFuture = expectLater(bloc.presentation, emits('light'));
      bloc.add(const _ToggleDark());
      await effectFuture;

      expect(bloc.state, isFalse);
      expect(bloc.persistedSnapshot, equals({'dark': false}));
    });
  });
}

final class _CapturingObserver extends BlocObserver {
  _CapturingObserver({required this.onErrorCallback});

  final void Function(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) onErrorCallback;

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    onErrorCallback(bloc, error, stackTrace);
    super.onError(bloc, error, stackTrace);
  }
}
