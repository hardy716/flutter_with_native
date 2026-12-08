# Flutter ↔ Native 상호운용 비교

Flutter에서 네이티브 기능을 구현하는 두 계열의 방식을, **같은 기능을 양쪽으로 구현해** 비교하는 프로젝트다.

- **기존 방식** — MethodChannel / EventChannel (Platform Channel)
- **새로운 방식** — Direct Native Interop (Flutter 3.50 / Dart 3.14에서 정식 안정화)

코드 예제 모음이 아니라, 두 방식이 **무엇을 다르게 만드는지**를 실제로 돌려보며 측정한 기록이다. 모든 수치는 Android 에뮬레이터와 iOS 시뮬레이터에서 직접 잰 값이다.

```
Flutter 3.50.1 · Dart 3.14.0
Android 에뮬레이터(API 35) · iOS 시뮬레이터(26.2) · iPhone 16 실기기(26.3.1)
통합 테스트 76개, 전부 통과
```

---

## 먼저 알아야 할 것 — "새로운 방식"은 하나가 아니다

공식 문서(`docs.flutter.dev/interop`)는 상호운용 도구를 **두 축**으로 나눈다.

```
┌─ Bottom-up ─────────────────────────┐   ┌─ Top-down ──────────────────────────┐
│  기존 네이티브 API → Dart 바인딩 생성  │   │  Dart 계약 → 양쪽 코드 생성           │
│                                      │   │                                      │
│   JNIgen  : Java / Kotlin  (Android) │   │   Pigeon Native Interop              │
│   FFIgen  : C / Objective-C  (iOS)   │   │     내부적으로 JNIgen/FFIgen 호출     │
│                                      │   │                                      │
│   → 네이티브 코드 0줄                  │   │   → Kotlin/Swift 구현체는 내가 작성   │
│   → Dart 코드가 플랫폼별로 갈림         │   │   → Dart 코드는 한 벌                │
└──────────────────────────────────────┘   └──────────────────────────────────────┘
```

**Pigeon Native Interop은 JNIgen/FFIgen의 형제가 아니라 그 위에 얹힌 래퍼다.** 런타임에 일어나는 일은 동일하다 — 둘 다 JNI/FFI를 통한 직접 함수 호출이다. 진짜 갈라지는 지점은 `MethodChannel` ↔ `(나머지 셋)` 한 군데뿐이다.

| 기술 | 안정화 상태 |
|---|---|
| MethodChannel · `dart:ffi` · FFIgen · JNIgen · Pigeon(platform channels) | Stable |
| **Pigeon (native interop)** | **Preview** |
| swiftgen (순수 Swift) | Experimental |

---

## 구현한 기능

| # | 기능 | 새 방식 | 주제 | 기록 |
|---|---|---|---|---|
| 1 | 기기 정보 | Bottom-up | 생성 파이프라인 구축 | [f01](docs/findings/f01-device-info.md) |
| 2 | 앱/패키지 정보 | Bottom-up | Android Context 확보 | [f02](docs/findings/f02-package-info.md) |
| 3 | 파일 경로 | Bottom-up | 객체 반환값 생명주기 | [f03](docs/findings/f03-app-paths.md) |
| 4 | URL 열기 | Bottom-up | 메인 스레드 제약 | [f04](docs/findings/f04-url-launcher.md) |
| 5 | 키-값 저장소 | Top-down | Pigeon NI 전체 설정 | [f05](docs/findings/f05-key-value-store.md) |
| 6 | 보안 저장소 | Top-down | `@async`가 바꾸는 것 | [f06](docs/findings/f06-secure-storage.md) |
| 7 | 카메라 권한 | Bottom-up | **Bottom-up이 막히는 지점** | [f07](docs/findings/f07-permissions.md) |
| 8 | 센서 스트림 | Bottom-up | **Pigeon NI가 막히는 지점** | [f08](docs/findings/f08-sensor-stream.md) |
| 9 | 이미지 처리 | Top-down | 대용량 바이트 + Background Isolate | [f09](docs/findings/f09-image-processor.md) |
| 10 | 연결 상태 | Top-down | `@FlutterApi` 역방향 호출 | [f10](docs/findings/f10-connectivity.md) |

기능 선정은 pub.dev 30일 다운로드 수를 근거로 했다 (`path_provider` 11.6M, `url_launcher` 10.6M, `shared_preferences` 10.0M …).

---

## 핵심 결론 1 — "몇 배 빠른가"는 틀린 질문이다

`getXxx()` 1000~2000회 p50, debug 빌드.

| 기능 | Android MC | Android 직접 | 차이 | iOS MC | iOS 직접 |
|---|---|---|---|---|---|
| #1 기기 정보 | 88µs | **7µs** | 12.6배 | 36µs | 15µs |
| #2 패키지 정보 | 93µs | **13µs** | 7.2배 | 45µs | 44µs |
| #3 파일 경로 | 92µs | **15µs** | 6.1배 | 50µs | 49µs |
| #4 URL 확인 | 1053µs | **965µs** | **1.1배** | 115µs | 73µs |
| #5 키-값 저장소 | 87µs | **6µs** | 14.5배 | 38µs | 13µs |
| #7 권한 조회 | 93µs | **12µs** | 7.8배 | 57µs | 24µs |

**Android MethodChannel의 p50은 무슨 일을 하든 약 90µs로 일정하다.** 직접 호출로 아낄 수 있는 것은 정확히 그 90µs다.

- 네이티브 작업이 7µs면 → 13배
- 네이티브 작업이 1000µs면 → 8%

→ 올바른 질문은 **"내 기능에서 네이티브 작업이 90µs보다 충분히 싼가"** 다.

iOS는 경계 비용이 약 40µs로 더 싸서, 네이티브 작업이 조금만 늘어도 두 방식이 같아진다 (#2, #3).

### 대용량 데이터도 극적이지 않다 (#9)

연산 없이 바이트만 왕복시켜(`echoBytes`) 전송 비용만 분리 측정했다.

| 왕복 크기 | Android MC | Android Pigeon | 비율 |
|---|---|---|---|
| 16KB | 122µs | **24µs** | 5.08배 |
| 256KB | 384µs | **168µs** | 2.29배 |
| 1MB | 1316µs | **703µs** | 1.87배 |
| 4MB | 5675µs | **3554µs** | **1.60배** |

절감되는 **절대 시간**은 98 → 2121µs로 커지지만 **비율은 1에 수렴한다.**
바이트당 비용 차이가 1.6~2배에 그치기 때문이다. 큰 비율은 고정비에서 나온다.

> **"대용량에서 극적으로 유리하다"는 과장이다.** 전송에서 얻는 것은 상수배(1.6~2배) + 고정비 90µs다. 직접 호출이 zero-copy를 뜻하지 않는다.

> 측정값은 이 기기·이 빌드 모드의 관측값이며 일반화된 배율이 아니다.

## 핵심 결론 2 — 동기 호출은 공짜가 아니다

Pigeon NI는 Dart 표면을 **두 개** 만든다.

```dart
// ① 동기 — ForNativeInterop.getInstance()
abstract class KeyValueStoreApiForNativeInterop {
  String? getString(String key);        // Future 아님
}

// ② Future 기반 — createWithNativeInteropApi()
class KeyValueStoreApi {
  Future<String?> getString(String key) async {...}
}
```

**`createWithNativeInteropApi()`는 ②를 돌려준다.** 2차 자료에서 이것을 동기 API로 소개한 것은 틀렸다.

그리고 측정해보니 둘의 속도가 거의 같았다 (Android 6µs vs 5µs).

> **비싼 것은 `await`가 아니라 메시지 전달이었다.**
> Future 래퍼는 약 1µs다. 동기 호출이 꼭 필요한 게 아니라면 포터블한 ② 를 쓰는 편이 낫다 — 웹/데스크톱에서 platform channel로 폴백되는 이점까지 따라온다.

`@async`를 쓰면 **동기 표면 자체가 사라진다.** 선택지는 둘 중 하나다.

| | 동기 가능 | 백그라운드 실행 |
|---|---|---|
| `@async` 없음 | O | X (호출 isolate를 막음) |
| `@async` | X | O |

## 핵심 결론 3 — 각 방식이 막히는 지점이 있다

### Bottom-up이 막히는 곳 (#7)

| 콜백이 도착하는 곳 | 받을 수 있나 | 예 |
|---|---|---|
| 내가 등록한 리스너 객체 | **O** | `SensorEventListener`, 완료 블록 |
| 프레임워크가 소유한 객체 | **X** | `Activity.onRequestPermissionsResult` |

권한 요청 결과는 Activity로 돌아온다. 그 콜백을 잡으려면 Kotlin 코드가 필요하다 — **"네이티브 코드 0줄"이 깨지는 지점이다.** 공식 `permissions_plugin` 데모도 여기서 `// TODO`를 남기고 멈췄다.

반대로 센서(#8)는 리스너 객체를 내가 넘기므로 `SensorEventListener.implement()`로 Kotlin 없이 해결된다. `onActivityResult`, `BroadcastReceiver` 등이 전자에 해당하므로 Android에서 Bottom-up으로 커버 못 하는 영역이 생각보다 넓다.

### Pigeon Native Interop이 막히는 곳 (#8, #10)

```
Error: Kotlin JNI does not support event channels yet (in API "ProbeEvents").
Move them to a separate pigeon file that doesn't use Kotlin JNI.
```

`@EventChannelApi`, `@ProxyApi`, `@TaskQueue` 미지원 — **생성 단계에서 거부된다.**

`@FlutterApi`(네이티브 → Dart)는 **지원되고, 양 플랫폼에서 정상 동작한다**(#10).

> 한때 이 자리에 "Android에서는 유휴 중 전달이 안 된다"고 적었는데 **틀렸다.** 실제 앱 logcat으로 확인하니 양쪽 다 도착한다. 그렇게 보였던 것은 `integration_test` 하네스 안에서 유휴 중 JNI 콜백이 **다른 zone**으로 들어와, 그 zone의 `StreamController` 이벤트가 테스트의 `await` 중 배수되지 않았기 때문이다. 조사 기록은 `upstream/pigeon-jni-flutterapi` 브랜치의 `repro/README.md` 에 있다 (최소 재현 앱과 이분 탐색 전 과정).
>
> **남는 교훈은 측정 쪽이다** — 통합 테스트에서 네이티브 콜백을 검증할 때, 유휴 중 도착분이 스트림/microtask를 거치면 놓칠 수 있다. `Timer.run`으로 감싸거나 동기적으로 수집해야 한다.

### 반대로, Background Isolate는 Pigeon이 압도적이다 (#9)

```dart
// Pigeon NI — 설정 없이 그냥 된다
await Isolate.run(() => ImageProcessorApiForNativeInterop.getInstance()!.grayscale(bytes));

// MethodChannel — 같은 코드가 실패한다
// Bad state: The BackgroundIsolateBinaryMessenger.instance value is invalid
// until BackgroundIsolateBinaryMessenger.ensureInitialized is executed.
```

`RootIsolateToken`을 넘길 필요도, 메신저를 초기화할 필요도 없다. **무거운 네이티브 작업을 UI 밖으로 빼는 일이 훨씬 쉬워진다** — 성능 수치보다 이쪽이 더 실질적인 이득으로 보인다.

## 핵심 결론 4 — 플러그인이 하는 일은 바인딩만이 아니다

바인딩을 직접 생성해 플러그인을 대체할 때 **같이 옮겨야 하는 것들**을 세 번 만났다.

| 기능 | 빠뜨리면 |
|---|---|
| #3 iOS `Library/Application Support` | 디렉터리가 없다 (`path_provider`는 내부에서 생성한다) |
| #4 Android `<queries>` | 브라우저가 깔려 있어도 `canOpen`이 false |
| #7 Android `<uses-permission>` · iOS `NSCameraUsageDescription` | 다이얼로그가 안 뜸 / **앱이 즉시 죽음** |
| #8 가속도계 단위 보정 | Android m/s²(≈9.81) vs iOS G(≈1.0) — 같은 필드인데 의미가 다름 |

전부 MethodChannel이냐 Direct Native Interop이냐와 **무관한** 플랫폼 요구사항이다. 컴파일은 통과하고 동작만 미묘하게 달라진다.

## 핵심 결론 5 — 코드량은 상황에 따라 역전된다

직접 작성한 줄 수 (주석·빈 줄 제외).

| 기능 | MethodChannel | 새 방식 | 승 |
|---|---|---|---|
| #1 기기 정보 | 65 | 117 (Bottom-up) | MC |
| #2 패키지 정보 | 82 | 94 (Bottom-up) | MC |
| #3 파일 경로 | 76 | 103 (Bottom-up) | MC |
| #4 URL 열기 | 108 | 126 (Bottom-up) | MC |
| #5 키-값 저장소 | 141 | **125** (Top-down) | **Pigeon** |

Bottom-up이 불리한 이유는 생성기 설정이 일회성 비용으로 앞에 몰려 있기 때문이고, 실제 이득은 다른 데 있다.

- **네이티브 코드 0줄** (#7 같은 예외를 빼면)
- **바인딩 하나로 클래스 전체가 열린다** — `android.os.Build`를 한 번 바인딩하면 `MODEL` 외에 `MANUFACTURER`, `FINGERPRINT` 등이 추가 작업 없이 쓰인다. MethodChannel은 필드 하나 추가할 때마다 Dart·Kotlin·Swift 세 곳을 고쳐야 한다.

Top-down(#5)은 **Kotlin과 Swift가 각각 절반으로 줄어** 처음으로 역전됐다. Pigeon 구현체는 인터페이스 메서드만 채우면 되고, 메서드 이름 분기·인자 추출·null 검사·타입 캐스팅·에러 응답이 전부 생성물로 간다.

### 생성물의 규모

| | 줄 |
|---|---|
| Android 바인딩 (JNIgen, 187개 파일) | 62,024 |
| iOS 바인딩 (FFIgen) | 19,938 |
| Pigeon (Dart/Kotlin/Swift/ObjC, 4개 스키마) | 21,138 |
| **생성물 합계** | **103,100** |
| **손으로 쓴 코드** (Dart 2,064 + Kotlin 594 + Swift 597 + 계약 123) | **3,378** |

JNIgen은 요청한 클래스가 참조하는 타입까지 stub으로 끌고 온다. `PackageManager` 하나가 9,777줄이다. **정말 필요한 클래스만 요청하는 규율이 필요하다.**

---

## 그래서 무엇을 쓸 것인가

```
그 기능이 OS나 기존 라이브러리에 이미 있다?
│
├─ YES ─ 콜백이 프레임워크 소유 객체로 돌아오나? (Activity 등)
│         ├─ YES → MethodChannel  (Bottom-up으로는 불가능)
│         └─ NO  → Bottom-up (JNIgen / FFIgen)   ← 네이티브 코드 0줄
│
└─ NO ── 내 로직을 네이티브에 작성해야 한다
          │
          ├─ 네이티브 → Dart push 가 필요하다
          │     ├─ Android 지원 → EventChannel
          │     └─ iOS 전용    → @FlutterApi 도 가능
          │
          └─ 아니다 → Pigeon Native Interop (Preview)
                       무거운 작업 → @async (동기 표면은 사라짐)
                       Background Isolate → @async 없이 (설정 불필요)
```

**다만 Pigeon Native Interop은 Preview다.** 지금 감수해야 하는 것:

- `ffigen`을 최신으로 올릴 수 없다 (`swiftgen 0.2.0`이 `^22.0.0`에 고정)
- 빌드 순서를 수동 관리해야 한다 (JNIgen이 컴파일된 `.class`를 읽음)
- `@EventChannelApi` / `@ProxyApi` / `@TaskQueue` 사용 불가
- Windows/Linux 미지원
- 에러 메시지가 원인을 잘 가리키지 않는다

---

## 프로젝트 구조

```
lib/
  features/
    f01_device_info/
      device_info.dart              # 공통 인터페이스 + 결과 모델
      method_channel/               # 기존 방식 구현
      native_interop/               # 새 방식 구현
      device_info_page.dart         # 두 방식을 나란히 실행·측정하는 화면
    f02_package_info/ … f08_sensor_stream/
  gen/                              # 생성물 (커밋함, 분석 제외)
    android/  ios/  pigeon/
  shared/
    comparison_scaffold.dart        # 공통 비교 UI
    measurement.dart                # 반복 호출 + p50/p95/p99
pigeons/                            # Top-down 계약 (진실의 원천)
tool/
  jnigen_android.dart               # Android 바인딩 설정 (앱 전체에서 하나)
  ffigen_apple.dart                 # iOS 바인딩 설정 (앱 전체에서 하나)
  add_ios_source.py                 # Xcode 프로젝트에 소스 등록
  generate.sh                       # 빌드 순서를 고정하는 스크립트
docs/
  superpowers/specs/                # 설계 문서
  findings/                         # 기능별 측정·발견 기록
integration_test/                   # 73개 테스트, 양 플랫폼 통과
```

**생성기 설정은 기능별로 나누지 않고 플랫폼당 하나만 둔다.** 기능마다 두면 두 기능이 같은 클래스(`android.content.Context` 등)를 요구할 때 동일한 extension type이 두 번 생성되어 충돌한다.

---

## 실행

```bash
# 바인딩 재생성 (순서가 중요하다 — 스크립트가 고정한다)
./tool/generate.sh

# 앱 실행
flutter run

# 검증 (에뮬레이터 / 시뮬레이터)
flutter test integration_test/ -d <device-id>

# 검증 (iOS 실기기) — 반드시 all_tests.dart 로
flutter test integration_test/all_tests.dart -d <device-id>
```

실기기에서는 `integration_test/` 디렉터리를 통째로 넘기면 안 된다. Flutter 가 **파일마다 빌드·설치·실행을 반복**하는데, 설치할 때마다 기기에서 "신뢰하지 않는 개발자" 확인이 필요해 12번 멈춘다. `all_tests.dart` 는 모든 테스트 파일의 `main()` 을 `group` 으로 묶어 **설치 한 번으로** 끝낸다.

실기기가 `Dart VM Service was not discovered` 로 멈춘다면 대개 다음 중 하나다.

| 증상 | 확인 |
|---|---|
| 프로파일 미신뢰 | 설정 → 일반 → VPN 및 기기 관리 → 개발자 앱 → 신뢰 |
| 화면 잠김 | 테스트 도중 잠기면 연결이 끊긴다. 깨워두고 실행 |
| 로컬 네트워크 거부 | 설정 → 개인정보 보호 → 로컬 네트워크 → 앱 허용 |

실제 오류를 보려면 Flutter 를 거치지 않고 직접 실행해 보면 된다.

```bash
xcrun devicectl device install app --device <udid> build/ios/iphoneos/Runner.app
xcrun devicectl device process launch --device <udid> <bundle-id>
```

Pigeon 스키마를 처음 만들거나 바꿨다면 `generate.sh`의 Pigeon 단계가 한 번 실패하는 것이 정상이다. JNIgen은 **컴파일된** `.class`를 읽으므로, 방금 생성된 Kotlin 브릿지는 아직 존재하지 않는다. 네이티브 구현체를 맞춰 쓰고 다시 돌리면 된다.

### 필요한 환경

| | |
|---|---|
| Flutter | 3.50.0 이상 (Pigeon NI가 요구) |
| JDK | 17–21 — JNIgen은 `JAVA_HOME`이 아니라 Flutter의 `jdk-dir`를 쓴다 |
| Xcode | Command Line Tools (FFIgen의 libclang) |

---

## 참고

공식 문서

- [Native interop 개요](https://docs.flutter.dev/interop)
- [Pigeon](https://docs.flutter.dev/interop/pigeon) · [FFIgen](https://docs.flutter.dev/interop/ffigen) · [JNIgen](https://docs.flutter.dev/interop/jnigen) · [dart:ffi](https://docs.flutter.dev/interop/dart-ffi)
- [Platform channels](https://docs.flutter.dev/platform-integration/platform-channels)
- [Pigeon Native Interop 가이드](https://github.com/flutter/packages/blob/main/packages/pigeon/native_interop_guide.md)

공식 예제

- [flutter/demos — native_interop_demos](https://github.com/flutter/demos/tree/main/native_interop_demos) (`android_toast_demo`, `ios_calendar_demo`, `permissions_plugin` 등)
- [pigeon — native_interop_app](https://github.com/flutter/packages/tree/main/packages/pigeon/example/native_interop_app)
- [shared_preferences](https://github.com/flutter/packages/tree/main/packages/shared_preferences) — Pigeon NI 적용 실사례
