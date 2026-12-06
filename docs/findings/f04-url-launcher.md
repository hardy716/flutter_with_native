# 기능 #4 — URL 열기

측정일: 2026-12-06 · Flutter 3.50.1 / Dart 3.14.0

대응 패키지: `url_launcher` (월 10.6M 다운로드, 모바일 플러그인 중 2위)

## 구현한 것

URL 을 처리할 앱이 있는지 확인하고(`canOpen`), 실제로 연다(`open`).

| | Android | iOS |
|---|---|---|
| 확인 | `Intent(ACTION_VIEW, uri).resolveActivity(pm)` | `UIApplication.canOpenURL(url)` |
| 열기 | `context.startActivity(intent)` | `UIApplication.openURL(_:options:completionHandler:)` |

이번 기능의 주제는 **메인 스레드 제약**이다. 앞의 세 기능은 어느 스레드에서
불러도 상관없는 순수 조회였지만, UIKit 과 Activity 전환은 다르다.

## 검증 결과

`integration_test/f04_url_launcher_test.dart`, 양 플랫폼 6개 테스트 통과.

두 방식의 `canOpen` 판정이 다섯 개 URL(`https`, `http`, `tel`, `mailto`,
없는 스킴) 전부에서 일치한다.

Android 구현은 `canOpen` 한 번에 JNI 객체를 여섯 개 만든다. 1만 회 반복
테스트를 통과했다.

## 호출 지연 — `canOpen()` 1000회

| 플랫폼 | 방식 | p50 | p95 | p99 |
|---|---|---|---|---|
| Android | MethodChannel | 1053µs | 1350µs | 1557µs |
| Android | JNIgen | **965µs** | 1243µs | 1485µs |
| iOS | MethodChannel | 115µs | 142µs | 173µs |
| iOS | FFIgen | **73µs** | 91µs | 105µs |

### 이번 수치가 가장 중요하다

Android 에서 두 방식의 차이가 **8%** 로 줄었다. 앞의 세 기능에서는 6~12배
차이였다.

이유는 명확하다. `resolveActivity()` 는 PackageManager 에 IPC 를 보내
설치된 앱 목록을 조회한다. 이 작업 하나가 약 1000µs 다. MethodChannel 의
경계 비용 약 90µs 는 그 옆에서 noise 가 된다.

네 기능을 한 표로 모으면 법칙이 보인다.

| 기능 | Android MC | Android 직접 | 차이 | 네이티브 작업 |
|---|---|---|---|---|
| #1 기기 정보 | 88µs | 7µs | 12.6배 | 상수 읽기 |
| #2 패키지 정보 | 93µs | 13µs | 7.2배 | PackageManager 조회 1회 |
| #3 파일 경로 | 92µs | 15µs | 6.1배 | 경로 계산 3회 |
| #4 URL 확인 | 1053µs | 965µs | **1.1배** | IPC 를 포함한 앱 조회 |

**MethodChannel 의 경계 비용은 Android 에서 약 90µs 로 거의 일정하다.**
직접 호출로 아낄 수 있는 것은 정확히 그 90µs 다. 네이티브 작업이 1ms 면
9% 를 아끼는 것이고, 7µs 면 13배가 된다.

따라서 "Direct Native Interop 이 몇 배 빠른가"라는 질문 자체가 잘못됐다.
올바른 질문은 **"내 기능에서 네이티브 작업이 90µs 보다 충분히 싼가"** 다.

iOS 는 경계 비용이 약 40µs 로 더 싸고, 이번에는 `canOpenURL` 자체가
가벼워서(IPC 없음) 차이가 다시 벌어졌다 (115 → 73µs).

## 코드량

| | MethodChannel | Bottom-up |
|---|---|---|
| #1 | 65 | 117 |
| #2 | 82 | 94 |
| #3 | 76 | 103 |
| #4 | **108** | **126** |
| 누적 | **331** | **440** |

양쪽 모두 `<queries>` 14줄을 포함한다 (아래 참조). Bottom-up Android 가
58줄로 커진 것은 `Intent(ACTION_VIEW, Uri.parse(url))` 한 줄을 만드는 데
JNI 객체 네 개를 다뤄야 하기 때문이다.

```kotlin
// Kotlin — 한 줄
Intent(Intent.ACTION_VIEW, Uri.parse(url))
```

```dart
// Dart(JNI) — 네 줄 + 각각 해제
final JString action = Intent.ACTION_VIEW!..releasedBy(arena);
final JString target = url.toJString()..releasedBy(arena);
final Uri uri = Uri.parse(target)!..releasedBy(arena);
return Intent.new$4(action, uri)..releasedBy(arena);
```

## 스레드 — 실제로 확인한 것

`integration_test/f04_thread_hazard_test.dart` 를 따로 만들어
`Isolate.run` 안에서 직접 호출해 봤다. 크래시 가능성이 있어 본 테스트와
분리했다.

```
=== android: Isolate.run 안에서 직접 호출 ===
결과: true
=== ios: Isolate.run 안에서 직접 호출 ===
결과: true
```

**양쪽 모두 크래시 없이 동작했다. 하지만 iOS 결과를 "안전하다"로 읽으면
안 된다.**

Apple 은 `UIApplication` 을 메인 스레드 전용으로 문서화하고, 공식 FFIgen
문서도 "UI-related Objective-C calls must run on the iOS main platform
thread" 라고 명시한다. 여기서 동작한 것은 `canOpenURL` 이 내부적으로
스레드에 민감한 상태를 건드리지 않았기 때문일 뿐이다. 보장이 아니다.
`openURL` 이나 뷰를 띄우는 API 였다면 결과가 달랐을 수 있다.

정리하면 이렇다.

| | MethodChannel | Direct Native Interop |
|---|---|---|
| 실행 스레드 | 항상 플랫폼 스레드 | **호출한 isolate 의 스레드** |
| 스레드 안전성 | 엔진이 보장 | 개발자 책임 |
| 백그라운드에서 부르려면 | `BackgroundIsolateBinaryMessenger` 설정 필요 | 그냥 부르면 됨 (위험도 함께) |
| 안전한 방법 | — | `dart:ui` 의 `runOnPlatformThread` |

`runOnPlatformThread` 안에서 호출하는 테스트도 추가했고 양 플랫폼에서
통과한다. 플랫폼 스레드가 필요한 네이티브 API 를 Bottom-up 으로 부를 때의
권장 경로다.

```dart
final bool result = await runOnPlatformThread<bool>(
  () => createNativeInteropUrlLauncher().canOpenSync('https://flutter.dev'),
);
```

단, 이 API 는 `dart:ui` 에서 아직 experimental 로 표시돼 있고 **메인
isolate 에서만 호출할 수 있다**.

여기서 MethodChannel 의 숨은 장점이 드러난다. 비동기를 강제당하는 대가로
스레드 안전성을 공짜로 얻고 있었다.

## 바인딩만으로는 플러그인을 대체할 수 없다 (두 번째 사례)

기능 #3 에서 iOS 의 `Application Support` 디렉터리를 직접 만들어야 한다는
것을 발견했다. 이번에는 더 분명한 사례가 나왔다.

처음 실행했을 때 Android 에서 `canOpen('https://flutter.dev')` 가 **false**
였다. 에뮬레이터에 Chrome 이 설치돼 있는데도 그랬다.

원인은 **Android 11(API 30)의 패키지 가시성**이다. 매니페스트에 선언하지
않은 intent 는 `resolveActivity()` 가 항상 null 을 돌려준다.

```xml
<queries>
    <intent>
        <action android:name="android.intent.action.VIEW"/>
        <data android:scheme="https"/>
    </intent>
    <!-- http, tel, mailto 도 각각 선언 -->
</queries>
```

이것은 MethodChannel 이냐 Direct Native Interop 이냐와 **무관한 매니페스트
차원의 제약**이다. `url_launcher` 도 같은 선언을 요구한다.

두 사례에서 같은 교훈이 나온다. **플러그인이 하는 일은 바인딩만이 아니다.**
플러그인을 직접 바인딩으로 대체할 때는 그 플러그인이 조용히 처리하던
매니페스트 설정, 디렉터리 생성, 권한 선언, 폴백 로직을 함께 옮겨야 한다.
빠뜨리면 컴파일은 되고 동작만 미묘하게 달라진다.

## 환경이 다르면 결과도 다르다

iOS 시뮬레이터에는 메일 앱과 전화 앱이 없어서 `mailto:` 와 `tel:` 의
`canOpenURL` 이 false 다. 처음에는 테스트가 이를 실패로 잡았지만, 두 방식의
**판정이 일치**했으므로 구현 문제가 아니라 그 환경의 사실이다.

그래서 테스트를 이렇게 나눴다.

- 어느 환경에서나 참이어야 하는 것(`https` 는 열 수 있다)만 절대값으로 검증
- 나머지는 **두 방식의 판정 일치**로만 검증

환경에 의존하는 값을 하드코딩하지 않는 편이 낫다.

## 누적 상태

- 생성물: Android 106개 파일 38,292줄 / iOS `apple_bindings.dart` 9,811줄
  + `apple_bindings.m` 251줄
- 직접 작성: MethodChannel 331줄 / Bottom-up 440줄
