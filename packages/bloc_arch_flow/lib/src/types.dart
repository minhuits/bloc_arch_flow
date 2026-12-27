/// Core binary [Result] enum and pattern-matching helpers.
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
