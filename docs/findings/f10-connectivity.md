# 기능 #10 — 연결 상태 (네이티브 → Dart 역방향 호출)

측정일: 2026-12-06 · Flutter 3.50.1 / Dart 3.14.0 / pigeon 30.0.4

대응 패키지: `connectivity_plus` (월 4.9M 다운로드)

## 구현한 것

| | Android | iOS |
|---|---|---|
| 조회 | `ConnectivityManager.activeNetwork` | `NWPathMonitor` 의 최신 path |
| 감시 | `ConnectivityManager.NetworkCallback` | `NWPathMonitor.pathUpdateHandler` |

두 방식으로 구현했다.

- **MethodChannel + EventChannel** — 전통적인 조합
- **Pigeon Native Interop + `@FlutterApi`** — 네이티브가 Dart 를 직접 호출

## 먼저, 기능 #8 의 결론을 보정한다

기능 #8 에서 "Pigeon Native Interop 으로는 스트림을 만들 수 없다"고 적었다.
정확히는 **`@EventChannelApi` 가 안 되는 것**이고, `@FlutterApi` 는
지원된다. 네이티브에서 Dart 로 값을 밀어 넣는 것 자체가 불가능하지는 않다.

| | EventChannel | `@FlutterApi` |
|---|---|---|
| Dart 쪽 모양 | `Stream` | 콜백 인터페이스 구현 |
| 구독 생명주기 | 채널이 관리 | `setUp(api)` / `setUp(null)` 직접 |
| 타입 안전 | 없음 (`Object?`) | 있음 |
| Pigeon NI 지원 | X | **O** |

## 그런데 Android 에서 반쪽만 동작한다

양 플랫폼 8개 테스트 통과. 전체 스위트 73개. 하지만 통과한 내용이 플랫폼마다
다르다.

```
[android] 유휴 중 push — EventChannel=true  @FlutterApi=false
[ios]     유휴 중 push — EventChannel=true  @FlutterApi=true
```

### 처음 증상

Android 에서 `@FlutterApi` 콜백이 **아무 일도 일어나지 않았다.** 에러도,
경고도, 로그도 없었다. 그냥 Dart 가 받지 못했다.

Kotlin 쪽에 로그를 넣어 보니 호출은 정상이었다.

```
D f10: emit status=CELLULAR sink=true
```

인스턴스를 찾았고(`sink=true`), `onStatusChanged` 를 불렀고, 정상 반환됐다.
그런데 Dart 쪽 구현에 넣은 `print` 는 한 번도 찍히지 않았다.

### 결정적 실험

`startMonitoring()`(`@HostApi`) 안에서 두 가지를 함께 시도했다.

```kotlin
// A) 이 스레드에서 바로 — @HostApi 실행 중이므로 Dart 는 이 호출을 기다리는 중
val direct = ConnectivityEventsRegistrar().getInstance(engine)
Log.d("f10", "A) 재진입 sink=${direct != null} thread=${Thread.currentThread().name}")
direct?.onStatusChanged(current())

// B) 같은 스레드지만 500ms 뒤 — 그때 Dart 는 유휴 상태
mainHandler.postDelayed({
  val later = ConnectivityEventsRegistrar().getInstance(engine)
  Log.d("f10", "B) 유휴 중 sink=${later != null} thread=${Thread.currentThread().name}")
  later?.onStatusChanged(NetworkStatus.OTHER)
  Log.d("f10", "B) 호출 반환됨")
}, 500)
```

결과:

```
D f10: A) 재진입(HostApi 중) sink=true thread=main
D f10: B) 유휴 중(postDelayed) sink=true thread=main
D f10: B) 호출 반환됨

[DART f10] onStatusChanged(NetworkStatus.cellular)   ← A 만 도달
[PROBE] 받은 이벤트 1개: [셀룰러]
```

**같은 스레드(`main`), 같은 인스턴스(`sink=true`), 둘 다 정상 반환. 그런데
A 만 Dart 에 도달했다.**

### 원인

Pigeon 이 생성하는 JNI 브릿지의 콜백이 **동기**이기 때문이다.

```dart
// connectivity.g.jni.dart
implementer.add(
  r'com.example.flutter_with_native.ConnectivityEventsBridge',
  $p,
  _$invokePointer,
  [if ($impl.onStatusChanged$async) r'onStatusChanged(J)V'],  // ← 항상 거짓
);
```

`$async` 가 거짓이면 jnigen 은 FFI 트램폴린으로 Dart 함수를 **동기 호출**
한다. 이것은 Dart isolate 의 스레드가 네이티브 호출 안에 들어가 있을 때만
성립한다 — 즉 **재진입**일 때만.

Dart 가 유휴 상태로 이벤트 루프를 돌고 있으면, 같은 스레드라도 동기적으로
"끼어들" 수 없다. 호출은 조용히 버려진다.

기능 #8 에서 `SensorEventListener` 에 `$async: true` 가 필요했던 것과
**같은 근본 원인**이다. 다만 그때는 내가 플래그를 켤 수 있었고, 여기서는
Pigeon 생성 코드 안이라 손댈 수 없다.

### `@async` 로도 해결되지 않는다

Pigeon 정의에 `@async` 를 붙여 봤다.

```dart
@FlutterApi()
abstract class ConnectivityEvents {
  @async
  void onStatusChanged(NetworkStatus status);
}
```

Kotlin 은 `suspend fun` 이 되고 Swift 는 `async throws` 가 되고 iOS 쪽은
`implementAsListener` 를 쓰도록 바뀐다. 그런데 **Android 의 JNI 브릿지는
그대로다** — `_ConnectivityEventsRegistrar` 가 `onStatusChanged$async` 를
재정의하지 않아 여전히 `false` 다.

Android 동작은 달라지지 않았다. 그래서 `@async` 를 되돌렸다.

### iOS 는 왜 되나

FFI 쪽은 `ObjCProtocolBuilder` 로 프로토콜을 구현한다. Objective-C 메시지
전송은 메인 런루프를 통해 전달되고, Dart 의 이벤트 루프가 그 런루프와
통합돼 있어 유휴 중에도 전달된다.

**같은 "Pigeon Native Interop `@FlutterApi`" 인데 플랫폼에 따라 능력이
다르다.** 기능 #7(권한)과 같은 구조의 비대칭이다.

### 그래서 어떻게 썼나

초기값은 `startMonitoring()` 실행 중에 **재진입으로** 보낸다. 이것은 Android
에서도 도달한다.

```kotlin
override fun startMonitoring() {
  // ...
  emitReentrant(current())   // @HostApi 실행 중 → 도달
}

private fun emit(status: NetworkStatus) {
  mainHandler.post { ... }   // 유휴 중 → Android 에서는 사라짐
}
```

이후 네트워크 변화 통지는 iOS 에서만 도달한다. 실무라면 **Android 는
EventChannel 로 가야 한다.**

## 또 하나의 함정 — 생성 파일 간 불일치

`@async` 를 붙였다 뗐을 때 빌드가 이렇게 깨졌다.

```
lib/gen/pigeon/connectivity.native_interop.g.dart:842:8: Error:
The return type of the method '_ConnectivityEventsRegistrar.onStatusChanged'
is 'void', which does not match the return type, 'Future<void>', of the
overridden method, 'Object with $ConnectivityEventsBridge.onStatusChanged'.
```

두 생성 파일의 세대가 어긋났다.

- `connectivity.native_interop.g.dart` — 새 스키마(동기)로 재생성됨
- `connectivity.g.jni.dart` — **이전에 컴파일된 Kotlin**(`suspend`)에서 생성됨

JNIgen 이 컴파일된 바이트코드를 읽기 때문이다. 그런데 Kotlin 을 다시
컴파일하려고 `flutter build apk` 를 돌리면 **Dart 도 함께 컴파일되면서 위
에러로 실패한다.** 교착이다.

해결은 공식 가이드가 적어 둔 명령이다 — Dart 를 건드리지 않고 Kotlin 만
컴파일한다.

```bash
cd android && ./gradlew compileReleaseKotlin
dart run pigeon --input pigeons/connectivity.dart
```

`tool/generate.sh` 가 `flutter build apk --release` 를 쓰고 있었는데,
**`./gradlew compileReleaseKotlin` 으로 바꿨다.** 스키마의 시그니처 모양이
바뀌는 경우에 이 차이가 결정적이다.

## `@FlutterApi` 등록은 수동이다

EventChannel 은 구독자가 생기고 사라지는 것을 채널이 관리한다
(`onListen`/`onCancel` 이 네이티브에서 자동으로 불린다).

`@FlutterApi` 는 내가 관리한다.

```dart
void start() {
  pigeon.ConnectivityEvents.setUp(_EventsSink(...));
  _host.startMonitoring();
}

void stop() {
  _host.stopMonitoring();
  pigeon.ConnectivityEvents.setUp(null);   // 빠뜨리면 등록이 남는다
}
```

공식 가이드가 "Stale `@FlutterApi` registrations" 로 경고하는 부분이다 —
**Dart 에는 isolate 종료 훅이 없다.** 명시적으로 해제하지 않으면 핫 리스타트
후에도, 엔진이 사라진 뒤에도 네이티브 메모리에 등록이 남는다.

구독/해제를 15회 반복하는 테스트로 누수가 없는지 확인했다.

## 정리 — 네이티브 → Dart push 선택

```
네이티브에서 Dart 로 값을 밀어 넣어야 한다
│
├─ Android 를 지원한다  →  EventChannel
│                          (@FlutterApi 는 유휴 중 전달이 안 된다)
│
└─ iOS 전용이다        →  @FlutterApi 도 가능
                           타입 안전하고 경계 비용도 낮다
```

Pigeon 하나로 양 플랫폼 push 를 통일하려는 시도는 Flutter 3.50 시점에서는
아직 이르다.

## 누적 상태

- 통합 테스트: 73개, 양 플랫폼 통과
- Pigeon 파일 4개
