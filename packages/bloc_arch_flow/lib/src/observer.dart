/// Opt-in [BlocObserver] mixin for presentation and effect completion hooks.
library;

import 'package:bloc/bloc.dart';

import 'types.dart';

/// Opt-in observer mixin extending [BlocObserver] with presentation and result hooks.
mixin FlowObserverMixin on BlocObserver {
  /// Called whenever [bloc] emits a one-off presentation [effect].
  void onPresentation(BlocBase<Object?> bloc, Object? effect) {}

  /// Called whenever an asynchronous effect finishes with [result].
  void onEffectCompleted(BlocBase<Object?> bloc, Result result) {}
}
