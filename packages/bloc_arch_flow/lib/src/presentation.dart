/// Buffered single-consumer one-off presentation channel and mixin.
library;

import 'dart:async';
import 'dart:collection';

import 'package:bloc/bloc.dart';
import 'package:error_guard/error_guard.dart';
import 'package:meta/meta.dart';

import 'observer.dart';

/// Policy applied when [PresentationChannel] reaches [PresentationChannel.maxBufferSize].
enum BufferOverflowPolicy {
  /// Drops the oldest buffered effect to make room for the newest one.
  dropOldest,

  /// Drops the incoming effect and preserves existing buffered effects.
  dropNewest,

  /// Throws an [UncheckedError] when the buffer is full.
  throwError,
}

/// Source exposing a buffered stream of one-off presentation effects of type [P].
abstract interface class PresentationSource<P> {
  /// The buffered, re-subscription-safe stream of one-off presentation effects.
  Stream<P> get presentation;
}

/// Buffered single-consumer [Stream] for one-off UI presentation effects.
///
/// Effects emitted when no listener is attached are queued in FIFO order up to
/// [maxBufferSize] and drained automatically when a listener subscribes.
final class PresentationChannel<P> extends Stream<P> {
  /// Creates a [PresentationChannel].
  ///
  /// Throws an [UncheckedError] if [maxBufferSize] is not greater than zero.
  PresentationChannel({
    this.maxBufferSize = 64,
    this.overflowPolicy = BufferOverflowPolicy.dropOldest,
    this.allowMultipleListeners = false,
  }) {
    maxBufferSize.throwUncheckedIf(
      (size) => size <= 0,
      prefix: 'PresentationChannel',
      errorMessage: const ErrorMessage('maxBufferSize must be greater than zero.'),
    );
  }

  /// The maximum number of effects buffered while no listener is attached.
  final int maxBufferSize;

  /// The policy applied when an effect arrives while the buffer is full.
  final BufferOverflowPolicy overflowPolicy;

  /// Whether multiple concurrent listeners are allowed without asserting.
  final bool allowMultipleListeners;

  final Queue<P> _buffer = Queue<P>();
  final List<StreamController<P>> _active = [];
  bool _isClosed = false;
  bool _isDraining = false;

  @override
  bool get isBroadcast => true;

  /// Whether this channel has been closed.
  bool get isClosed => _isClosed;

  /// Whether at least one listener is currently subscribed.
  bool get hasListener => _active.isNotEmpty;

  /// The number of buffered effects currently waiting for a listener.
  int get bufferedCount => _buffer.length;

  /// Emits [effect] to active listeners or buffers it in strict FIFO order.
  void emit(P effect) {
    if (_isClosed) return;
    if (_active.isNotEmpty && _buffer.isEmpty) {
      for (final controller in List.of(_active)) {
        if (!controller.isClosed) controller.add(effect);
      }
      return;
    }
    if (_buffer.length >= maxBufferSize) {
      switch (overflowPolicy) {
        case BufferOverflowPolicy.dropOldest:
          _buffer.removeFirst();
        case BufferOverflowPolicy.dropNewest:
          return;
        case BufferOverflowPolicy.throwError:
          throw _buffer.length.toUncheckedError(
            prefix: 'PresentationChannel',
            errorMessage: ErrorMessage(
              'PresentationChannel buffer overflow (max: $maxBufferSize).',
            ),
          );
      }
    }
    _buffer.addLast(effect);
    if (_active.isNotEmpty) _scheduleDrain();
  }

  @override
  StreamSubscription<P> listen(
    void Function(P event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    if (_isClosed) {
      return Stream<P>.empty().listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );
    }
    assert(
      allowMultipleListeners || _active.isEmpty,
      'PresentationChannel already has an active listener. '
      'Multiple listeners can cause duplicate navigation or snackbars.',
    );
    final controller = StreamController<P>(sync: true);
    controller.onCancel = () {
      _active.remove(controller);
      if (!controller.isClosed) controller.close();
    };
    _active.add(controller);
    _scheduleDrain();
    return controller.stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  void _scheduleDrain() {
    if (_isDraining || _buffer.isEmpty) return;
    _isDraining = true;
    scheduleMicrotask(() {
      _isDraining = false;
      while (!_isClosed && _active.isNotEmpty && _buffer.isNotEmpty) {
        final next = _buffer.removeFirst();
        for (final controller in List.of(_active)) {
          if (_isClosed || _active.isEmpty) break;
          if (!controller.isClosed) controller.add(next);
        }
      }
    });
  }

  /// Flushes buffered effects to active listeners and closes this channel.
  Future<void> close() async {
    if (_isClosed) return;
    _isClosed = true;
    while (_active.isNotEmpty && _buffer.isNotEmpty) {
      final next = _buffer.removeFirst();
      for (final controller in List.of(_active)) {
        if (!controller.isClosed) controller.add(next);
      }
    }
    _buffer.clear();
    final active = List.of(_active);
    _active.clear();
    for (final controller in active) {
      if (!controller.isClosed) await controller.close();
    }
  }
}

/// Single-generic mixin adding a buffered presentation channel to any [Closable].
mixin PresentationMixin<P> on Closable implements PresentationSource<P> {
  final PresentationChannel<P> _presentationChannel = PresentationChannel<P>();

  @override
  Stream<P> get presentation => _presentationChannel;

  /// Emits a one-off UI [effect] unless this bloc is already closed.
  @protected
  void emitPresentation(P effect) {
    if (isClosed) return;
    final observer = Bloc.observer;
    final Object self = this;
    if (observer is FlowObserverMixin && self is BlocBase<Object?>) {
      observer.onPresentation(self, effect);
    }
    _presentationChannel.emit(effect);
  }

  @override
  Future<void> close() async {
    await _presentationChannel.close();
    await super.close();
  }
}
