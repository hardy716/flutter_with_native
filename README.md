# Pigeon Native Interop 적용 기록

Flutter 3.50에서 **Pigeon Native Interop**이 Preview로 공개됐다. Dart와 네이티브 사이의 통신을 플랫폼 채널의 메시지 전달이 아니라 **직접 함수 호출**로 바꾸는 기술이다.

이 저장소는 그 기술을 실제 기능 10개에 적용해보면서 세 가지를 정리한 기록이다.

1. **왜 나왔나** — 기존 Platform Channel의 어떤 구조적 한계를 겨냥하는가
2. **무엇이 달라지나** — 코드와 실행 경로가 구체적으로 어떻게 바뀌는가
3. **언제 쓰나** — 어떤 기능에 쓰고 어떤 기능엔 쓰지 말아야 하는가

각 기능을 **기존 방식과 새 방식 양쪽으로 구현해** 같은 조건에서 비교했다. 기능별 상세 기록은 [`docs/findings/`](docs/findings/)에 있다.

| | |
|---|---|
| Flutter / Dart | 3.50.1 / 3.14.0 |
| 검증 환경 | Android 에뮬레이터(API 35) · iOS 시뮬레이터(26.2) · iPhone 16 실기기(26.3.1) |
| 통합 테스트 | 76개, 세 환경 전부 통과 |

---

## 1. 왜 나왔나

### Platform Channel이 하던 일

`MethodChannel`로 네이티브를 부르면, 함수 호출이 **메시지로 변환되어 엔진의 큐를 거친다.**

```text
Dart                                 Kotlin / Swift

  invokeMethod("getModel")
    1. encode arguments
    2. push onto binary messenger queue
                                -->    3. pop from queue
                                       4. dispatch by method name string
                                       5. run handler
                                <--    6. encode result, push onto queue
    7. decode
  Future completes
```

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

```text
MethodChannel
  Dart --> encode --> engine queue --> decode --> native handler
  Dart <-- decode <-- engine queue <-- encode <-- return value

Direct Native Interop
  Dart --> JNI / FFI function call --> native implementation
  Dart <------------------------------ return value
```

### "새로운 방식"은 하나가 아니다

공식 문서(`docs.flutter.dev/interop`)는 상호운용 도구를 **두 축**으로 나눈다. 이걸 먼저 구분해야 한다.

| | Bottom-up | Top-down |
|---|---|---|
| **도구** | JNIgen (Java/Kotlin) · FFIgen (C/Objective-C) | **Pigeon Native Interop** |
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

### 결정 기준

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

### 측정이 말해주는 것

세 가지를 재봤고, 흔히 기대하는 것과 결과가 달랐다.

#### ① 경계 비용은 고정값이다 — "몇 배 빠른가"는 틀린 질문

`getXxx()` p50, debug 빌드.

| 기능 | Android MC | Android 직접 | iOS MC | iOS 직접 |
|---|---|---|---|---|
| #1 기기 정보 (상수 읽기) | 88µs | **7µs** | 36µs | 15µs |
| #5 키-값 저장소 | 87µs | **6µs** | 38µs | 13µs |
| #3 파일 경로 | 92µs | **15µs** | 50µs | 49µs |
| #4 URL 확인 (IPC 포함) | 1053µs | **965µs** | 115µs | 73µs |

Android MethodChannel의 p50은 **무슨 일을 하든 약 90µs로 일정하다.** 직접 호출로 아끼는 건 정확히 그 90µs다. 네이티브 작업이 7µs면 13배, 1000µs면 8%다.

> 올바른 질문은 **"내 기능에서 네이티브 작업이 90µs보다 충분히 싼가"** 다.

#### ② 대용량 데이터에서도 극적이지 않다

연산 없이 바이트만 왕복시켜(`echoBytes`) 전송 비용만 분리했다. Android 기준.

| 왕복 크기 | MethodChannel | Pigeon NI | 비율 |
|---|---|---|---|
| 16KB | 122µs | **24µs** | 5.08배 |
| 1MB | 1316µs | **703µs** | 1.87배 |
| 4MB | 5675µs | **3554µs** | 1.60배 |

절감되는 **절대 시간**은 커지지만 **비율은 1에 수렴한다.** 바이트당 비용 차이가 1.6~2배에 그치기 때문이다. 직접 호출이 zero-copy를 뜻하지 않는다.

#### ③ 동기 호출은 핵심이 아니었다

Pigeon NI는 Dart 표면을 **두 개** 만든다.

```dart
// 동기 — ForNativeInterop.getInstance()
abstract class KeyValueStoreApiForNativeInterop {
  String? getString(String key);
}

// Future 기반 — createWithNativeInteropApi()
class KeyValueStoreApi {
  Future<String?> getString(String key) async { /* ... */ }
}
```

`createWithNativeInteropApi()`는 **후자**를 돌려준다. 2차 자료에서 이것을 동기 API로 소개한 것은 틀렸다.

그리고 측정해보니 둘의 속도가 거의 같았다 (Android 6µs vs 5µs). **비싼 것은 `await`가 아니라 메시지 전달이었다.** 동기 호출이 꼭 필요한 게 아니라면 포터블한 Future 표면을 쓰는 편이 낫다 — 웹·데스크톱에서 platform channel로 폴백되는 이점까지 따라온다.

### 각 방식이 막히는 지점

**Bottom-up** — 콜백이 어디로 돌아오느냐로 갈린다.

| 콜백이 도착하는 곳 | 받을 수 있나 | 예 |
|---|---|---|
| 내가 등록한 리스너 객체 | **O** | `SensorEventListener`, 완료 블록 |
| 프레임워크가 소유한 객체 | **X** | `Activity.onRequestPermissionsResult` |

권한 요청 결과는 Activity로 돌아오고, 그 콜백을 잡으려면 Kotlin 코드가 필요하다. **"네이티브 코드 0줄"이 깨지는 지점이다.** 공식 `permissions_plugin` 데모도 여기서 `// TODO`를 남기고 멈췄다. `onActivityResult`, `BroadcastReceiver`도 같은 부류다.

**Pigeon Native Interop** — `@EventChannelApi` · `@ProxyApi` · `@TaskQueue`가 생성 단계에서 거부된다.

```text
Error: Kotlin JNI does not support event channels yet (in API "ProbeEvents").
Move them to a separate pigeon file that doesn't use Kotlin JNI.
```

### 바인딩만으로는 플러그인을 대체할 수 없다

생성된 바인딩으로 플러그인을 걷어낼 때, **플러그인이 조용히 해주던 일**을 같이 옮겨야 한다. 네 번 겪었다.

| 빠뜨린 것 | 증상 |
|---|---|
| iOS `Library/Application Support` 생성 | 디렉터리가 없다 (`path_provider`는 내부에서 만든다) |
| Android `<queries>` 선언 | 브라우저가 깔려 있어도 `canOpen`이 false |
| `<uses-permission>` · `NSCameraUsageDescription` | 다이얼로그가 안 뜸 / **앱이 즉시 죽음** |
| 가속도계 단위 보정 | Android m/s²(≈9.81) vs iOS G(≈1.0) — 같은 필드인데 의미가 다름 |

전부 전송 방식과 **무관한** 플랫폼 요구사항이다. 컴파일은 통과하고 동작만 미묘하게 달라진다.

---

## 5. Preview라서 감수할 것

- **`ffigen`을 최신으로 올릴 수 없다** — `swiftgen 0.2.0`이 `^22.0.0`에 고정한다
- **빌드 순서를 수동 관리해야 한다** — JNIgen이 컴파일된 `.class`를 읽으므로, 스키마를 바꾸면 `생성 → Kotlin 컴파일 → 재생성` 순서를 밟아야 한다
- **`@EventChannelApi` / `@ProxyApi` / `@TaskQueue` 사용 불가**
- **Windows / Linux 미지원** — 같은 Pigeon 파일에서 platform channel 버전을 함께 생성할 수는 있다
- **에러 메시지가 원인을 잘 가리키지 않는다** — 어노테이션에 인접 문자열 리터럴(`'a' 'b'`)을 쓰면 엉뚱한 타입 캐스트 에러가 난다
- **생성물이 SDK 버전에 묶인다** — Xcode를 26.2 → 27.2로 올리고 재생성하니 코드 변경 없이 `apple_bindings.dart`가 726줄 늘었다. 팀에서 생성물을 커밋한다면 생성 환경을 고정하는 편이 낫다. MethodChannel엔 없는 문제다

### 생성물의 규모

| | 줄 |
|---|---|
| Android 바인딩 (JNIgen, 187개 파일) | 62,024 |
| iOS 바인딩 (FFIgen) | 19,938 |
| Pigeon (Dart/Kotlin/Swift/ObjC, 4개 스키마) | 21,138 |
| **생성물 합계** | **103,100** |
| **손으로 쓴 코드** | **3,378** |

JNIgen은 요청한 클래스가 참조하는 타입까지 stub으로 끌고 온다. `PackageManager` 하나가 9,777줄이다. **정말 필요한 클래스만 요청하는 규율이 필요하다.**

---

## 적용한 기능

| # | 기능 | 방식 | 이 기능에서 본 것 | 기록 |
|---|---|---|---|---|
| 1 | 기기 정보 | Bottom-up | 생성 파이프라인 구축 | [f01](docs/findings/f01-device-info.md) |
| 2 | 앱/패키지 정보 | Bottom-up | Android Context 확보 | [f02](docs/findings/f02-package-info.md) |
| 3 | 파일 경로 | Bottom-up | 객체 반환값 생명주기 | [f03](docs/findings/f03-app-paths.md) |
| 4 | URL 열기 | Bottom-up | 메인 스레드 제약 | [f04](docs/findings/f04-url-launcher.md) |
| 5 | 키-값 저장소 | **Top-down** | Pigeon NI 전체 설정 | [f05](docs/findings/f05-key-value-store.md) |
| 6 | 보안 저장소 | **Top-down** | `@async`가 바꾸는 것 | [f06](docs/findings/f06-secure-storage.md) |
| 7 | 카메라 권한 | Bottom-up | Bottom-up이 막히는 지점 | [f07](docs/findings/f07-permissions.md) |
| 8 | 센서 스트림 | Bottom-up | Pigeon NI가 막히는 지점 | [f08](docs/findings/f08-sensor-stream.md) |
| 9 | 이미지 처리 | **Top-down** | 대용량 바이트 + Background Isolate | [f09](docs/findings/f09-image-processor.md) |
| 10 | 연결 상태 | **Top-down** | `@FlutterApi` 역방향 호출 | [f10](docs/findings/f10-connectivity.md) |

기능 선정은 pub.dev 30일 다운로드 수를 근거로 했다 (`path_provider` 11.6M, `url_launcher` 10.6M, `shared_preferences` 10.0M …).

---

## 프로젝트 구조

기능마다 **공통 인터페이스 1개 + 구현체 2개**를 두고, 비교 페이지가 둘을 같은 조건으로 실행한다.

```text
lib/
  features/
    f01_device_info/
      device_info.dart
      method_channel/
      native_interop/
      device_info_page.dart
    f02_package_info/
    ...
    f10_connectivity/
  gen/
    android/
    ios/
    pigeon/
  shared/
  main.dart
pigeons/
tool/
integration_test/
docs/findings/
```

| 경로 | 역할 |
|---|---|
| `features/fNN_*/method_channel/` | 기존 방식 구현 |
| `features/fNN_*/native_interop/` | 새 방식 구현 |
| `features/fNN_*/*_page.dart` | 두 방식을 나란히 실행·측정하는 화면 |
| `lib/gen/` | 생성물. 커밋하되 분석 대상에서 제외 |
| `pigeons/` | Top-down 계약 — 진실의 원천 |
| `tool/generate.sh` | 생성 순서를 고정하는 스크립트 |
| `shared/measurement.dart` | 반복 호출 + p50/p95/p99 측정 |

**생성기 설정은 기능별로 나누지 않고 플랫폼당 하나만 둔다.** 기능마다 두면 두 기능이 같은 클래스(`android.content.Context` 등)를 요구할 때 동일한 extension type이 두 번 생성되어 충돌한다.

---

## 실행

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

## 참고

**공식 문서**

- [Native interop 개요](https://docs.flutter.dev/interop)
- [Pigeon](https://docs.flutter.dev/interop/pigeon) · [FFIgen](https://docs.flutter.dev/interop/ffigen) · [JNIgen](https://docs.flutter.dev/interop/jnigen) · [dart:ffi](https://docs.flutter.dev/interop/dart-ffi)
- [Platform channels](https://docs.flutter.dev/platform-integration/platform-channels)
- [Pigeon Native Interop 가이드](https://github.com/flutter/packages/blob/main/packages/pigeon/native_interop_guide.md)

**공식 예제**

- [flutter/demos — native_interop_demos](https://github.com/flutter/demos/tree/main/native_interop_demos)
- [pigeon — native_interop_app](https://github.com/flutter/packages/tree/main/packages/pigeon/example/native_interop_app)
- [shared_preferences](https://github.com/flutter/packages/tree/main/packages/shared_preferences) — Pigeon NI 적용 실사례
