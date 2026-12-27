[한국어](README-ko.md) | [English](README.md)

---

# bloc_arch_flow (v2.0.1)

`bloc_arch_flow`는 [`bloc`](https://pub.dev/packages/bloc)과 [`flutter_bloc`](https://pub.dev/packages/flutter_bloc)을 대체하지 않고, **MVI**(버퍼링 기반 1급 일회성 UI 이펙트)와 **TCA**(순수 동기 리듀서, 값 기반 이펙트, 클로저 리듀서 조합)의 핵심 장점을 Dart 3와 Flutter 철학에 맞게 얇고 정교하게 결합한 아키텍처 확장 패키지입니다.

- **순수 Dart 코어 (`packages/bloc_arch_flow`)**: Flutter SDK 의존성 **0건** (`dev_dependencies` 포함). `bloc`, `bloc_concurrency`, `error_guard`, `stream_transform`, `meta`만 의존합니다.
- **최소 Flutter 패키지 (`packages/flutter_bloc_arch_flow`)**: `bloc_arch_flow`를 자동 re-export하며 `flutter_bloc`(`BlocProvider`, `BlocBuilder`, `BlocSelector`, `MultiBlocListener`, `context.select`)과 `nested`를 그대로 재사용합니다.
- **에이전트 네이티브 사용성 (`skills/bloc-arch-flow`)**: `build_runner` 코드젠 대신 에이전트 스킬(`SKILL.md`)을 제공하여 `.g.dart` 오염·`analyzer` 충돌·`fpdart`/`freezed` 강제·`Never` 타입이 전혀 없습니다.

---

## 왜 `bloc_arch_flow`인가?

기존 `BlocProvider`, `BlocBuilder`, `MultiBlocListener`, `bloc_test`를 100% 그대로 유지하면서, 실무 `bloc` / `flutter_bloc` 개발에서 반복되는 불편만 최소 비용으로 해결합니다.

| 실무 `bloc` / `flutter_bloc` 불편 사항 | `bloc_arch_flow` 해결책 |
| :--- | :--- |
| 일회성 스낵바·네비게이션이 `State`를 오염시키거나 마운트 전 유실됨 | `with PresentationMixin<P>` + `PresentationListener` (FIFO 버퍼링) |
| 다이얼로그·바텀시트에서 `ProviderNotFoundException` 발생 | `context.showBlocDialog` / `context.showBlocBottomSheet` |
| 로딩·에러·재조회 UI 분기 보일러플레이트 반복 | `AsyncSnapshotExtension` (`.when`, `.isRefreshing`, `.mapData`) · `ConnectionStateExtension` |
| `restartable`/`droppable` 누락으로 레이스 컨디션·중복 제출 발생 | `ExplicitFlowBloc` (암묵적 폴백 제거) + `debounceRestartable` |
| 모달 닫힘·항목 삭제 후에도 잔여 API/스트림이 계속 실행됨 | `.optional` / `.keyed`의 `Effect.cancelScope` 자동 취소 |
| 무거운 연산이 UI를 막거나 클로저 캡처로 Isolate 크래시 발생 | `state.runInIsolate(topLevelFn, message, ...)` (웹 자동 폴백) |

- **점진적 도입 (Zero Lock-in):** 앱 전체를 바꿀 필요 없이 화면 1개부터 Track A(`Cubit + PresentationMixin`)로 시작하고, 비동기·취소·조합이 복잡한 화면만 Track B(`FlowBloc` / `ExplicitFlowBloc`)로 확장할 수 있습니다.
- **굳이 쓰지 않아도 되는 경우:** 화면이 몇 개 안 되는 단순 CRUD 앱이고 일회성 이펙트나 복잡한 취소가 거의 없다면 순수 `Cubit`만으로 충분합니다.

---

## 패키지 구성 (`bloc` vs `flutter_bloc` 완전 분리)

| 패키지 | 용도 | 의존성 |
| :--- | :--- | :--- |
| [`bloc_arch_flow`](packages/bloc_arch_flow/) | 순수 Dart 비즈니스 로직, 도메인 모듈, CLI/서버 | `bloc`, `bloc_concurrency`, `error_guard`, `stream_transform`, `meta` (Flutter SDK 0건) |
| [`flutter_bloc_arch_flow`](packages/flutter_bloc_arch_flow/) | Flutter UI 레이어 (`bloc_arch_flow` 자동 re-export) | `flutter`, `bloc_arch_flow`, `flutter_bloc`, `nested` |
| [`skills/bloc-arch-flow`](skills/bloc-arch-flow/SKILL.md) | AI 코딩 에이전트 워크플로 스킬 | Track A/B 설계, `.scoped`/`.optional`/`.keyed`, Isolate, Flutter UI, 테스트, v1→v2 마이그레이션 |

---

## 설치

### 순수 Dart 패키지 / CLI / 서버

```yaml
dependencies:
  bloc: ^9.0.0
  bloc_concurrency: ^0.3.2
  bloc_arch_flow: ^2.0.1

dev_dependencies:
  test: ^1.25.0
  bloc_test: ^10.0.0
  fake_async: ^1.3.1
```

### Flutter 앱 / 패키지

```yaml
dependencies:
  bloc: ^9.0.0
  bloc_concurrency: ^0.3.2
  flutter_bloc: ^9.1.1
  flutter_bloc_arch_flow: ^2.0.1

dev_dependencies:
  flutter_test:
    sdk: flutter
  bloc_test: ^10.0.0
  fake_async: ^1.3.1
```

---

## 2-Track 하이브리드 아키텍처 가이드

화면 복잡도에 따라 가장 가벼운 트랙을 선택하세요. 두 트랙 모두 동일한 `PresentationChannel`과 `flutter_bloc` 생태계를 공유합니다.

### Track A: 단순 화면 — `Cubit` / `Bloc` + `PresentationMixin<P>`

기존 `Cubit`이나 `Bloc`에 `with PresentationMixin<P>` 1줄만 추가하면 유실 없는 FIFO 버퍼링 기반 일회성 UI 이펙트(스낵바, 네비게이션, 다이얼로그)를 즉시 사용할 수 있습니다. 위젯이 마운트되기 전에 발행된 이펙트도 큐에 보관되었다가 `PresentationListener` 구독 시 안전하게 전달됩니다.

```dart
import 'package:bloc_arch_flow/bloc_arch_flow.dart';
import 'package:bloc/bloc.dart';

sealed class CounterUiEffect {
  const CounterUiEffect();
}

final class ShowMilestoneSnackBar extends CounterUiEffect {
  const ShowMilestoneSnackBar(this.count);
  final int count;
}

final class CounterCubit extends Cubit<int> with PresentationMixin<CounterUiEffect> {
  CounterCubit() : super(0);

  void increment() {
    final next = state + 1;
    emit(next);
    if (next % 5 == 0) emitPresentation(ShowMilestoneSnackBar(next));
  }
}
```

`PresentationListener`는 `flutter_bloc` 표준 `MultiBlocListener` 안에 바로 끼워 쓸 수 있으며, 다이얼로그 경계에서는 `context.showBlocDialog`로 `ProviderNotFoundException` 없이 안전하게 Bloc에 접근합니다.

```dart
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart';

MultiBlocListener(
  listeners: [
    PresentationListener<CounterCubit, CounterUiEffect>(
      listener: (context, effect) => switch (effect) {
        ShowMilestoneSnackBar(:final count) =>
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('마일스톤 달성: $count!')),
          ),
      },
    ),
  ],
  child: BlocBuilder<CounterCubit, int>(
    builder: (context, count) => Text('$count'),
  ),
);

// 다이얼로그 내부에서도 안전하게 CounterCubit 조회:
await context.showBlocDialog<CounterCubit, void>(
  builder: (dialogContext) => AlertDialog(
    title: const Text('초기화할까요?'),
    actions: [
      TextButton(
        onPressed: () {
          dialogContext.read<CounterCubit>().emit(0);
          Navigator.of(dialogContext).pop();
        },
        child: const Text('확인'),
      ),
    ],
  ),
);
```

---

### Track B: 복잡 도메인 — `FlowBloc` & `ExplicitFlowBloc`

Dart 3 Record `FlowTransition<S, A, P> = (S state, Effect<A, P> effect)`를 반환하는 순수 동기 리듀서 기반 Bloc입니다.

**3줄 핵심 개념:**
1. **`reduce(state, action) -> (nextState, effect)`**는 다음 상태를 **동기적으로 계산**하고, 비동기 작업은 직접 `await`하지 않고 값(`Effect`)으로 반환합니다.
2. **`FlowMixin`**이 `nextState`를 먼저 발행한 뒤, 반환된 `Effect`를 `bloc_concurrency`·`CancelToken`·`bloc.close()`에 맞춰 자동 취소하며 실행합니다.
3. **조합 함수**로 코드젠 없이 자식 리듀서를 연결합니다 — **`.scoped`**(항상 존재하는 자식), **`.optional`**(nullable 자식, `null` 전이 시 자동 취소), **`.keyed`**(`Map<K, CS>` 동적 목록, 키 삭제 시 자동 취소).

```dart
// 간단한 사용 예: 순수 reduce + 옵셔널 자식 조합
FlowTransition<S, A, P> coreReduce(S s, A a) => switch (a) {
  LoadTapped() => s.copyWith(loading: true).withEffect(Effect.task(...)),
  _ => s.pure(),
};
final composed = coreReduce.optional(child: detailReduce, scopeKey: 'detail', ...);
```

> **공식 개념 문서:** [The Elm Architecture](https://guide.elm-lang.org/architecture/) · [The Composable Architecture (TCA)](https://github.com/pointfreeco/swift-composable-architecture) · [Bloc 공식 문서](https://bloclibrary.dev/)
> **권장 사용법:** 일상 개발에서는 동봉된 [`skills/bloc-arch-flow`](skills/bloc-arch-flow/SKILL.md)로 AI 에이전트에게 Track B 리듀서·조합 배선을 맡기는 것을 권장하며, 패러다임을 학습하고 싶을 때만 에이전트에게 학습 가이드를 요청하세요.

#### `FlowBloc` vs `ExplicitFlowBloc` (미등록 액션 동작 차이)

| 클래스 | 핸들러 등록 방식 | 미등록 액션 전달 시 동작 | 추천 상황 |
| :--- | :--- | :--- | :--- |
| **`FlowBloc<A, S, P>`** | 기본 루트 `onFlow<A>(transformer: concurrent())` 자동 등록 | `A`의 모든 서브타입이 `reduce`로 전달됨. | 액션별 별도 동시성 정책이 필요 없는 표준 순수 리듀서 화면. |
| **`ExplicitFlowBloc<A, S, P>`** | `registerFlows()`에서 `onFlow<SubAction>(transformer: ...)` 명시 등록 | **암묵적 루트 폴백 없음** — 미등록 액션 전달 시 표준 `bloc` `StateError` 발생. | `restartable`/`droppable`/`sequential` 등 액션별 동시성 정책 누락을 원천 차단해야 하는 복잡 도메인. |
| **`FlowMixin<A, S, P>`** | 임의의 `Bloc<A, S>` 서브클래스에 믹스인 (`HydratedBloc`, `ReplayBloc` 등) | 생성자에서 `initFlow()` 또는 `onFlow<SubAction>()` 호출. | 커스텀 `Bloc` 확장 시. |

*(UI 이펙트가 없는 경우 `StateFlowBloc<A, S>`, `ExplicitStateFlowBloc<A, S>`, `StateFlowMixin<A, S>`를 사용하세요 — `Never` 타입 불필요.)*

```dart
import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc_arch_flow/flutter_bloc_arch_flow.dart';

String computeSummary(List<String> items) => '${items.length}개 항목';

final class CatalogBloc extends ExplicitFlowBloc<CatalogAction, CatalogState, CatalogUiEffect> {
  CatalogBloc() : super(const CatalogState());

  @override
  void registerFlows() {
    onFlow<QueryChanged>(
      transformer: restartable<QueryChanged>().debounced(const Duration(milliseconds: 250)),
    );
    onFlow<AddToCartTapped>(transformer: droppable());
    onFlow<ComputeSummaryTapped>(transformer: restartable());
    onFlow<SearchCompleted>();
    onFlow<SummaryComputed>();
  }

  @override
  FlowTransition<CatalogState, CatalogAction, CatalogUiEffect> reduce(
    CatalogState state,
    CatalogAction action,
  ) =>
      switch (action) {
        QueryChanged(:final query) => state
            .copyWith(query: query, connection: ConnectionState.waiting)
            .withEffect(
              Effect.task(
                (token) => searchCatalog(query, cancelToken: token),
                onSuccess: SearchCompleted.new,
                onFailure: (e, _) => SearchFailed(e.toString()),
              ),
            ),
        ComputeSummaryTapped() => state
            .copyWith(connection: ConnectionState.active)
            .runInIsolate(
              computeSummary,
              state.itemNames,
              onSuccess: SummaryComputed.new,
              onFailure: (e, _) => SearchFailed(e.toString()),
            ),
        SearchCompleted(:final items) => state
            .copyWith(items: items, connection: ConnectionState.done)
            .pure(),
        SummaryComputed(:final summary) => state
            .copyWith(summary: summary, connection: ConnectionState.done)
            .pure(),
        _ => state.pure(),
      };
}
```

---

## 핵심 사용성 확장 & 유틸리티

### 1. 상태 전이 및 이펙트 확장
- **`FlowStateExtension`**: `state.pure()`, `state.withEffect(effect)`, `state.send(action)`, `state.present(uiEffect)`, `state.runInIsolate(callback, message, onSuccess: ..., onFailure: ...)`
- **`FlowTransitionExtension`**: `.mapState(...)`, `.andEffect(...)`, `.andPresent(...)`
- **`Effect`**: `.none()`, `.send(action)`, `.present(uiEffect)`, `.run(body)`, `.task(work, onSuccess:, onFailure:)`, `.stream(create, onData:)`, `.cancelScope(scopeKey)`, `.merge([...])`, `.mergedWith(other)`
- **`CancelToken`**: `Completer<void>` 기반 제로 오버헤드 `extension type` (`isCancelled`, `whenCancelled`, `cancel()`).

### 2. 무코드젠 리듀서 조합 (`ReducerExtension`)
순수 함수 `Reducer<A, S, P>`를 클로저 모디파이어로 조합합니다:
- `.combinedWith(other)` — 두 리듀서를 순차 체이닝하고 이펙트를 병합합니다.
- `.scoped(...)` — 항상 존재하는 자식 리듀서를 합성합니다 (자식 먼저 → 부모 나중, `DelegateAction` 수신 최적화).
- `.optional(...)` — 옵셔널 자식 리듀서를 합성합니다 (부모 먼저 → `non-null -> null` 전이 시 자동으로 `Effect.cancelScope(scopeKey)`를 발행해 자식 비동기/스트림을 즉시 취소).
- `.keyed(...)` — `Map<K, CS>` 동적 컬렉션 자식 리듀서를 합성(`getStates:`/`setStates:`)하며, 제거된 키의 이펙트를 자동 취소합니다.

### 3. 백그라운드 Isolate 연산 (`IsolateTask`)
최상위/정적 순수 함수를 백그라운드 Isolate에서 안전하게 실행합니다 (모바일/데스크톱은 `Isolate.run`, 웹은 자동으로 인라인 폴백):
- `state.runInIsolate(topLevelFn, message, onSuccess: ..., onFailure: ...)`
- `topLevelFn.inIsolate(message, onSuccess: ..., onFailure: ...)`
- `IsolateTask(topLevelFn, message).toEffect(...)`

### 4. 생명주기 Enum, 트랜스포머, 옵저버 & Context 헬퍼
- **`Result`** (`success`, `failure`, `.when` / `.maybeWhen`, 순수 Dart `bloc_arch_flow`) 및 `flutter_bloc_arch_flow`의 **`ConnectionStateExtension`** (`.isBusy`, `.when`, `.maybeWhen`, `.toSnapshot`) · **`AsyncSnapshotExtension`** (`.isRefreshing`, `.when`, `.maybeWhen`, `.mapData`).
- **`EventTransformerExtension`**: `restartable<E>().debounced(duration)`, `concurrent<E>().throttled(duration)`, `debounceRestartable<E>(duration)`.
- **`FlowObserverMixin on BlocObserver`**: `onPresentation(bloc, effect)` 및 `onEffectCompleted(bloc, result)` 훅 추가.
- **`BlocContextExtension`**: `context.sendAction<B, A>(action)`, `context.showBlocDialog<B, T>(...)`, `context.showBlocBottomSheet<B, T>(...)`.

---

## 테스트 가이드

별도 커스텀 테스트 프레임워크 없이 표준 `bloc_test`, `fake_async`, `expectLater(bloc.presentation, ...)`를 그대로 사용합니다:

```dart
test('구독 전 발행된 이펙트도 FIFO 버퍼링되어 수신된다', () async {
  final cubit = CounterCubit();
  for (var i = 0; i < 5; i++) {
    cubit.increment();
  }
  await expectLater(cubit.presentation, emits(isA<ShowMilestoneSnackBar>()));
  await cubit.close();
});
```

---

## 마이그레이션 가이드: v1.1.0 → v2.0.0

v2.0.0은 `fpdart` 강결합, 런타임 테스트 의존성 오염, `Action.none` 보일러플레이트, 1-hop 리듀서 단절을 근본 해결한 메이저 재설계 버전입니다.

| v1.1.0 | v2.0.0 |
| :--- | :--- |
| `MviCubit<Intent, State, Effect>` | `Cubit<State> with PresentationMixin<Effect>` (Track A) |
| `emitEffect(effect)` / `effects` | `emitPresentation(effect)` / `presentation` + `PresentationListener` |
| `TcaBloc<Action, State, Env>` | `FlowBloc<Action, State, UiEffect>` 또는 `ExplicitFlowBloc<Action, State, UiEffect>` (의존성은 생성자 주입) |
| `TcaReducer.pure(newState: s, action: Action.none)` | `s.pure()` (더미 `none` 액션 불필요) |
| `TcaEffect` (`fpdart` `TaskEither`) | `Effect.task` / `Effect.run` / `Effect.stream` |
| `parallelEffectBuilder` | `Effect.merge([...])` / `.mergedWith(...)` |
| `TcaBlocTestSuite` / `MviCubitTestSuite` | 표준 `bloc_test` + `fake_async` + `expectLater(bloc.presentation, ...)` |

Track A와 Track B가 모두 구현된 실행 가능한 데모 앱은 [`example/`](example/)에서 확인할 수 있습니다.
