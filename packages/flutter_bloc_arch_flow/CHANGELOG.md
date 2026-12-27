# Changelog

## 2.0.1

* **Docs:** Added "Why `flutter_bloc_arch_flow`?" value proposition and zero lock-in adoption guidance to `README.md`.
* **Tests:** Added executable widget integration test covering `RepositoryProvider` DI, `AsyncSnapshotExtension.when`, and `PresentationListener` navigation flow.
* **Agent Skill:** Updated `skills/bloc-arch-flow` with capability boundaries, anti-pattern guardrails, verified Flutter integration recipes, and official companion docs.

## 2.0.0

* Initial release splitting Flutter bindings out of `bloc_arch_flow` into a dedicated `flutter_bloc_arch_flow` package.
* Re-exports `package:bloc_arch_flow/bloc_arch_flow.dart`.
* Added `PresentationListener` (`SingleChildStatefulWidget` for `MultiBlocListener`), `ConnectionStateExtension` (`.isBusy`, `.when`, `.maybeWhen`, `.toSnapshot`), `AsyncSnapshotExtension` (`.isRefreshing`, `.when`, `.maybeWhen`, `.mapData`), and `BlocContextExtension` (`sendAction`, `showBlocDialog`, `showBlocBottomSheet`).
