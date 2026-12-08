# Pigeon Native Interop 적용 기록

Flutter 3.50에서 **Pigeon Native Interop**이 Preview로 공개됐다. Dart와 네이티브 사이의 통신을 플랫폼 채널의 메시지 전달이 아니라 **직접 함수 호출**로 바꾸는 기술이다.

이 저장소는 그 기술을 실제 기능 10개에 적용해보면서 세 가지를 정리한 기록이다.

- **왜 나왔나** — 기존 Platform Channel의 어떤 구조적 한계를 겨냥하는가
- **무엇이 달라지나** — 코드와 실행 경로가 구체적으로 어떻게 바뀌는가
- **언제 쓰나** — 어떤 기능에 쓰고 어떤 기능엔 쓰지 말아야 하는가

각 기능을 **기존 방식과 새 방식 양쪽으로 구현해** 같은 조건에서 비교했다.

| | |
|---|---|
| Flutter / Dart | 3.50.1 / 3.14.0 |
| 검증 환경 | Android 에뮬레이터(API 35) · iOS 시뮬레이터(26.2) · iPhone 16 실기기(26.3.1) |
| 통합 테스트 | 76개, 세 환경 전부 통과 |

---

## 목차

- [1. 왜 나왔나](#1-왜-나왔나)
  - [Platform Channel이 하던 일](#platform-channel이-하던-일)
  - [Pigeon이 먼저 해결한 것, 남겨둔 것](#pigeon이-먼저-해결한-것-남겨둔-것)
- [2. 무엇이 달라지나](#2-무엇이-달라지나)
  - [실행 경로](#실행-경로)
  - ["새로운 방식"은 하나가 아니다](#새로운-방식은-하나가-아니다)
  - [안정화 상태](#안정화-상태)
- [3. 코드로 보는 차이](#3-코드로-보는-차이)
- [4. 언제 쓰나](#4-언제-쓰나)
- [5. 적용한 기능](#5-적용한-기능)
- [6. 프로젝트 구조](#6-프로젝트-구조)
- [7. 실행](#7-실행)
- [8. 참고](#8-참고)

---

## 1. 왜 나왔나

### Platform Channel이 하던 일

`MethodChannel`로 네이티브를 부르면, 함수 호출이 **메시지로 변환되어 엔진의 큐를 거친다.**

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/diagrams/01-platform-channel-dark.png">
  <img alt="MethodChannel 호출이 엔진 큐를 왕복하는 과정" src="assets/diagrams/01-platform-channel-light.png" width="640">
</picture>

인자를 직렬화해 큐에 넣고, 네이티브가 꺼내서 **메서드 이름 문자열로 분기**해 처리한 뒤, 결과를 다시 직렬화해 돌려보낸다.

이 구조가 강제하는 것이 셋이다.

| 제약 | 내용 |
|---|---|
| **비동기 강제** | 큐를 거치므로 반환이 항상 `Future`다. 상수 하나를 읽어도 `await`가 붙는다. |
| **직렬화 비용** | 모든 인자와 반환값이 코덱을 통과한다. 데이터가 크면 비용도 커진다. |
| **문자열 계약** | 채널 이름과 메서드 이름이 Dart·Kotlin·Swift 세 곳에 문자열로 흩어진다. 한쪽만 고쳐도 컴파일은 통과하고 런타임에 터진다. |

### Pigeon이 먼저 해결한 것, 남겨둔 것

기존 Pigeon은 세 번째 문제를 해결했다. Dart로 계약을 정의하면 양쪽 코드를 생성해주니 문자열을 손으로 맞출 일이 없다.

하지만 **생성된 코드 안에서는 여전히 플랫폼 채널을 썼다.** 첫째·둘째 제약은 그대로였다.

```dart
// 기존 Pigeon 생성물
Future<String> getDeviceModel() async {
  const channel = BasicMessageChannel<Object?>(...);   // 채널 그대로
  final reply = await channel.send(null);              // 직렬화 + await
  return reply[0] as String;
}
```

**Pigeon Native Interop은 여기서 전송 계층만 교체한다.** 계약을 정의하는 방식은 그대로 두고, 생성되는 코드가 채널 대신 JNI/FFI를 직접 호출하게 만든다.

```dart
// Pigeon Native Interop 생성물
String getDeviceModel() {              // Future 아님
  return _bindings.getDeviceModel();   // JNI / FFI 직접 호출
}
```

---

## 2. 무엇이 달라지나

### 실행 경로

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/diagrams/02-execution-path-dark.png">
  <img alt="MethodChannel 과 Direct Native Interop 의 실행 경로 비교" src="assets/diagrams/02-execution-path-light.png">
</picture>

### "새로운 방식"은 하나가 아니다

공식 문서(`docs.flutter.dev/interop`)는 상호운용 도구를 **두 축**으로 나눈다. 이걸 먼저 구분해야 한다.

| | Bottom-up | Top-down |
|---|---|---|
| **도구** | JNIgen (Java/Kotlin) · FFIgen (C/Objective-C) | Pigeon Native Interop |
| **출발점** | 이미 존재하는 네이티브 API | 내가 정의한 Dart 계약 |
| **생성 방향** | 네이티브 → Dart 바인딩 | Dart 계약 → 양쪽 인터페이스 |
| **네이티브 코드** | 쓰지 않는다 | Kotlin/Swift 구현체를 직접 쓴다 |
| **Dart 코드** | 플랫폼별로 갈린다 | 한 벌 |
| **메모리 관리** | 직접 (`using`, `release`) | 생성 코드가 처리 |

**Pigeon Native Interop은 JNIgen/FFIgen의 형제가 아니라 그 위에 얹힌 래퍼다.** 내부적으로 둘을 호출해 바인딩을 만든다. 런타임에 일어나는 일은 셋 다 같다 — JNI/FFI 직접 호출이다.

> 진짜 갈라지는 지점은 `MethodChannel` ↔ `(JNIgen · FFIgen · Pigeon NI)` 한 군데뿐이다.

어느 쪽을 쓸지는 기능의 성격이 정한다.

| 그 기능이… | 쓸 것 |
|---|---|
| OS나 기존 라이브러리에 **이미 있다** (`Build.MODEL`, `UIDevice`) | **Bottom-up** — 감싸기만 하면 된다 |
| **내 로직**을 네이티브에 작성해야 한다 (암복호화, 이미지 처리) | **Top-down** — 계약부터 정의한다 |

### 안정화 상태

| 기술 | 상태 |
|---|---|
| MethodChannel · `dart:ffi` · FFIgen · JNIgen · Pigeon(platform channels) | Stable |
| **Pigeon (native interop)** | **Preview — 프로덕션 비권장** |
| swiftgen (순수 Swift) | Experimental |

---

## 3. 코드로 보는 차이

기능 #5(키-값 저장소)에서 같은 동작을 양쪽으로 구현한 것이다.

**MethodChannel** — 메서드 이름 분기, 인자 추출, null 검사, 타입 캐스팅, 에러 응답을 전부 손으로 쓴다.

```kotlin
"remove" -> {
  val key = call.argument<String>("key")
  if (key == null) {
    result.error("bad-args", "key 가 필요합니다", null)
  } else if (!prefs.contains(key)) {
    result.success(false)
  } else {
    prefs.edit().remove(key).apply()
    result.success(true)
  }
}
```

**Pigeon Native Interop** — 생성된 인터페이스의 메서드만 채운다.

```kotlin
override fun remove(key: String): Boolean {
  if (!prefs.contains(key)) return false
  prefs.edit().remove(key).apply()
  return true
}
```

Dart 쪽 계약은 이 한 파일이 전부이고, 여기서 Kotlin·Swift·Dart 코드가 생성된다.

```dart
@ConfigurePigeon(PigeonOptions(
  kotlinOptions: KotlinOptions(useJni: true),                        // 전송을 JNI로
  swiftOptions: SwiftOptions(useFfi: true, ffiModuleName: 'Runner'),  // 전송을 FFI로
  // ...
))
@HostApi()
abstract class KeyValueStoreApi {
  void setString(String key, String value);
  String? getString(String key);
  bool remove(String key);
}
```

이 기능에서 Kotlin과 Swift가 각각 **절반으로 줄었다** (합계 141줄 → 125줄).

---

## 4. 언제 쓰나

- **네이티브 → Dart로 값을 밀어 넣어야 한다 (스트림)**
  - `@EventChannelApi`는 Native Interop과 **함께 쓸 수 없다.** 생성 단계에서 거부된다
  - `@FlutterApi`는 쓸 수 있다 (양 플랫폼 확인)
  - 전통적인 `EventChannel`이 가장 안전하다
- **무거운 작업을 UI 밖으로 빼야 한다**
  - Pigeon NI가 가장 유리하다. `Isolate.run` 안에서 **설정 없이** 호출된다
  - MethodChannel은 `RootIsolateToken` 전달과 `BackgroundIsolateBinaryMessenger` 초기화가 필요하다
- **그 외 일반적인 크로스플랫폼 플러그인**
  - Pigeon NI가 코드량·속도 모두 낫다. 단 Preview임을 감안
  - 무거운 네이티브 작업이면 `@async` — 대신 동기 표면이 사라진다

---

## 5. 적용한 기능

| # | 기능 | 방식 | 이 기능에서 본 것 |
|---|---|---|---|
| 1 | 기기 정보 | Bottom-up | 생성 파이프라인 구축 |
| 2 | 앱/패키지 정보 | Bottom-up | Android Context 확보 |
| 3 | 파일 경로 | Bottom-up | 객체 반환값 생명주기 |
| 4 | URL 열기 | Bottom-up | 메인 스레드 제약 |
| 5 | 키-값 저장소 | Top-down | Pigeon NI 전체 설정 |
| 6 | 보안 저장소 | Top-down | `@async`가 바꾸는 것 |
| 7 | 카메라 권한 | Bottom-up | Bottom-up이 막히는 지점 |
| 8 | 센서 스트림 | Bottom-up | Pigeon NI가 막히는 지점 |
| 9 | 이미지 처리 | Top-down | 대용량 바이트 + Background Isolate |
| 10 | 연결 상태 | Top-down | `@FlutterApi` 역방향 호출 |

기능 선정은 pub.dev 30일 다운로드 수를 근거로 했다 (`path_provider` 11.6M, `url_launcher` 10.6M, `shared_preferences` 10.0M …).

---

## 6. 프로젝트 구조

기능마다 **공통 인터페이스 1개 + 구현체 2개**를 두고, 비교 페이지가 둘을 같은 조건으로 실행한다.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/diagrams/03-feature-layout-dark.png">
  <img alt="공통 인터페이스가 두 구현체로 갈라져 비교 페이지로 모이는 구조" src="assets/diagrams/03-feature-layout-light.png" width="420">
</picture>

기능 바깥은 이렇게 나뉜다.

| 경로 | 역할 |
|---|---|
| `pigeons/` | Top-down 계약 — 진실의 원천 |
| `lib/gen/` | 생성물(`android` · `ios` · `pigeon`). 커밋하되 분석 대상에서 제외 |
| `lib/shared/measurement.dart` | 반복 호출 + p50/p95/p99 측정 |
| `tool/generate.sh` | 생성 순서를 고정하는 스크립트 |
| `docs-src/diagrams/` · `tool/render_diagrams.sh` | README 다이어그램 소스(`.mmd`)와 렌더 스크립트 |
| `tool/jnigen_android.dart` · `tool/ffigen_apple.dart` | 플랫폼당 생성기 설정 하나씩 |
| `integration_test/` | 76개 테스트, `all_tests.dart` 가 진입점 |

**생성기 설정은 기능별로 나누지 않고 플랫폼당 하나만 둔다.** 기능마다 두면 두 기능이 같은 클래스(`android.content.Context` 등)를 요구할 때 동일한 extension type이 두 번 생성되어 충돌한다.

---

## 7. 실행

```bash
# 바인딩 재생성 (순서가 중요하다 — 스크립트가 고정한다)
./tool/generate.sh

# 앱 실행
flutter run

# 검증
flutter test integration_test/all_tests.dart -d <device-id>
```

| 필요한 환경 | |
|---|---|
| Flutter | 3.50.0 이상 (Pigeon NI가 요구) |
| JDK | 17–21 — JNIgen은 `JAVA_HOME`이 아니라 Flutter의 `jdk-dir`를 쓴다 |
| Xcode | Command Line Tools (FFIgen의 libclang) |

---

## 8. 참고

**공식 문서**

- [Native interop 개요](https://docs.flutter.dev/interop)
- [Pigeon](https://docs.flutter.dev/interop/pigeon) · [FFIgen](https://docs.flutter.dev/interop/ffigen) · [JNIgen](https://docs.flutter.dev/interop/jnigen) · [dart:ffi](https://docs.flutter.dev/interop/dart-ffi)
- [Platform channels](https://docs.flutter.dev/platform-integration/platform-channels)
- [Pigeon Native Interop 가이드](https://github.com/flutter/packages/blob/main/packages/pigeon/native_interop_guide.md)

**공식 예제**

- [flutter/demos — native_interop_demos](https://github.com/flutter/demos/tree/main/native_interop_demos)
- [pigeon — native_interop_app](https://github.com/flutter/packages/tree/main/packages/pigeon/example/native_interop_app)
- [shared_preferences](https://github.com/flutter/packages/tree/main/packages/shared_preferences) — Pigeon NI 적용 실사례
