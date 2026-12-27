/// Flutter bindings for `bloc_arch_flow` built on `flutter_bloc` and `nested`.
library;

import 'dart:async';

import 'package:bloc_arch_flow/bloc_arch_flow.dart';
// Keep flutter/material.dart for Flutter >=3.24 compatibility (deprecated on >=3.47).
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nested/nested.dart';

export 'package:bloc_arch_flow/bloc_arch_flow.dart';

/// Convenience helpers for Flutter's built-in [ConnectionState].
extension ConnectionStateExtension on ConnectionState {
  /// Whether work is currently active ([ConnectionState.waiting] or [ConnectionState.active]).
  bool get isBusy => this == ConnectionState.waiting || this == ConnectionState.active;

  /// Matches this Flutter [ConnectionState] exhaustively.
  R when<R>({
    required R Function() none,
    required R Function() waiting,
    required R Function() active,
    required R Function() done,
  }) =>
      switch (this) {
        ConnectionState.none => none(),
        ConnectionState.waiting => waiting(),
        ConnectionState.active => active(),
        ConnectionState.done => done(),
      };

  /// Matches this Flutter [ConnectionState] with optional handlers and an [orElse] fallback.
  R maybeWhen<R>({
    R Function()? none,
    R Function()? waiting,
    R Function()? active,
    R Function()? done,
    required R Function() orElse,
  }) =>
      switch (this) {
        ConnectionState.none => none != null ? none() : orElse(),
        ConnectionState.waiting => waiting != null ? waiting() : orElse(),
        ConnectionState.active => active != null ? active() : orElse(),
        ConnectionState.done => done != null ? done() : orElse(),
      };

  /// Lifts this [ConnectionState] with optional [data] or [error] into an [AsyncSnapshot].
  AsyncSnapshot<T> toSnapshot<T>({
    T? data,
    Object? error,
    StackTrace stackTrace = StackTrace.empty,
  }) =>
      switch ((error, data)) {
        (final err?, _) => AsyncSnapshot<T>.withError(this, err, stackTrace),
        (null, final value?) => AsyncSnapshot<T>.withData(this, value),
        (null, null) => AsyncSnapshot<T>.nothing().inState(this),
      };
}

/// Convenience helpers for Flutter's built-in [AsyncSnapshot].
extension AsyncSnapshotExtension<T> on AsyncSnapshot<T> {
  /// Whether this snapshot is reloading while already holding data or an error.
  bool get isRefreshing => connectionState.isBusy && (hasData || hasError);

  /// Matches this snapshot by error, data, none, or loading state.
  R when<R>({
    required R Function(T data) data,
    required R Function(Object error, StackTrace? stackTrace) error,
    required R Function() loading,
    R Function()? none,
  }) =>
      switch (this) {
        AsyncSnapshot(error: final err?, :final stackTrace) => error(err, stackTrace),
        AsyncSnapshot(data: final value?) => data(value),
        AsyncSnapshot(connectionState: ConnectionState.none) when none != null => none(),
        _ => loading(),
      };

  /// Matches this snapshot with optional handlers and an [orElse] fallback.
  R maybeWhen<R>({
    R Function(T data)? data,
    R Function(Object error, StackTrace? stackTrace)? error,
    R Function()? loading,
    R Function()? none,
    required R Function() orElse,
  }) =>
      switch (this) {
        AsyncSnapshot(error: final err?, :final stackTrace) =>
          error != null ? error(err, stackTrace) : orElse(),
        AsyncSnapshot(data: final value?) => data != null ? data(value) : orElse(),
        AsyncSnapshot(connectionState: ConnectionState.none) => none != null ? none() : orElse(),
        _ => loading != null ? loading() : orElse(),
      };

  /// Maps [data] to [R] while preserving [connectionState], [error], and [stackTrace].
  AsyncSnapshot<R> mapData<R>(R Function(T data) transform) => switch (this) {
        AsyncSnapshot(error: final err?, :final connectionState, :final stackTrace) =>
          AsyncSnapshot<R>.withError(connectionState, err, stackTrace ?? StackTrace.empty),
        AsyncSnapshot(data: final value?, :final connectionState) =>
          AsyncSnapshot<R>.withData(connectionState, transform(value)),
        AsyncSnapshot(:final connectionState) =>
          AsyncSnapshot<R>.nothing().inState(connectionState),
      };
}

/// Widget subscribing to a [PresentationSource] inside standard [MultiBlocListener].
class PresentationListener<B extends PresentationSource<P>, P> extends SingleChildStatefulWidget {
  /// Creates a [PresentationListener].
  const PresentationListener({
    super.key,
    required this.listener,
    this.bloc,
    this.listenWhen,
    super.child,
  });

  /// Optional explicit bloc instance; defaults to `context.read<B>()`.
  final B? bloc;

  /// Optional predicate deciding whether [listener] runs for a given effect.
  final bool Function(P effect)? listenWhen;

  /// Callback invoked once for each emitted presentation effect.
  final void Function(BuildContext context, P effect) listener;

  @override
  SingleChildState<PresentationListener<B, P>> createState() => _PresentationListenerState<B, P>();
}

class _PresentationListenerState<B extends PresentationSource<P>, P>
    extends SingleChildState<PresentationListener<B, P>> {
  B? _bloc;
  StreamSubscription<P>? _subscription;

  @override
  void initState() {
    super.initState();
    final bloc = widget.bloc ?? context.read<B>();
    _bloc = bloc;
    _subscribe(bloc);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.bloc != null) return;
    final next = context.read<B>();
    if (!identical(_bloc, next)) {
      _subscription?.cancel();
      _bloc = next;
      _subscribe(next);
    }
  }

  @override
  void didUpdateWidget(covariant PresentationListener<B, P> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.bloc ?? context.read<B>();
    if (!identical(_bloc, next)) {
      _subscription?.cancel();
      _bloc = next;
      _subscribe(next);
    }
  }

  void _subscribe(B bloc) {
    _subscription = bloc.presentation.listen((effect) {
      if (!mounted) return;
      if (widget.listenWhen?.call(effect) ?? true) widget.listener(context, effect);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget buildWithChild(BuildContext context, Widget? child) {
    if (widget.bloc == null) {
      context.select<B, B>((bloc) => bloc);
    }
    return child ?? const SizedBox.shrink();
  }
}

/// Convenience [BuildContext] helpers for dispatching actions and propagating blocs to overlays.
extension BlocContextExtension on BuildContext {
  /// Dispatches [action] to the nearest bloc [B] in the widget tree.
  void sendAction<B extends BlocEventSink<A>, A>(A action) => read<B>().add(action);

  /// Shows a dialog with the nearest bloc [B] provided via [BlocProvider.value].
  Future<T?> showBlocDialog<B extends StateStreamableSource<Object?>, T>({
    required WidgetBuilder builder,
    bool barrierDismissible = true,
  }) =>
      showDialog<T>(
        context: this,
        barrierDismissible: barrierDismissible,
        builder: (_) => BlocProvider<B>.value(value: read<B>(), child: Builder(builder: builder)),
      );

  /// Shows a modal bottom sheet with the nearest bloc [B] provided via [BlocProvider.value].
  Future<T?> showBlocBottomSheet<B extends StateStreamableSource<Object?>, T>({
    required WidgetBuilder builder,
    bool isScrollControlled = false,
    bool useSafeArea = false,
  }) =>
      showModalBottomSheet<T>(
        context: this,
        isScrollControlled: isScrollControlled,
        useSafeArea: useSafeArea,
        builder: (_) => BlocProvider<B>.value(value: read<B>(), child: Builder(builder: builder)),
      );
}
