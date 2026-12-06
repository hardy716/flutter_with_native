# 기능 #3 — 파일 경로

측정일: 2026-12-06 · Flutter 3.50.1 / Dart 3.14.0

대응 패키지: `path_provider` (월 11.6M 다운로드, 모바일 플러그인 중 1위)

## 구현한 것

디렉터리 경로 세 개를 한 번의 호출로 읽는다.

| | Android | iOS |
|---|---|---|
| temporary | `Context.getCacheDir()` | `NSFileManager.temporaryDirectory` |
| appSupport | `Context.getFilesDir()` | `NSApplicationSupportDirectory` |
| documents | `Context.getDataDir()` | `NSDocumentDirectory` |

이번 기능의 주제는 **객체 반환값의 생명주기**다. 기능 #1·#2 와 달리
네이티브가 문자열이 아니라 객체(`java.io.File`, `NSURL`)를 돌려주고,
거기서 다시 값을 꺼내야 한다.

## 검증 결과

`integration_test/f03_app_paths_test.dart`, 양 플랫폼 7개 테스트 통과.

```
Android
  temporary:  /data/user/0/com.example.flutter_with_native/cache
  appSupport: /data/user/0/com.example.flutter_with_native/files
  documents:  /data/user/0/com.example.flutter_with_native

iOS
  temporary:  .../Application/<uuid>/tmp
  appSupport: .../Application/<uuid>/Library/Application Support
  documents:  .../Application/<uuid>/Documents
```

두 방식이 같은 경로를 돌려준다. 돌려준 경로에 실제로 파일을 쓰고 읽어서
문자열만 맞는 것이 아님을 확인했다.

Android 구현은 호출마다 JNI 참조를 여섯 개(`File` 3개 + `JString` 3개)
만든다. 1만 회 반복(= 6만 개 > 5만 한도) 테스트를 통과했다.

## 호출 지연 — `read()` 1000회

| 플랫폼 | 방식 | p50 | p95 | p99 |
|---|---|---|---|---|
| Android | MethodChannel | 92µs | 181µs | 257µs |
| Android | JNIgen | **15µs** | 21µs | 177µs |
| iOS | MethodChannel | 50µs | 77µs | 124µs |
| iOS | FFIgen | **49µs** | 67µs | 83µs |

기능 #2 와 같은 패턴이 반복됐다. Android 는 약 6배 차이, iOS 는 사실상
동률이다.

세 기능의 결과를 모으면 경향이 분명하다.

| | Android MC | Android 직접 | iOS MC | iOS 직접 |
|---|---|---|---|---|
| #1 기기 정보 (호출 2회) | 88µs | 7µs | 36µs | 15µs |
| #2 패키지 정보 (호출 1회) | 93µs | 13µs | 45µs | 44µs |
| #3 파일 경로 (호출 1회) | 92µs | 15µs | 50µs | 49µs |

**Android MethodChannel 의 p50 은 무슨 일을 하든 90µs 근처로 일정하다.**
반면 직접 호출 쪽은 네이티브 작업량에 비례해 7 → 13 → 15µs 로 늘어난다.
즉 Android 에서 측정되는 것은 대부분 고정된 경계 비용이다.

iOS 는 MethodChannel 의 고정 비용 자체가 Android 의 절반 수준이라,
네이티브 작업이 조금만 늘어도 두 방식이 같아진다.

## 코드량

| | MethodChannel | Bottom-up |
|---|---|---|
| #1 | 65 | 117 |
| #2 | 82 | 94 |
| #3 | **76** | **103** |
| 누적 | **223** | **314** |

#3 에서 다시 벌어졌다. iOS 구현이 46줄로 커진 탓이다 — `NSArray` 에서
`NSURL` 을 꺼내며 런타임 타입 검사를 해야 하고, `temporaryDirectory` 의
후행 슬래시를 다듬어야 했다.

## 이번 기능에서 드러난 것

### 객체를 돌려받으면 해제할 것이 두 배가 된다

```dart
// Kotlin — 한 줄, GC 가 처리
context.cacheDir.absolutePath

// Dart(JNI) — File 과 JString 을 각각 해제해야 한다
static String _pathOf(File? directory, Arena arena) {
  if (directory == null) return '';
  directory.releasedBy(arena);
  final JString? path = directory.absolutePath?..releasedBy(arena);
  return path?.toDartString() ?? '';
}
```

중간 객체가 늘어날수록 이 부담이 선형으로 증가한다. 체인이 깊은 API
(`a.b().c().d()`)를 Bottom-up 으로 쓰면 각 단계를 모두 arena 에 등록해야
한다. 한 단계라도 빠뜨리면 누수된다.

`using()` 블록을 함수 전체에 두르고, 객체를 받는 즉시 `..releasedBy(arena)`
를 붙이는 것을 기본 패턴으로 삼는 편이 안전하다.

### iOS 의 Application Support 는 존재하지 않는다

테스트가 처음에 실패하면서 드러났다. **원시 OS API 는 경로를 계산해
돌려줄 뿐 디렉터리를 만들어 주지 않는다.** iOS 의
`Library/Application Support` 는 앱이 처음 만들기 전까지 없다.

`path_provider` 는 내부에서 `createDirectory(at:withIntermediateDirectories:)`
를 호출해 이 차이를 가린다. 즉 플러그인이 하는 일은 바인딩만이 아니다.

Bottom-up 으로 플러그인을 대체할 때 **플러그인이 조용히 해주던 보정 작업을
같이 옮겨야 한다.** 바인딩만 생성하면 동작이 미묘하게 달라진다.

Android 는 `getFilesDir()` 가 없으면 만들어 주므로 이 문제가 없다. 같은
`appSupport` 라도 두 플랫폼의 보장 수준이 다르다.

### FFIgen 이 Objective-C 브릿지 파일(.m)을 만들기 시작했다

`NSFileManager` 를 포함하자 FFIgen 이 `apple_bindings.m`(158줄)을 함께
생성했다. Objective-C 블록 트램폴린이 필요해서다 (`NSFileManagerDelegate`
등이 블록 인자를 받는다).

공식 가이드가 명시한다 — 이 파일은 **반드시 앱과 함께 컴파일되어야 한다.**

대응:

1. ffigen 설정의 `Output.objectiveCFile` 을 `ios/Runner/apple_bindings.m`
   으로 지정해 Xcode 가 집어갈 수 있는 위치에 둔다.
2. `tool/add_ios_source.py` 로 pbxproj 에 등록한다
   (`lastKnownFileType = sourcecode.c.objc`).

이것이 "Bottom-up 은 네이티브 코드 0줄"이라는 말에 붙는 첫 단서다.
**내가 쓰지 않을 뿐, 빌드에는 네이티브 파일이 들어간다.** 기능 #1·#2 에서는
운 좋게 생성되지 않았을 뿐이다.

### package:objective_c 의 경계

기능 #2 에서는 `NSBundle` 이 이미 제공되어 생성이 불필요했는데, 이번
`NSFileManager` 는 없어서 직접 생성해야 했다. 제공되는 것과 아닌 것의
경계가 미리 알기 어렵다.

현재 제공 목록(`NSArray`, `NSBundle`, `NSData`, `NSDate`, `NSDictionary`,
`NSError`, `NSLocale`, `NSNumber`, `NSObject`, `NSProgress`, `NSRunLoop`,
`NSSet`, `NSStream`, `NSString`, `NSTimer`, `NSURL`, `NSValue` 등)은 값
타입과 컬렉션 중심이고, `NSFileManager` 처럼 시스템 서비스에 해당하는
클래스는 빠져 있다.

### NS_OPTIONS 는 enum 이 아니라 static const 로 나온다

```dart
// NS_ENUM → Dart enum
NSSearchPathDirectory.NSDocumentDirectory

// NS_OPTIONS → sealed class + static const int
NSSearchPathDomainMask.NSUserDomainMask   // == 1
```

그래서 `URLsForDirectory` 의 시그니처가 비대칭이다.

```dart
objc.NSArray URLsForDirectory(
  NSSearchPathDirectory directory, {
  required int inDomains,   // ← enum 이 아니라 int
})
```

비트 플래그라 조합이 가능해야 해서 이렇게 생성된다. 타입 안전성이 한 단계
떨어지므로 잘못된 상수를 넘겨도 컴파일러가 막지 못한다.

## 누적 상태

- 생성물: Android 93개 파일 25,238줄 + iOS `apple_bindings.dart` 4,257줄
  + `apple_bindings.m` 158줄
- 직접 작성: MethodChannel 223줄 / Bottom-up 314줄
