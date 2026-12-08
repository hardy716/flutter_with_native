# 기능 #2 — 앱/패키지 정보

측정일: 2026-12-06 · Flutter 3.50.1 / Dart 3.14.0

## 구현한 것

앱 이름, 패키지명, 버전, 빌드 번호 네 값을 **한 번의 호출로** 읽는다.
`package_info_plus` 와 같은 형태다. 기능 #1 이 호출 두 번이었던 것과 달리
호출 횟수를 양쪽 모두 한 번으로 맞췄다.

| 방식 | Android | iOS |
|---|---|---|
| MethodChannel | `Context` → `PackageManager` 를 읽는 Kotlin 핸들러 | `Bundle.main` 을 읽는 Swift 핸들러 |
| Bottom-up | JNIgen + `androidApplicationContext` | `package:objective_c` 의 `NSBundle` |

## 검증 결과

`integration_test/f02_package_info_test.dart`, 양 플랫폼 모두 통과.

| 플랫폼 | 결과 | 일치 |
|---|---|---|
| Android 에뮬레이터 (API 35) | `flutter_with_native 0.1.0+1` / `com.example.flutter_with_native` | O |
| iOS 시뮬레이터 (iOS 26.2) | `Flutter With Native 0.1.0+1` / `com.example.flutterWithNative` | O |

Android 구현은 호출마다 JNI 객체를 여섯 개 만든다. 1만 회 반복
(= 6만 개 > 5만 개 한도) 테스트를 통과했으므로 `using()` 블록이 제대로
해제하고 있다.

## 호출 지연 — `read()` 1000회

debug 빌드, 에뮬레이터/시뮬레이터 기준.

| 플랫폼 | 방식 | p50 | p95 | p99 |
|---|---|---|---|---|
| Android | MethodChannel | 93µs | 211µs | 321µs |
| Android | JNIgen | **13µs** | 16µs | 49µs |
| iOS | MethodChannel | 49µs | 92µs | 157µs |
| iOS | FFIgen | **44µs** | 59µs | 78µs |

### iOS 에서 차이가 거의 사라졌다

기능 #1 에서는 iOS 도 15µs 대 36µs 로 2.4배 차이였는데, 여기서는 44µs 대
49µs 로 **사실상 동률**이다. Android 는 여전히 7배다.

이유는 Bottom-up 쪽이 하는 일이 늘었기 때문이다. iOS 구현은 호출마다
`NSDictionary` 조회를 세 번 하고, 그때마다 Dart 문자열을 `NSString` 으로
만들고 `isA` 런타임 검사를 한다. 이 네이티브 작업 비용이 경계 비용을
덮어버렸다.

**여기서 끌어낼 수 있는 결론은 "직접 호출이 항상 빠르다"가 아니다.**
경계를 넘는 비용이 전체에서 차지하는 비중이 클 때만 차이가 드러난다.
기능 #1 처럼 네이티브가 상수 하나를 읽어 돌려주는 경우가 그렇고, 이번처럼
네이티브 쪽에서 조회와 변환을 몇 번 하면 비중이 줄어든다.

Android 에서 차이가 유지되는 것은 JNI 가 빨라서라기보다 Android 의
MethodChannel 경로가 iOS 보다 비싸기 때문으로 보인다. 두 기능 모두에서
Android MethodChannel 의 p50 이 iOS 의 약 2배다.

## 코드량

| MethodChannel | 줄 | | Bottom-up | 줄 |
|---|---|---|---|---|
| `mc_package_info.dart` | 24 | | `ni_package_info.dart` (분기) | 15 |
| `PackageInfoMethodChannel.kt` | 28 | | `ni_package_info_android.dart` | 41 |
| `PackageInfoMethodChannel.swift` | 28 | | `ni_package_info_ios.dart` | 33 |
| 등록부 | 2 | | 생성기 설정 추가분 | 5 |
| **합계** | **82** | | **합계** | **94** |

기능 #1 에서는 65 대 117 로 Bottom-up 이 크게 불리했는데, 여기서는 82 대 94
로 좁혀졌다. 생성기 설정이 일회성 비용이었다는 것이 확인된다 — 이번에
추가한 설정은 클래스 이름 다섯 줄뿐이다.

누적 기준으로는 아직 MethodChannel 이 앞선다 (147 대 211).

## 이번 기능에서 드러난 것

### Android 의 Context 는 `jni_flutter` 가 해결한다

MethodChannel 방식에서는 Context 가 거저 주어진다. 핸들러를 `MainActivity`
안에서 등록하므로 `applicationContext` 를 그냥 넘기면 된다.

Bottom-up 에서는 Dart 쪽에서 직접 구해야 하는데, `package:jni_flutter` 의
`androidApplicationContext` 가 이 역할을 한다. 덕분에 **Kotlin 코드는 여전히
0 줄**이다.

```dart
final Context context = androidApplicationContext
    .as(Context.type, releaseOriginal: true)..releasedBy(arena);
```

주의할 점은 이 getter 가 호출할 때마다 **새 global reference 를 만든다**는
것이다. 생성 코드의 주석도 "The returned object must be released after use"
라고 명시한다. 싱글턴처럼 생겼지만 참조는 싱글턴이 아니다.

### Android 와 iOS 의 난이도가 비대칭이다

같은 Bottom-up 인데 두 플랫폼의 코드가 전혀 다른 무게를 갖는다.

```dart
// iOS — 전역 싱글턴, 해제 불필요
final bundle = NSBundle.getMainBundle();

// Android — Context 를 구하고, 여섯 개를 해제해야 한다
return using((Arena arena) {
  final context = androidApplicationContext.as(Context.type, releaseOriginal: true)..releasedBy(arena);
  final manager = context.packageManager!..releasedBy(arena);
  final packageName = context.packageName!..releasedBy(arena);
  final applicationInfo = context.applicationInfo!..releasedBy(arena);
  final info = manager.getPackageInfo$3(packageName, 0)!..releasedBy(arena);
  final label = manager.getApplicationLabel(applicationInfo)!..releasedBy(arena);
  // ...
});
```

`using()` 블록을 기본 패턴으로 쓰는 편이 안전하다. `release()` 를 여섯 군데
흩뿌리면 조기 return 이나 예외 경로에서 반드시 샌다.

### iOS 는 바인딩을 생성할 필요조차 없었다

ffigen 설정에 `Foundation/NSBundle.h` 를 넣었지만 FFIgen 은 `NSBundle` 을
새로 만들지 않았다. `package:objective_c` 가 이미 제공하기 때문에 그것을
import 하는 코드만 생성했다.

공식 문서의 3 계층 모델로 보면, Apple 플랫폼은 Layer 1 의 상당 부분
(`NSString`, `NSDictionary`, `NSBundle`, `NSDate`, `NSArray` 등)이 이미
패키지로 나와 있다. Android 에는 이에 해당하는 것이 없어서 `Context`,
`PackageManager` 를 직접 생성해야 했다.

### 타입이 지워진 값은 `isA`/`as` 로 확인해야 한다

`NSDictionary.objectForKey` 는 `ObjCObject?` 를 돌려준다. Dart 의 `is`/`as`
는 Objective-C 런타임 타입을 보지 않으므로 그대로 쓰면 안 된다.

```dart
final value = info.objectForKey(key.toNSString());
if (value == null || !NSString.isA(value)) return null;
return NSString.as(value).toDartString();
```

JNI 쪽도 같은 제약이 있다 (`x.isA(Foo.type)`, `x.as(Foo.type)`).

### MethodChannel 의 Map 에는 타입 보장이 없다

값 네 개를 한 번에 받으려고 네이티브가 `Map<String, String>` 을 돌려준다.
Dart 쪽은 `raw['version']! as String` 으로 꺼낸다. 네이티브에서 키 이름을
바꿔도 컴파일은 통과하고 런타임에 터진다. 기능 #5 의 Pigeon 이 정확히 이
문제를 해결하는 도구다.

## 바인딩 표면 폭증

클래스 네 개(`Context`, `PackageManager`, `PackageInfo`, `ApplicationInfo`)
와 `CharSequence` 를 요청했더니 **93개 파일 25,238줄**이 생성됐다.
`PackageManager.dart` 혼자 9,777줄, `Context.dart` 가 7,551줄이다.

JNIgen 은 요청한 클래스가 참조하는 타입까지 stub 으로 끌고 온다. 대부분은
55줄짜리 빈 stub 이지만 파일 수는 늘어난다.

실질적인 영향:

- 저장소 크기와 코드 리뷰 부담이 커진다. `lib/gen/**` 을 분석 대상에서
  제외하지 않으면 린트 경고도 함께 쏟아진다.
- APK 크기에는 생각만큼 영향이 없다. extension type 은 런타임에 `JObject`
  로 소거되고, 쓰이지 않는 getter 는 트리 셰이킹 대상이다.
- 다만 **디버그 APK 가 151MB 까지 커졌다.** 릴리스는 트리 셰이킹으로
  줄지만, 디버그 반복 설치가 그만큼 무거워진다.

정말 필요한 클래스만 `classes` 에 넣는 규율이 필요하다.

## 운영 메모

- 생성기 설정을 기능별로 쪼개지 않고 `tool/jnigen_android.dart`,
  `tool/ffigen_apple.dart` 하나로 통합했다. 두 기능이 같은 클래스를 요구할 때
  동일한 extension type 이 두 번 생성되어 충돌하는 것을 막기 위해서다.
- `include` 목록에 없는 클래스는 stub 으로만 나온다. `CharSequence` 를
  빠뜨렸을 때 `toString()` 조차 부를 수 없었다.
- `analysis_options.yaml` 에 `lib/gen/**` 제외를 넣었다. `flutter test` 가
  이 파일을 자동으로 수정하는 경우가 있으니 제외 항목이 남아 있는지
  가끔 확인해야 한다.
