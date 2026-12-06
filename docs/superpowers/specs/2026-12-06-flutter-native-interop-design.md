# Flutter ↔ Native 상호운용 비교 프로젝트 설계

작성일: 2026-12-06

## 1. 목적

Flutter에서 네이티브 기능을 구현하는 두 계열의 방식을 같은 기능으로 나란히 구현해 비교한다.

- **기존 방식**: MethodChannel (Platform Channel)
- **새로운 방식**: Direct Native Interop (Flutter 3.50 / Dart 3.14에서 정식 안정화)

단순한 코드 예제 모음이 아니라, 두 방식이 **무엇을 다르게 만드는지**(코드량, 동기/비동기, 스레드, 메모리 관리, 플랫폼 커버리지)를 실제로 돌려보며 확인하는 것이 목표다.

## 2. 범위

| 항목 | 내용 |
|---|---|
| 대상 플랫폼 | Android, iOS |
| 제외 | Web, Windows, Linux, macOS |
| 산출물 | 실행 가능한 단일 Flutter 앱 + 기능별 비교 페이지 |

Web/데스크톱을 제외하는 이유: Pigeon Native Interop이 Android/iOS/macOS만 지원하고, `dart:ffi`는 Web에서 사용할 수 없다. 비교 자체가 성립하지 않는다.

## 3. 환경

검증 완료 (2026-12-06):

| 항목 | 버전 |
|---|---|
| Flutter | 3.50.1 stable |
| Dart | 3.14.0 |
| Xcode | 26.2 (libclang 포함 → FFIgen 가능) |
| Android SDK | 36.0.0 |
| JNIgen용 JDK | Android Studio JBR, javac 21.0.10 (요구사항 17–21 충족) |
| CocoaPods | 1.16.2 |
| 테스트 기기 | iOS 26.3.1 실기기, Android 에뮬레이터 (Pixel 9 API 35) |

JNIgen은 `JAVA_HOME`이 아니라 Flutter의 `jdk-dir`를 사용한다. 이 환경에서는 별도 설정이 필요 없다.

## 4. 기술 배경

### 4.1 두 가지 접근 방식

공식 문서(`docs.flutter.dev/interop`)는 상호운용 도구를 두 축으로 분류한다.

**Bottom-up — FFIgen / JNIgen**

이미 존재하는 네이티브 API에서 출발해 그것을 그대로 반영하는 Dart 바인딩을 생성한다.

```
기존 네이티브 API  ──생성──▶  Dart 바인딩  ──▶  Dart에서 직접 호출
```

- 네이티브 코드를 작성하지 않는다
- 생성된 Dart API가 플랫폼의 모양을 그대로 띤다 → Dart 코드가 플랫폼별로 갈린다
- 메모리 생명주기와 스레딩을 직접 관리해야 한다

**Top-down — Pigeon Native Interop**

하나의 Dart 스키마에서 출발해 플랫폼별 인터페이스를 생성한다.

```
Dart 계약  ──생성──▶  Dart 호출부 + 네이티브 인터페이스  ──▶  네이티브 구현체는 직접 작성
```

- Dart 코드가 플랫폼 간 동일하다
- 타입 안전성, 데이터 변환, 메모리 안전성을 Pigeon이 처리한다
- Preview 단계다

### 4.2 둘의 관계

Pigeon Native Interop은 JNIgen/FFIgen의 형제가 아니라 **그 위에 얹힌 래퍼**다. 내부적으로 FFIgen(iOS/macOS)과 JNIgen(Android)을 호출해 바인딩을 만든다. 런타임에 일어나는 일은 동일하다 — 둘 다 JNI/FFI를 통한 직접 함수 호출이다.

진짜 갈라지는 지점은 `MethodChannel` ↔ `(JNIgen / FFIgen / Pigeon NI)` 한 군데뿐이다.

### 4.3 안정화 상태

| 기술 | 상태 |
|---|---|
| MethodChannel | Stable |
| `dart:ffi` | Stable |
| FFIgen (C, Objective-C) | Stable |
| JNIgen (Java, Kotlin) | Stable |
| Pigeon (platform channels) | Stable |
| **Pigeon (native interop)** | **Preview — 프로덕션 비권장** |
| swiftgen (순수 Swift) | Experimental |

### 4.4 3계층 모델

공식 문서가 제시하는 계층 구조. 이 프로젝트의 구조적 근거가 된다.

| 계층 | 내용 | 해당 기술 |
|---|---|---|
| Layer 1 | 저수준 바인딩. 수동 메모리/스레드 관리 | `dart:ffi`, FFIgen, JNIgen |
| Layer 2 | 관용적 Dart API. 변환·생명주기 자동 | Pigeon, `sqlite3` |
| Layer 3 | 프레임워크 플러그인. Context/생명주기 은닉 | Flutter Plugin API |

## 5. 검증된 사실과 함정

구현 전에 공식 문서와 생성 코드로 확인한 사항. 2차 자료와 다른 부분이 있다.

### 5.1 `createWithNativeInteropApi()`는 동기 API가 아니다

Pigeon NI는 Dart 표면을 **두 개** 생성한다.

```dart
// ① 동기 — native interop 전용
abstract class XxxApiForNativeInterop {
  static XxxApiForNativeInterop? getInstance({String channelName});
  void doSomething();              // Future 아님
}

// ② Future 기반 — 포터블
class XxxApi {
  factory XxxApi.createWithNativeInteropApi({...});
  Future<void> doSomething() async {...}
}
```

`createWithNativeInteropApi()`는 ②를 반환한다. 전송 방식만 JNI/FFI로 바뀌고 API 표면은 Future를 유지한다. 공식 예제 앱도 ②를 사용한다. **진짜 동기 호출을 쓰려면 `XxxApiForNativeInterop.getInstance()`를 직접 사용해야 한다.**

비교 페이지에서는 이 차이를 명시적으로 드러낸다.

### 5.2 JNIgen은 컴파일된 바이트코드를 읽는다

JNIgen은 `.class` 파일을 파싱한다. Pigeon 스키마를 바꾸고 Kotlin을 아직 컴파일하지 않았다면 생성이 실패한다.

```bash
cd android && ./gradlew compileReleaseKotlin   # 먼저
dart run pigeon --input ...                    # 그다음
```

standalone 앱에서 JNIgen은 기본적으로 `build/app/tmp/kotlin-classes/release`를 찾는다. 이 순서를 스크립트로 고정한다.

### 5.3 Pigeon NI가 지원하지 않는 것

- `@TaskQueue` — 코드 생성 에러
- `@EventChannelApi` — 미지원
- `@ProxyApi` — 미지원

스트림이 필요하면 `useFfi`/`useJni` 없는 별도 Pigeon 파일로 분리하거나 Bottom-up으로 가야 한다. 기능 #8이 이 한계를 직접 다룬다.

### 5.4 Android Context는 `package:jni_flutter`가 해결한다

Bottom-up으로 Android 기능을 짤 때 대부분 Context가 필요하다. `jni_flutter`가 `androidApplicationContext` 전역을 제공하므로 **Kotlin 코드 없이** 해결된다. 공식 `android_toast_demo`의 `MainActivity.kt`는 빈 클래스다.

```dart
using((arena) {
  final context = androidApplicationContext
      .as(Context.type, releaseOriginal: true)..releasedBy(arena);
  // ...
});
```

### 5.5 JNI 객체 생명주기

- JNI 래퍼는 Java global reference를 사용하며 **활성 참조 5만 개 제한**이 있다
- `.release()` 또는 `using()` 블록 필수
- Dart의 `is`/`as`는 Java 런타임 타입을 검사하지 않는다 → `x.isA(Foo.type)`, `x.as(Foo.type)` 사용
- 디버깅: `Jni.captureStackTraceOnRelease = true`

### 5.6 스레드

- JNIgen/FFIgen 호출은 **호출한 스레드에서 동기 실행**된다
- 플랫폼 스레드가 필요한 API는 `dart:ui`의 `runOnPlatformThread` 사용
- 무거운 동기 호출을 UI isolate에서 하면 프레임이 드랍된다
- "직접 호출 가능"과 "스레드 제약 해소"는 다른 이야기다

### 5.7 직접 호출이 zero-copy를 뜻하지 않는다

Pigeon NI에서 경계를 **직접** 넘는 타입은 `bool`, `int`, `double`, `String`, enum, `Uint8List`, `Int32List`, `Int64List`, `Float64List`뿐이다. 데이터 클래스, `List`, `Map`, `Object`는 호출당 하나의 버퍼로 인코딩된다.

## 6. 아키텍처

기능마다 **공통 인터페이스 1개 + 구현체 2개**를 둔다. 비교 페이지가 두 구현체를 같은 타입으로 주입받아 동일한 호출을 실행한다.

```
         DeviceInfo (abstract interface class)
                │
      ┌─────────┴─────────┐
      │                   │
MethodChannelDeviceInfo   NativeInteropDeviceInfo
      │                   │
  invokeMethod       JNIgen / FFIgen 바인딩
      │                   │
  Kotlin/Swift 핸들러   (네이티브 코드 없음)
```

같은 인터페이스를 쓰는 이유는 비교 페이지가 두 방식을 동일 조건으로 호출해야 측정이 공정하기 때문이다. 생성된 바인딩은 구현체 안에만 두고 상위로 노출하지 않는다.

### 6.1 폴더 구조

```
lib/
  features/
    f01_device_info/
      device_info.dart                 # 공통 인터페이스 + 결과 모델
      method_channel/
        mc_device_info.dart
      native_interop/
        ni_device_info.dart            # 조건부 import 진입점
        ni_device_info_android.dart
        ni_device_info_ios.dart
      device_info_page.dart            # 비교 UI
    f02_package_info/
    ...
  gen/                                 # JNIgen/FFIgen 생성물 (커밋함)
    android/
    ios/
  shared/
    comparison_scaffold.dart           # 공통 비교 UI
    measurement.dart                   # 반복 호출 + p50/p95 측정
  main.dart                            # 기능 목록 → 각 비교 페이지
pigeons/                               # Top-down 기능의 Pigeon 정의
tool/
  jnigen_android.dart                  # Android 바인딩 (앱 전체에서 하나)
  ffigen_apple.dart                    # iOS 바인딩 (앱 전체에서 하나)
  add_ios_source.py                    # Xcode 프로젝트에 Swift 파일 등록
  generate.sh                          # 빌드 순서를 고정하는 스크립트
android/app/src/main/kotlin/           # MethodChannel 핸들러 + Pigeon 구현체
ios/Runner/
docs/
```

생성물을 커밋하는 이유: 생성에 Android SDK/Xcode 툴체인이 필요하므로, 저장소를 받은 사람이 코드를 바로 읽을 수 있어야 한다. `analysis_options.yaml`에서 `lib/gen/**`을 분석 대상에서 제외한다.

**생성기 설정은 기능별로 나누지 않고 플랫폼당 하나만 둔다.** 기능마다 설정 파일을 두면 두 기능이 같은 클래스(예: `android.content.Context`)를 요구할 때 동일한 extension type이 두 파일에 생성되어, 한 곳에서 둘 다 import 하는 순간 충돌한다. 어떤 기능이 어떤 클래스를 필요로 하는지는 설정 파일 안의 주석으로 구분한다.

### 6.2 비교 페이지가 보여줄 것

각 기능 페이지에서 두 방식을 같은 화면에 띄우고 다음을 표시한다.

| 항목 | 의도 |
|---|---|
| 결과값 | 두 방식이 같은 결과를 내는지 |
| `await` 필요 여부 | MethodChannel은 항상 Future, Bottom-up은 동기 |
| 반복 호출 p50 / p95 | 호출 경계 비용 차이 |
| 코드 줄 수 (Dart / Kotlin / Swift) | 보일러플레이트 차이 |

성능 수치는 이 기기·이 빌드에서의 관측값이며 일반화된 배율이 아니라는 점을 UI에 명시한다.

## 7. 기능 로드맵

기능 선정은 pub.dev 30일 다운로드 수(2026-12-06 조회)를 근거로 한다. 방식 배정 규칙: **OS나 기존 라이브러리가 이미 제공하면 Bottom-up, 내 로직을 네이티브에 작성해야 하면 Top-down.**

### 1단계 — 파이프라인 구축과 Bottom-up 기본기

| # | 기능 | 방식 | 새로 다루는 것 | 참조 | 대응 패키지 (월 다운로드) |
|---|---|---|---|---|---|
| 1 | 기기 정보 | Bottom-up | 생성 파이프라인 전체, static API (Context 불필요) | — | `device_info_plus` (5.2M) |
| 2 | 앱/패키지 정보 | Bottom-up | `androidApplicationContext` 패턴 | `android_toast_demo` | `package_info_plus` (8.2M) |
| 3 | 파일 경로 | Bottom-up | 객체 반환값 생명주기 (`using` / `release`) | — | `path_provider` (11.6M) |
| 4 | URL 열기 | Bottom-up | Intent 생성, 메인 스레드 제약 | `android_launch_activity` | `url_launcher` (10.6M) |

### 2단계 — Top-down 도입

| # | 기능 | 방식 | 새로 다루는 것 | 참조 | 대응 패키지 |
|---|---|---|---|---|---|
| 5 | 키-값 저장소 | Top-down | Pigeon NI 전체 설정 (ObjC 브릿지, 등록, 빌드) | **`shared_preferences`** | `shared_preferences` (10.0M) |
| 6 | 보안 저장소 | Top-down | Keystore / Keychain, `@async` | — | `flutter_secure_storage` (6.9M) |

### 3단계 — 구조적 차이가 드러나는 것

| # | 기능 | 방식 | 왜 중요한가 | 참조 | 대응 패키지 |
|---|---|---|---|---|---|
| 7 | 권한 요청 | Bottom-up | Activity 접근 + 콜백. Bottom-up의 최대 난관 | **`permissions_plugin`** | `permission_handler` (4.3M) |
| 8 | 센서 스트림 | Bottom-up만 | Pigeon NI `@EventChannelApi` 미지원 → 한계 체감 | — | `sensors_plus` (957K) |
| 9 | 네이티브 이미지 처리 | Top-down | 대용량 `Uint8List` + Background Isolate | — | — |
| 10 | 연결 상태 | 둘 비교 | 스트림 + 네이티브→Dart 콜백 (`@FlutterApi`) | — | `connectivity_plus` (4.9M) |

### 보류

이미지 피커, 위치, 로컬 알림, 생체 인증. 모두 상위권 패키지이지만 Activity Result / 권한 / 생명주기가 얽혀 무겁다. 1–3단계를 마친 뒤 재검토한다.

### 제외하고 그 근거

| 기능 | 제외 사유 |
|---|---|
| 클립보드 | Flutter 프레임워크에 내장 (`Clipboard.setData`) |
| 배터리 | `battery_plus` 638K/월 — 하위권, 실무 사용 빈도 낮음 |
| 파일 해시 | `crypto`(순수 Dart)로 충분. 대용량 전달 데모는 #9가 담당 |
| 토스트 | Android 전용 개념이라 iOS 대응물이 없어 비교가 성립하지 않음 |

## 8. 코드 생성 파이프라인

`tool/generate.sh`가 순서를 고정한다.

```bash
#!/usr/bin/env bash
set -euo pipefail

# ① JNIgen이 읽을 .class 파일을 먼저 만든다
(cd android && ./gradlew compileReleaseKotlin)

# ② Bottom-up 바인딩 (플랫폼당 설정 하나, 기능이 늘면 그 안의 목록에 추가)
dart run tool/jnigen_android.dart
dart run tool/ffigen_apple.dart

# ③ Top-down (내부적으로 jnigen/ffigen을 다시 실행)
dart run pigeon --input pigeons/key_value_store.dart
```

기능이 늘어나면 ②③에 줄을 추가한다.

## 9. 공식 참조 자료

로컬에 받아둔 것:

| 저장소 | 경로 | 용도 |
|---|---|---|
| `flutter/demos` | `native_interop_demos/` | `android_toast_demo`, `ios_calendar_demo`, `permissions_plugin`, `jnigen_db_native_interop`, `android_launch_activity` |
| `flutter/packages` | `packages/pigeon/` | `native_interop_guide.md`, `native_interop_migration_guide.md`, `example/native_interop_app/` |
| `flutter/packages` | `packages/shared_preferences/` | Pigeon NI 적용 실사례 |

문서:

- https://docs.flutter.dev/interop
- https://docs.flutter.dev/interop/pigeon
- https://docs.flutter.dev/interop/ffigen
- https://docs.flutter.dev/interop/jnigen
- https://docs.flutter.dev/interop/dart-ffi
- https://docs.flutter.dev/interop/bind-native-code
- https://docs.flutter.dev/platform-integration/platform-channels

## 10. 의존성

```yaml
dependencies:
  jni: ^1.2.1
  jni_flutter: ^1.1.0      # androidApplicationContext
  ffi: ^2.2.0
  objective_c: ^9.6.4
  meta: ^1.0.0

dev_dependencies:
  jnigen: ^1.1.1
  ffigen: ^23.0.0
  pigeon: ^30.0.4
  swift2objc: ^0.3.1
  swiftgen: ^0.2.0
  pub_semver: ^2.2.1
```

버전은 2026-12-06 pub.dev 최신 기준. 공식 Pigeon 예제가 `objective_c`에 상한을 두고 있으므로(iOS 시뮬레이터 이슈), Pigeon NI 단계에서 충돌이 나면 그 상한을 따른다.

## 11. 리스크

| 리스크 | 대응 |
|---|---|
| FFIgen으로 UIKit(`UIDevice`) 바인딩 생성이 막힐 수 있음. 공식 데모는 EventKit 사례만 있음 | 막히면 즉시 보고하고 C API(`sysctl`) 경로로 전환 |
| Pigeon NI가 Preview라 버그 가능성 | 기능 #5에서 공식 `shared_preferences` 구현과 대조 |
| 생성 코드가 Flutter/패키지 버전에 민감 | 버전을 `pubspec.yaml`에 고정하고 문서에 기록 |
| JNI 메모리 누수 | `using()` 블록을 기본 패턴으로 강제, 디버그 빌드에서 `captureStackTraceOnRelease` 활성화 |

## 12. 완료 기준

각 기능은 다음을 모두 만족해야 완료로 본다.

1. MethodChannel 구현이 Android·iOS 양쪽에서 동작한다
2. Direct Native Interop 구현이 Android·iOS 양쪽에서 동작한다
3. 두 구현이 같은 결과를 반환한다
4. 비교 페이지에서 실기기/에뮬레이터로 실제 실행해 확인했다
5. 해당 기능에서 드러난 차이와 함정이 문서에 기록됐다
