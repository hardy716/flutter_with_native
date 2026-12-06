# 기능 #7 — 카메라 권한 (Bottom-up 의 한계)

측정일: 2026-12-06 · Flutter 3.50.1 / Dart 3.14.0

대응 패키지: `permission_handler` (월 4.3M 다운로드)
공식 참조: `flutter/demos` 의 `permissions_plugin` (JNIgen 사용)

## 구현한 것

| | Android | iOS |
|---|---|---|
| 조회 | `ContextCompat.checkSelfPermission` | `AVCaptureDevice.authorizationStatus(for:)` |
| 요청 | `ActivityCompat.requestPermissions` | `AVCaptureDevice.requestAccess(for:completionHandler:)` |
| 결과 | `Activity.onRequestPermissionsResult` | 완료 블록 |

## 검증 결과

양 플랫폼 7개 테스트 통과. 전체 스위트 47개.

```
Android  [MethodChannel] 거부됨        / [JNIgen] 거부됨
iOS      [MethodChannel] 아직 묻지 않음 / [FFIgen] 아직 묻지 않음
```

권한 *요청*은 시스템 다이얼로그를 띄우므로 자동 테스트하지 않았다. 조회와
"결과를 받을 수 있는가"를 검증했다.

## 핵심 발견 — 같은 Bottom-up 인데 플랫폼에 따라 능력이 다르다

| | MethodChannel | Bottom-up |
|---|---|---|
| Android 요청 결과 수신 | O | **X** |
| iOS 요청 결과 수신 | O | O |

지금까지 Bottom-up 의 제약은 "Dart 코드가 플랫폼별로 갈린다", "메모리를
직접 관리한다" 같은 **불편함**이었다. 여기서 처음으로 **불가능**을 만났다.

### Android 가 안 되는 이유

권한 요청 결과는 `Activity.onRequestPermissionsResult` 로 돌아온다. 이
콜백을 받으려면 둘 중 하나가 필요하다.

- `Activity` 를 상속해 메서드를 재정의한다
- Flutter 플러그인의 `RequestPermissionsResultListener` 를 등록한다

둘 다 Kotlin 코드다. JNIgen 바인딩은 Dart 에서 Java 를 *부르는* 도구이지,
Java 가 Dart 를 *부르게* 만드는 도구가 아니다.

공식 `permissions_plugin` 데모도 정확히 이 지점에서 멈춰 있다.

```dart
if (ActivityCompat.shouldShowRequestPermissionRationale(activity, jPermission)) {
  debugPrint('I should ask for permission');
  // TODO: Flow to show UI to reshow perms dialog
  return -2;
}
```

즉 공식 예제조차 요청 결과 처리를 구현하지 못했다.

이 프로젝트의 MethodChannel 구현은 `MainActivity` 에서 재정의해 해결한다.

```kotlin
override fun onRequestPermissionsResult(
  requestCode: Int, permissions: Array<out String>, grantResults: IntArray,
) {
  if (!PermissionsMethodChannel.onRequestPermissionsResult(requestCode, grantResults)) {
    super.onRequestPermissionsResult(requestCode, permissions, grantResults)
  }
}
```

**Bottom-up 의 "네이티브 코드 0줄"이 여기서 깨진다.**

### iOS 가 되는 이유

Apple 의 API 는 결과를 완료 블록으로 돌려준다. FFIgen 이 그 블록을 Dart
콜백으로 감싸 준다.

```dart
final handler = ObjCBlock_ffiVoid_bool.listener((bool granted) {
  completer.complete(granted ? PermissionStatus.granted : PermissionStatus.denied);
});
AVCaptureDeviceAuthorization.requestAccessForMediaType(
  'vide'.toNSString(), completionHandler: handler);
```

`fromFunction` 이 아니라 `listener` 를 써야 한다. 문서가 "The completion
handler is called on an arbitrary dispatch queue" 라고 명시하고, `listener`
가 결과를 등록한 isolate 로 되돌려 준다.

이 블록이 동작하려면 FFIgen 이 만든 `ios/Runner/apple_bindings.m` 이 빌드에
포함돼 있어야 한다(기능 #3 에서 등록해 둔 것).

### 정리

**네이티브 API 가 결과를 "반환값/블록"으로 주면 Bottom-up 으로 받을 수 있고,
"프레임워크 콜백"으로 주면 받을 수 없다.**

Android 의 `onActivityResult`, `onRequestPermissionsResult`,
`BroadcastReceiver`, 각종 `Listener` 인터페이스가 모두 후자다. Android 에서
Bottom-up 으로 커버할 수 없는 영역이 생각보다 넓다.

## 상태 표현력도 다르다

| | Android | iOS |
|---|---|---|
| API 반환 | `PERMISSION_GRANTED` / `PERMISSION_DENIED` | `AVAuthorizationStatus` 4가지 |
| 아직 묻지 않음 구분 | **불가** | 가능 |

Android 는 `shouldShowRequestPermissionRationale` 로 추정할 수 있지만
Activity 가 필요하고 정확하지도 않다.

공통 인터페이스를 만들 때는 **정보가 적은 쪽에 맞춰야 한다.** 테스트
출력에서 Android 가 "거부됨", iOS 가 "아직 묻지 않음" 으로 나온 것이 그
증거다 — 실제로는 양쪽 다 아직 묻지 않은 상태였다.

## 호출 지연 — `check()` 1000회

| 플랫폼 | MethodChannel | Bottom-up |
|---|---|---|
| Android | p50 93µs | **p50 12µs** |
| iOS | p50 57µs | **p50 24µs** |

기능 #1~#3 과 같은 패턴이다. 조회가 가벼우니 경계 비용이 그대로 드러난다.

## 세 번째 "플러그인은 바인딩만이 아니다"

기능 #3(디렉터리 생성), #4(`<queries>`)에 이어 세 번째 사례다.

| | 필요한 선언 | 없으면 |
|---|---|---|
| Android | `<uses-permission android:name="android.permission.CAMERA"/>` | `checkSelfPermission` 이 항상 DENIED, 다이얼로그도 안 뜸 |
| iOS | `NSCameraUsageDescription` (Info.plist) | `requestAccess` 호출 시 **앱이 즉시 죽음** |

둘 다 MethodChannel 이냐 Direct Native Interop 이냐와 무관한 플랫폼 요구
사항이다. 바인딩을 생성한다고 해결되지 않는다.

## ffigen 관련 발견

### Objective-C 카테고리는 plain extension 이 된다

```dart
// 생성물
extension type AVCaptureDevice._(objc.ObjCObject object$) { ... }
extension AVCaptureDeviceAuthorization on AVCaptureDevice { ... }  // 카테고리
```

`authorizationStatusForMediaType` 과 `requestAccessForMediaType` 은 카테고리
쪽에 있다. Dart 의 **extension 정적 멤버는 확장된 타입 이름으로 부를 수
없다.**

```dart
AVCaptureDevice.authorizationStatusForMediaType(...)        // 컴파일 실패
AVCaptureDeviceAuthorization.authorizationStatusForMediaType(...)  // 정상
```

에러 메시지("The method isn't defined for the type 'AVCaptureDevice'")가
원인을 가리지 않아서, 생성 파일에서 어느 extension 에 들어갔는지 직접
찾아야 했다. 기능 #2 의 `NSBundleResourceRequestAdditions` 와 같은 패턴이다.

### NSString 상수는 생성되지 않는다

`AVMediaTypeVideo` 는 AVMediaFormat.h 의 `NSString * const` 인데 FFIgen 이
생성하지 않는다. 값(`"vide"`)을 직접 써야 했다.

## jni 관련 발견

`JArray.of` 는 생성자가 아니라 정적 메서드다.

```dart
JArray<JString>.of(JString.type, [x])   // 컴파일 실패 (명명 생성자로 해석)
JArray.of(JString.type, <JString>[x])   // 정상
```

## 누적 상태

- 통합 테스트: 47개, 양 플랫폼 통과
- 직접 작성: MethodChannel 누적 / Bottom-up 누적은 f08 에서 재집계
