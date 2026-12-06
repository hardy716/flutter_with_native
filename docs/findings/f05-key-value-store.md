# 기능 #5 — 키-값 저장소 (Top-down 첫 사례)

측정일: 2026-12-06 · Flutter 3.50.1 / Dart 3.14.0 / pigeon 30.0.4

대응 패키지: `shared_preferences` (월 10.0M 다운로드, 3위).
공식 Flutter 팀이 Pigeon Native Interop 을 적용한 바로 그 플러그인이다.

## 방향이 바뀌었다

기능 #1~#4 는 전부 Bottom-up 이었다. 이번이 첫 Top-down 이다.

| | #1~#4 Bottom-up | #5 Top-down |
|---|---|---|
| 진실의 원천 | 이미 있는 네이티브 API | `pigeons/key_value_store.dart` |
| 네이티브 코드 | 0줄 | `KeyValueStoreImpl.kt` + `.swift` |
| Dart 코드 | 플랫폼별로 갈림 | **한 벌** |
| JNI 참조 해제 | 직접 | 생성 코드가 처리 |
| 안정화 | Stable | **Preview** |

`SharedPreferences` 와 `UserDefaults` 는 둘 다 OS 가 제공하지만 모양이
전혀 다르다. 그대로 Dart 로 끌어올리면 쓰기 불편하다. 공통 계약을 정하고
양쪽을 맞추는 편이 낫다 — Top-down 이 맞는 상황이다.

## 검증 결과

`integration_test/f05_key_value_store_test.dart`, 양 플랫폼 7개 테스트 통과.
전체 스위트는 31개, 양 플랫폼 모두 통과.

핵심 검증은 **두 방식이 같은 저장소를 본다**는 것이다. MethodChannel 로 쓰고
Pigeon 으로 읽고, 반대 방향도 확인했다. 같은 `SharedPreferences` 이름과 같은
`UserDefaults` 접두사를 쓰도록 구현했다.

## 호출 지연 — `getString()` 1000회

| 플랫폼 | 방식 | p50 | p95 | p99 |
|---|---|---|---|---|
| Android | MethodChannel | 87µs | 191µs | 309µs |
| Android | Pigeon NI (Future 표면) | **6µs** | 8µs | 43µs |
| Android | Pigeon NI (동기 표면) | **5µs** | 7µs | 55µs |
| iOS | MethodChannel | 38µs | 68µs | 98µs |
| iOS | Pigeon NI (Future 표면) | **13µs** | 16µs | 34µs |
| iOS | Pigeon NI (동기 표면) | **13µs** | 15µs | 35µs |

### Future 표면이 동기 표면만큼 빠르다

Android 6µs 대 5µs, iOS 13µs 대 13µs. **차이가 사실상 없다.**

이것이 이번 기능에서 가장 실용적인 발견이다. `createWithNativeInteropApi()`
가 돌려주는 Future 기반 API 를 써도 성능의 거의 전부를 얻는다.

비싼 것은 `await` 가 아니라 **메시지 전달**이었다. Future 래퍼 자체는
약 1µs 다. 따라서 동기 호출이 꼭 필요한 게 아니라면 포터블한 Future
표면을 쓰는 편이 낫다. 웹과 데스크톱에서 platform channel 로 폴백할 수
있다는 이점까지 따라온다.

## 코드량 — 처음으로 역전됐다

| | MethodChannel | Pigeon NI |
|---|---|---|
| Dart | 31 | 32 |
| Dart 계약 (`pigeons/`) | — | 27 |
| Kotlin | 54 | **27** |
| Swift | 54 | **35** |
| 등록 | 2 | 4 |
| **합계** | **141** | **125** |

**다섯 기능 만에 처음으로 새 방식이 더 짧다.**

누적으로 보면 아직 MethodChannel 이 앞서지만 격차가 줄기 시작했다.

| | MethodChannel | 새 방식 |
|---|---|---|
| #1 기기 정보 | 65 | 117 (Bottom-up) |
| #2 패키지 정보 | 82 | 94 (Bottom-up) |
| #3 파일 경로 | 76 | 103 (Bottom-up) |
| #4 URL 열기 | 108 | 126 (Bottom-up) |
| #5 키-값 저장소 | 141 | **125** (Top-down) |
| 누적 | **472** | **565** |

Kotlin/Swift 가 각각 절반으로 준 이유는 분명하다. MethodChannel 핸들러는
메서드 이름 분기, 인자 추출, null 검사, 타입 캐스팅, 에러 응답을 전부
손으로 쓴다. Pigeon 구현체는 인터페이스 메서드만 채운다.

```kotlin
// MethodChannel — 메서드 하나에 이만큼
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

// Pigeon — 같은 일
override fun remove(key: String): Boolean {
  if (!prefs.contains(key)) return false
  prefs.edit().remove(key).apply()
  return true
}
```

생성물은 Dart 3,028줄 + Kotlin 352줄 + Swift 1,216줄이다.

## Dart 쪽 플랫폼 분기가 사라졌다

Bottom-up 구현은 매번 이런 파일 셋이 필요했다.

```
native_interop/
  ni_xxx.dart            ← Platform.isAndroid 분기
  ni_xxx_android.dart    ← JNIgen 바인딩
  ni_xxx_ios.dart        ← FFIgen 바인딩
```

Top-down 에서는 `ni_key_value_store.dart` 하나뿐이다. 분기할 것이 없다.
Pigeon 이 양쪽 네이티브 인터페이스를 같은 모양으로 생성하기 때문이다.

JNI 참조 해제(`using()`, `releasedBy`)도 전혀 없다. Layer 2 가 하는 일이
바로 이것이다.

## 실제로 겪은 함정

### 1. 어노테이션에 인접 문자열 리터럴을 쓰면 안 된다

첫 실행이 이렇게 죽었다.

```
type 'int' is not a subtype of type 'String?' in type cast
#0  PigeonOptions.fromMap (package:pigeon/src/pigeon_lib.dart:408:35)
```

원인은 `kotlinOut` 을 두 줄로 나눠 쓴 것이었다.

```dart
// 실패
kotlinOut:
    'android/app/src/main/kotlin/com/example/flutter_with_native/'
    'KeyValueStore.g.kt',

// 성공 — 한 줄
kotlinOut: 'android/app/src/main/kotlin/com/example/flutter_with_native/KeyValueStore.g.kt',
```

Pigeon 은 이 어노테이션을 Dart 분석기 AST 로 읽는데, 인접 문자열 결합
(`'a' 'b'`)을 평가하지 못한다. 에러 메시지가 원인을 전혀 가리키지 않아
찾는 데 시간이 걸렸다.

### 2. 닭-달걀 빌드 순서가 실제로 발생했다

공식 가이드 5.1 이 경고한 그대로다. 두 번째 실행이 이렇게 실패했다.

```
Error: JNIgen failed while running tool/pigeon/key_value_store_jnigen_config.dart
Not found: [com.example.flutter_with_native.FlutterError,
            com.example.flutter_with_native.KeyValueStoreApiRegistrar]
```

Pigeon 이 Kotlin 브릿지를 **방금 만들었는데**, JNIgen 은 컴파일된 `.class`
를 읽으므로 아직 존재하지 않는다. 주목할 점은 **FFIgen 단계는 성공했다**는
것이다. Swift 는 소스를 파싱하므로 컴파일이 필요 없다. 비대칭이다.

해결 순서:

1. `dart run pigeon` — Kotlin/Swift/Dart 생성 (JNIgen 단계만 실패)
2. 네이티브 구현체 작성
3. `flutter build apk --release` — Kotlin 컴파일
4. `dart run pigeon` 다시 — 이번엔 JNIgen 성공

**API 를 바꿀 때마다 이 순서를 다시 밟아야 한다.** `tool/generate.sh` 가
이를 고정한다.

### 3. ffigen 을 22 로 내려야 했다

`swiftgen 0.2.0`(Pigeon 의 Swift FFI 경로가 의존)이 `ffigen ^22.0.0` 을
요구한다. 우리는 23 을 쓰고 있었고 pub 해석이 실패했다.

```
So, because flutter_with_native depends on both ffigen ^23.0.0 and
swiftgen any, version solving failed.
```

공식 pigeon 예제 앱도 `ffigen: 22.0.0` 으로 고정돼 있다. 즉 **Pigeon
Native Interop 을 쓰려면 ffigen 을 최신으로 올릴 수 없다.** Preview 단계
기능의 전형적인 비용이다.

다행히 22 와 23 의 Visitor API 는 같아서 설정 파일은 한 줄
(`appendCompilerOptions`)만 고쳤고, 기능 #1~#4 테스트 24개는 그대로
통과했다.

### 4. 임시 `.o` 파일을 커밋하면 안 된다

Pigeon 이 `ios/Runner_objc_gen/` 에 `Runner.h` 와 함께 `KeyValueStore.g.o`
(294KB)를 남긴다. 공식 가이드가 명시한다 — "These are not needed after code
generation and must not be committed to version control." `.gitignore` 에
추가했다.

이번 스키마는 동기 `@HostApi()` 메서드만 있어서 `.m` 파일이 생성되지
않았다. 가이드에 따르면 이 경우 SwiftPM `Package.swift` 에 `_objc_gen`
타깃을 **추가하면 안 된다** — 컴파일할 소스가 없어 빌드가 깨진다. 우리는
기본 Xcode 프로젝트를 쓰므로 해당 없다.

### 5. `late final` 이 필수다

```dart
late final KeyValueStoreApiForNativeInterop _sync =
    KeyValueStoreApiForNativeInterop.getInstance()!;
```

공식 가이드 5.5: 생성자 초기화 목록에서 즉시 평가하면 플러그인 등록 시점
(= `main()` 이전)에 호출되어 Android 에서 `JNI is not initialized` 로 죽을
수 있다. 우리 코드는 페이지와 테스트에서 만들어 문제가 없었지만 패턴을
지켜 두었다.

### 6. 네이티브 등록은 링커 때문에도 필요하다

iOS 에서 `KeyValueStoreApiSetup.register(...)` 를 호출하는 것은 Dart 가
인스턴스를 찾기 위해서만이 아니다. 가이드 5.4 에 따르면 이 호출이 없으면
Xcode 링커(`-dead_strip`)가 Setup 클래스를 바이너리에서 제거해 런타임에
`FailedToLoadClassException` 이 난다.

## 설계 문서 검증

설계 단계에서 생성 코드를 읽고 적어 둔 5.1 항목이 **우리 생성물에서 그대로
확인됐다.**

```dart
// 동기 — native interop 전용
abstract class KeyValueStoreApiForNativeInterop {
  static KeyValueStoreApiForNativeInterop? getInstance({String channelName});
  void setString(String key, String value);
  String? getString(String key);
  // ...
}

// Future 기반 — 포터블
class KeyValueStoreApi {
  factory KeyValueStoreApi.createWithNativeInteropApi({...});
  Future<void> setString(String key, String value) async {...}
  // ...
}
```

`createWithNativeInteropApi()` 는 Future 표면을 돌려준다. 2차 자료에서
이것을 동기 API 로 소개한 것은 틀렸다.

## 평가

Pigeon Native Interop 은 이 프로젝트에서 처음으로 **코드량과 속도를 모두**
개선한 방식이다. 일반적인 크로스플랫폼 플러그인 개발이라면 Bottom-up 보다
이쪽이 맞다.

다만 Preview 다. 구체적으로 지금 감수해야 하는 것들:

- ffigen 을 최신으로 올릴 수 없다 (swiftgen 이 22 에 묶어 둔다)
- 빌드 순서를 수동으로 관리해야 한다 (JNIgen 의 컴파일 선행 요구)
- `@EventChannelApi`, `@ProxyApi`, `@TaskQueue` 를 쓸 수 없다 (기능 #8 에서 다룬다)
- Windows/Linux 미지원 (platform channel 로 폴백 생성은 가능)
- 에러 메시지가 원인을 잘 가리키지 않는다 (함정 1번)

## 누적 상태

- 직접 작성: MethodChannel 472줄 / 새 방식 565줄
- 통합 테스트: 31개, 양 플랫폼 통과
