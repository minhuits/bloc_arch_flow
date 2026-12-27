# Changelog

## 2.0.0

* Initial release splitting Flutter bindings out of `bloc_arch_flow` into a dedicated `flutter_bloc_arch_flow` package.
* Re-exports `package:bloc_arch_flow/bloc_arch_flow.dart`.
* Added `PresentationListener` (`SingleChildStatefulWidget` for `MultiBlocListener`), `ConnectionStateExtension` (`.isBusy`, `.when`, `.maybeWhen`, `.toSnapshot`), `AsyncSnapshotExtension` (`.isRefreshing`, `.when`, `.maybeWhen`, `.mapData`), and `BlocContextExtension` (`sendAction`, `showBlocDialog`, `showBlocBottomSheet`).
