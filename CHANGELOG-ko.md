[한국어](CHANGELOG-ko.md) | [English](CHANGELOG.md)

---

## 2.0.2 (`bloc_arch_flow`)

### 리팩터링 & 문서

* `FlowObserverMixin`을 `packages/bloc_arch_flow/lib/src/observer.dart`로 분리하여 `lib/src/` 내부 순환 참조를 완전히 제거(100% 단방향 DAG)했습니다.
* `skills/bloc-arch-flow/references/pure-reducer-guide.md`에 온디맨드 순수 리듀서 퀵 가이드와 MVI(Cycle.js, Orbit MVI)·Elm·TCA·Bloc 공식 문서를 추가했습니다.

---

## 2.0.1

### 문서 & 테스트

* 루트 및 각 패키지 `README`에 **"왜 `bloc_arch_flow`인가?"** 문제 → 해결 매핑 표와 점진적 도입 가이드를 추가했습니다.
* 실전 생태계 연동 테스트(`error_guard` 경계, 영속성 믹스인 조합, `RepositoryProvider` DI + `AsyncSnapshotExtension` + `PresentationListener` 네비게이션)를 추가했습니다.
* `skills/bloc-arch-flow`에 `references/anti-patterns.md`(가능/불가 경계 및 가드레일), `references/integrations.md`, `error-guard` 스킬 위임 및 동반 패키지 공식 문서 링크를 반영했습니다.

---

## 2.0.0

### 호환성 변경 (Breaking Changes)

* **`bloc` · `flutter_bloc` 중심 v2.0 전면 재설계:** 기존 `MviCubit`, `TcaBloc`, `TcaEffect`, `TcaReducer`, `LogicState`, `BlocArchMvi`, `BlocArchTca` 및 커스텀 `test_suite` 클래스를 제거했습니다.
* **Pub Workspace 모노레포 분리:** 순수 Dart 패키지 `packages/bloc_arch_flow`(Flutter SDK 의존 0건)와 Flutter 바인딩 패키지 `packages/flutter_bloc_arch_flow`(`bloc_arch_flow` 자동 re-export)로 완전 분리했습니다.
* **에이전트 스킬 제공:** `build_runner` 코드젠 대신 무코드젠 사용성을 제공하는 `skills/bloc-arch-flow/SKILL.md`(`references/patterns.md`, `references/migration-v2.md` 포함)를 추가했습니다.
* **의존성 정화:** 런타임 `dependencies`에서 `fpdart`, `flutter_test`, `bloc_test`, `mocktail`을 완전히 제거했습니다.

### 기능 (Feat)

* **Track A — 버퍼링 기반 일회성 UI 이펙트 채널:** `PresentationChannel<P>`(FIFO 버퍼링, 단일 소비자 assert, 안전 드레인), `PresentationSource<P>`, `PresentationMixin<P> on Closable`, 그리고 표준 `MultiBlocListener`와 호환되는 `PresentationListener`를 추가했습니다.
* **Track B — 순수 리듀서 & 값 기반 이펙트:** `FlowMixin<A, S, P>`, `FlowBloc<A, S, P>`, `ExplicitFlowBloc<A, S, P>`(암묵적 폴백 없는 명시적 `registerFlows()`), 그리고 `Never` 타입이 필요 없는 `StateFlowBloc`/`ExplicitStateFlowBloc`/`StateFlowMixin` 별칭을 추가했습니다.
* **값 기반 `Effect<A, P>` & `CancelToken`:** `none`, `send`, `present`, `run`, `task`, `stream`, `cancelScope`, `merge`, `mergedWith`와 제로 오버헤드 `extension type CancelToken`을 추가했습니다.
* **무코드젠 리듀서 조합 (`ReducerExtension`):** `.combinedWith`, `.scoped`, `.optional`(닫힘 시 자동 `cancelScope`), `.keyed`(키 제거 시 자동 `cancelScope`)를 추가했습니다.
* **백그라운드 Isolate 연산:** 웹 폴백을 지원하는 `IsolateTask<M, R>`, `callback.inIsolate`, `state.runInIsolate`를 추가했습니다.
* **사용성 확장 & Flutter 헬퍼:** `FlowStateExtension`, `FlowTransitionExtension`, `EventTransformerExtension`(`.debounced`, `.throttled`), `debounceRestartable`, `Result`, `ConnectionStateExtension`(`.isBusy`, `.when`, `.maybeWhen`, `.toSnapshot`), `AsyncSnapshotExtension`(`.isRefreshing`, `.when`, `.maybeWhen`, `.mapData`), `FlowObserverMixin`, `BlocContextExtension`(`sendAction`, `showBlocDialog`, `showBlocBottomSheet`)를 추가했습니다.
* **예제 앱 및 문서 전면 개편:** `fpdart`/`freezed` 없는 2-탭(Track A / Track B) 데모 앱과 통과하는 위젯 테스트로 `example/`을 재작성하고 v2.0 문서 및 마이그레이션 가이드를 반영했습니다.

---

## 1.1.0

### 기능 (Feat)

- **새로운 테스트 프레임워크 도입**: `BlocTestSuite`와 전용 테스트 스위트 기반 클래스(`MviCubitTestSuite`, `TcaBlocTestSuite`)를 추가하여 더욱 구조적이고 선언적인
  방식으로 테스트 코드를 작성할 수 있게 되었습니다. 이를 통해 테스트 코드의 유지보수성과 가독성이 향상됩니다.
- **테스트 유틸리티 믹스인 추가**: `TestSuiteUtilityMixin`을 도입하고 `whenSuccessTask`, `whenFailureTask`와 같은 헬퍼 메서드를 포함시켜, 테스트에서 비동기
  작업을 모킹(Mocking)하는 과정을 단순화했습니다.
- **특화된 테스트 함수 구현**: 각 패턴에 맞는 전용 테스트 함수들(MVI용 `testCubitGroup`, `testSideEffect`, `testPureState`; TCA용 `testReducer`)을
  추가하여 각 테스트 케이스의 목적을 명확히 하고 표현력을 높였습니다.

### 리팩토링 (Refactor)

- **코어 아키텍처 개선**: `BlocArchMvi`와 `BlocArchTca`의 내부 구조를 리팩토링하여 새로운 테스트 프레임워크에 더 잘 맞도록 했으며, 2.0.0 릴리즈에 예정된 변경 사항에 대비했습니다.
- **타입 안전성 강화**: 테스트 스위트 클래스에 더 구체적인 제네릭 제약 조건을 적용하여 컴파일 타임 안전성을 확보하고 흔한 타입 오류를 방지합니다.
- **이전 API 사용 중단**: 사용 중단 예정인 클래스와 메서드에 명확한 메시지를 표기하여 사용자들이 새로운, 개선된 API로 전환하도록 유도했습니다. 이는 다음 메이저 릴리즈(2.0.0)에서의 브레이킹
  체인지(breaking change)에 대비한 사전 작업입니다.

### 기타 (Chore)

- **의존성 업데이트**: 최신 `bloc` 및 `fpdart` 패키지와의 호환성을 확보했습니다.
- **문서 보강**: 새로 추가된 모든 클래스와 메서드에 대한 문서와 코드 주석을 개선했습니다.

---

## 1.0.3

### 스타일

- 일관성을 위해 Dart 코드 서식을 리팩터링했습니다.

### 문서

- 잘못된 문서를 수정했습니다.

## 1.0.2

### 스타일

- 프로젝트 전체의 일관성을 위해 Dart 코드 서식을 업데이트했습니다.

## 1.0.1

### 문서

- 문서 링크를 업데이트했습니다.

## 1.0.0

- 최초 릴리스.
- MVI 및 TCA BLoC 구현을 추가했습니다.
- 포괄적인 테스트 스위트를 포함했습니다.