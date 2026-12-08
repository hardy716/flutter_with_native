# 기능 #1 — 기기 정보 조회

측정일: 2026-12-06 · Flutter 3.50.1 / Dart 3.14.0

## 구현한 것

| 방식 | Android | iOS |
|---|---|---|
| MethodChannel | `android.os.Build` 를 읽는 Kotlin 핸들러 | `UIDevice` 를 읽는 Swift 핸들러 |
| Bottom-up | JNIgen 으로 `android.os.Build` 바인딩 | FFIgen 으로 `UIDevice` 바인딩 |

읽는 값은 모델명(`Build.MODEL` / `UIDevice.model`)과 OS 버전
(`Build.VERSION.RELEASE` / `UIDevice.systemVersion`) 두 가지다.

## 검증 결과

`integration_test/f01_device_info_test.dart`, 양 플랫폼 모두 통과.

| 플랫폼 | MethodChannel | Bottom-up | 일치 |
|---|---|---|---|
| Android 에뮬레이터 (Pixel 9, API 35) | `sdk_gphone64_arm64` / `15` | 동일 | O |
| iOS 시뮬레이터 (iPhone 17 Pro, iOS 26.2) | `iPhone` / `26.2` | 동일 | O |

`getModelSync()` 를 6만 회 반복해도 JNI 참조 고갈이 발생하지 않았다.
`toDartString(releaseOriginal: true)` 가 global reference 를 제대로
해제하고 있다는 뜻이다. 이 인자를 빼면 5만 번째 호출 부근에서 터진다.

## 호출 지연 — `getModel()` 2000회

debug 빌드, 에뮬레이터/시뮬레이터 기준. **실기기 release 빌드의 수치가 아니며
일반화된 배율로 쓸 수 없다.**

| 플랫폼 | 방식 | p50 | p95 | p99 | 총 시간 |
|---|---|---|---|---|---|
| Android | MethodChannel | 88µs | 220µs | 338µs | 222ms |
| Android | JNIgen | **7µs** | 12µs | 72µs | 20ms |
| iOS | MethodChannel | 36µs | 56µs | 89µs | 81ms |
| iOS | FFIgen | **15µs** | 21µs | 45µs | 34ms |

Android 쪽 격차(약 12배)가 iOS(약 2.4배)보다 훨씬 크다. 에뮬레이터 특성일
수도 있으므로 실기기에서 다시 재야 확정할 수 있다.

기기 정보 조회는 네이티브 쪽 작업이 사실상 없는 기능이므로, 이 수치는 거의
전부 호출 경계를 넘는 비용이다. 네이티브 작업이 무거운 기능에서는 이 차이가
전체에서 차지하는 비중이 작아진다.

## 코드량 — 예상과 다른 결과

직접 작성한 코드만 센다 (주석·빈 줄 제외).

| MethodChannel | 줄 | | Bottom-up | 줄 |
|---|---|---|---|---|
| `mc_device_info.dart` | 26 | | `ni_device_info.dart` (플랫폼 분기) | 15 |
| `DeviceInfoMethodChannel.kt` | 17 | | `ni_device_info_android.dart` | 23 |
| `DeviceInfoMethodChannel.swift` | 18 | | `ni_device_info_ios.dart` | 17 |
| 등록부 (Kotlin/Swift) | 4 | | `tool/jnigen_device_info.dart` | 20 |
| | | | `tool/ffigen_device_info.dart` | 42 |
| **합계** | **65** | | **합계** | **117** |

생성된 코드는 `Build.dart` 1130줄, `uikit_device.dart` 631줄이며 손으로 쓰지
않았다.

**"Bottom-up 이 코드가 적다"는 이 기능에서는 사실이 아니다.** 필드 두 개만
읽는 데는 MethodChannel 쪽이 더 짧다. Bottom-up 의 코드는 대부분 일회성
생성기 설정(62줄)이고, 이 비용은 기능이 아니라 **플랫폼당 한 번** 든다.

이득이 나는 지점은 따로 있다.

- **네이티브 코드가 0줄이다.** Kotlin/Swift 를 한 줄도 쓰지 않았다.
- **바인딩 하나로 클래스 전체가 열린다.** `android.os.Build` 를 한 번
  바인딩하니 `MODEL` 뿐 아니라 `MANUFACTURER`, `DEVICE`, `BOARD`,
  `FINGERPRINT` 등 모든 필드를 추가 작업 없이 쓸 수 있다. MethodChannel 로
  필드를 하나 더 노출하려면 Dart·Kotlin·Swift 세 곳을 전부 고쳐야 한다.
- 즉 **노출하는 API 가 늘어날수록 역전된다.**

## 실제로 확인한 차이

### 동기 호출이 된다

```dart
// MethodChannel — 구조상 Future 를 피할 수 없다
final model = await channel.invokeMethod<String>('getModel');

// Bottom-up — await 가 없다
final model = Build.MODEL!.toDartString(releaseOriginal: true);
```

대신 호출한 isolate 가 그동안 멈춘다. 가벼운 조회라 문제가 없을 뿐,
무거운 작업이면 UI isolate 에서 호출하면 안 된다.

### Dart 코드가 플랫폼별로 갈린다

Bottom-up 의 구조적 비용이다. `android.os.Build` 와 `UIDevice` 는 애초에
다르게 생긴 API라 Dart 까지 다른 타입으로 올라온다.

```dart
// Android
Build.MODEL                          // JString?  — 해제 필요
// iOS
UIDevice.getCurrentDevice().model    // NSString  — 자동 관리
```

그래서 `ni_device_info.dart` 에 `Platform.isAndroid` 분기가 필요하다.
Top-down(Pigeon NI)에서는 이 분기가 생기지 않는다.

### 메모리 관리 모델이 양쪽에서 다르다

| | Android (JNI) | iOS (Objective-C) |
|---|---|---|
| 방식 | global reference, 5만 개 한도 | 참조 카운팅 |
| 해제 | `release()` / `using()` 필수 | 생성 코드가 처리 |
| 틀렸을 때 | 한도 초과로 크래시 | 참조 순환 시 누수 |

같은 "Bottom-up" 이지만 지켜야 할 규칙이 다르다.

## 함정

### FFIgen 은 iPhoneOS SDK 헤더로 생성해도 시뮬레이터에서 동작한다

설계 당시 리스크로 적었던 부분인데 문제가 없었다. 생성된 바인딩이
`objc_msgSend` 와 셀렉터 이름으로 런타임 해석을 하기 때문에, 어느 SDK 헤더로
파싱했는지는 실행에 영향을 주지 않는다.

### ffigen 23 에서 선언 필터링 API 가 바뀌었다

공식 `ios_calendar_demo` 는 ffigen 22 기준이라 그대로 쓰면 컴파일되지 않는다.

```dart
// ffigen 22 (데모)
objectiveC: ObjectiveC(interfaces: Interfaces.includeSet({'UIDevice'}))

// ffigen 23 (현재)
visitors: [
  Visitor(objCInterface: (node) {
    if (node.originalName == 'UIDevice') node.isIncluded = true;
  }),
]
```

최상위 선언은 기본이 `isIncluded = false` 이므로 필요한 것만 켠다.

### Xcode 프로젝트에 Swift 파일을 수동 등록해야 한다

Flutter 의 iOS 템플릿은 아직 `PBXFileSystemSynchronizedRootGroup` 을 쓰지
않는다. `ios/Runner/` 에 파일을 추가해도 `project.pbxproj` 에
`PBXFileReference`, `PBXBuildFile`, 그룹 children, Sources 빌드 페이즈
네 군데를 직접 넣어야 빌드에 포함된다.

### `JAVA_HOME` 은 JNIgen 과 무관하다

JNIgen 은 Flutter 의 `jdk-dir`(`flutter config --machine`)를 쓴다. 이 환경에서는
Android Studio 번들 JBR(javac 21.0.10)이 잡혀 있어 별도 설정이 필요 없었다.

## 생성물은 SDK 버전에 묶인다

Xcode 를 26.2 에서 27.2 로 올린 뒤 `tool/ffigen_apple.dart` 를 다시 돌렸더니
`apple_bindings.dart` 가 **726줄 늘었다.** 코드를 한 줄도 바꾸지 않았는데도
그렇다.

```
lib/gen/ios/apple_bindings.dart | 726 insertions(+), 55 deletions(-)
```

늘어난 것은 iOS 27 SDK 가 추가한 API 다.

```dart
/// Whether adjusting the signal compensation delay ... is supported
bool get isAdjustingSignalCompensationDelayWhileRunningSupported {
  objc.checkOsVersionInternal(
    'AVCaptureDevice.isAdjustingSignalCompensationDelayWhileRunningSupported',
    iOS: (false, (27, 0, 0)),
    ...
```

FFIgen 은 설치된 SDK 헤더를 파싱하므로, **생성물이 그 머신의 Xcode 버전을
반영한다.** JNIgen 도 마찬가지로 `compileSdkVersion` 과 Android SDK 버전에
묶인다.

실질적인 영향:

- 팀원마다 Xcode 버전이 다르면 **같은 커밋에서 생성물 diff 가 난다.** 생성물을
  커밋하는 전략(이 프로젝트의 선택)에서는 특히 눈에 띈다.
- 생성된 바인딩은 OS 버전 가드(`checkOsVersionInternal`)를 포함하므로
  **낮은 OS 에서 호출하면 런타임에 걸린다.** 컴파일은 통과한다.
- 따라서 CI 나 팀 규칙으로 **생성 환경을 고정**하는 편이 낫다. 공식
  `native_interop_guide.md` 가 툴체인 버전을 명시하라고 하는 이유이기도 하다.

MethodChannel 에는 없는 문제다. 손으로 쓴 핸들러는 SDK 가 올라가도 그대로다.

## 다음 기능으로 넘길 숙제

- 실기기 release 빌드에서 지연을 다시 측정한다.
- `androidApplicationContext` 가 필요한 기능(#2 앱/패키지 정보)에서 Context
  패턴을 확인한다.
