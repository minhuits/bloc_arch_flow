/// Core binary result and connection-state lifecycle enums with `when` helpers.
library;

/// Binary result representing whether an operation succeeded or failed.
enum Result {
  /// The operation completed successfully.
  success,

  /// The operation failed.
  failure;

  /// Whether this result is [Result.success].
  bool get isSuccess => this == Result.success;

  /// Whether this result is [Result.failure].
  bool get isFailure => this == Result.failure;
}

/// Pattern-matching helpers for [Result].
extension ResultExtension on Result {
  /// Matches this result exhaustively and returns the branch result.
  R when<R>({required R Function() success, required R Function() failure}) => switch (this) {
        Result.success => success(),
        Result.failure => failure(),
      };

  /// Matches this result with optional handlers and an [orElse] fallback.
  R maybeWhen<R>({R Function()? success, R Function()? failure, required R Function() orElse}) =>
      switch (this) {
        Result.success => success != null ? success() : orElse(),
        Result.failure => failure != null ? failure() : orElse(),
      };
}

/// Pure Dart counterpart to Flutter's `ConnectionState` (`none`, `waiting`, `active`, `done`).
enum FlowConnectionState {
  /// Not yet started or connected to any asynchronous work.
  none,

  /// Connected and waiting for an initial response.
  waiting,

  /// Actively progressing or receiving intermediate updates.
  active,

  /// Terminated and completed.
  done;

  /// Whether work is currently active ([waiting] or [active]).
  bool get isBusy => this == FlowConnectionState.waiting || this == FlowConnectionState.active;
}

/// Pattern-matching helpers for [FlowConnectionState].
extension FlowConnectionStateExtension on FlowConnectionState {
  /// Matches this connection state exhaustively and returns the branch result.
  R when<R>({
    required R Function() none,
    required R Function() waiting,
    required R Function() active,
    required R Function() done,
  }) =>
      switch (this) {
        FlowConnectionState.none => none(),
        FlowConnectionState.waiting => waiting(),
        FlowConnectionState.active => active(),
        FlowConnectionState.done => done(),
      };

  /// Matches this connection state with optional handlers and an [orElse] fallback.
  R maybeWhen<R>({
    R Function()? none,
    R Function()? waiting,
    R Function()? active,
    R Function()? done,
    required R Function() orElse,
  }) =>
      switch (this) {
        FlowConnectionState.none => none != null ? none() : orElse(),
        FlowConnectionState.waiting => waiting != null ? waiting() : orElse(),
        FlowConnectionState.active => active != null ? active() : orElse(),
        FlowConnectionState.done => done != null ? done() : orElse(),
      };
}
