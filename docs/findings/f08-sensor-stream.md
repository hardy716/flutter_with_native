# 기능 #8 — 센서 스트림 (Pigeon Native Interop 으로는 불가능)

측정일: 2026-12-06 · Flutter 3.50.1 / Dart 3.14.0 / pigeon 30.0.4

대응 패키지: `sensors_plus` (월 957K 다운로드)

## 핵심 — 공식 문서의 제약을 직접 확인했다

`@EventChannelApi` 에 `useJni: true` 를 붙여 생성을 시도했다.

```
Error: pigeons/_probe_event.dart: Kotlin JNI does not support event channels
yet (in API "ProbeEvents"). Move them to a separate pigeon file that doesn't
use Kotlin JNI (`KotlinOptions.useJni` or `--kotlin_use_jni`).
```

**생성 단계에서 거부된다.** 런타임 실패가 아니라 코드 생성 자체가 막힌다.
공식 가이드가 `@EventChannelApi`, `@ProxyApi`, `@TaskQueue` 를 미지원으로
명시한 것이 그대로다.

따라서 Flutter 3.50 시점에서 스트림의 선택지는 둘뿐이다.

| 방식 | 가능 |
|---|---|
| EventChannel | O |
| Bottom-up (JNIgen / FFIgen) | O |
| **Pigeon Native Interop** | **X** |

Pigeon 을 쓰고 싶다면 스트림만 `useJni`/`useFfi` 없는 별도 파일로 분리해야
한다. 즉 한 플러그인 안에 전송 방식이 둘로 갈린다.

## 검증 결과

양 플랫폼 7개 테스트 통과. 전체 스위트 54개.

```
Android  가속도계: EventChannel=true  JNIgen=true
         [EventChannel] 5개, 마지막 x=0.00 y=9.78 z=0.81
         [JNIgen]       5개, 마지막 x=0.00 y=9.78 z=0.81

iOS      가속도계: EventChannel=false FFIgen=false   (시뮬레이터)
```

두 방식이 같은 값(중력 9.78)을 돌려준다.

iOS 시뮬레이터에는 가속도계가 없어서 `isAccelerometerAvailable` 이 false 다.
양쪽 구현이 모두 이 경로를 올바르게 처리하는 것까지 검증했다. 실기기에서의
스트리밍은 이번에 확인하지 못했다.

## 기능 #7 의 결론을 정정한다

기능 #7 에서 "Bottom-up 은 네이티브 콜백을 받을 수 없다" 고 적었다.
**정확하지 않았다.** 올바른 구분은 이렇다.

| 콜백이 도착하는 곳 | Bottom-up 으로 받을 수 있는가 | 예 |
|---|---|---|
| 내가 등록한 리스너 객체 | **O** | `SensorEventListener`, 완료 블록 |
| 프레임워크가 소유한 객체 | X | `Activity.onRequestPermissionsResult` |

JNIgen 은 Java 인터페이스의 Dart 구현체를 만들어 준다.

```dart
final listener = SensorEventListener.implement(
  $SensorEventListener(
    onSensorChanged$async: true,
    onSensorChanged: (SensorEvent? event) { ... },
    onAccuracyChanged$async: true,
    onAccuracyChanged: (Sensor? sensor, int accuracy) {},
  ),
);
manager.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_GAME);
```

Kotlin 코드는 0 줄이다. 권한에서 막혔던 것은 "콜백"이라서가 아니라
"내가 그 객체를 소유하지 않아서"였다.

## 가장 값비쌌던 함정 — `$async: true`

처음 구현에서 **스트림이 조용히 비어 있었다.** 에러도 경고도 없었다.
`registerListener` 는 성공하고, 센서는 가용하고, 콜백만 오지 않았다.

원인은 JNIgen 이 생성한 콜백의 기본 동작이다.

```dart
abstract base mixin class $SensorEventListener {
  factory $SensorEventListener({
    required void Function(...) onSensorChanged,
    core$_.bool onSensorChanged$async,   // ← 기본값 false
  }) = _$SensorEventListener;
}
```

`$async: false`(기본값)는 **Java 스레드에서 Dart 함수를 동기로 호출**한다.
생성 코드가 FFI 트램폴린(`_$invokePointer`)을 직접 부른다. 이것은 호출하는
Java 스레드가 곧 Dart isolate 의 스레드일 때만 동작한다.

센서 이벤트는 `SensorManager` 가 소유한 백그라운드 핸들러 스레드에서 온다.
그 스레드는 우리 isolate 에 동기로 진입할 수 없다.

`$async: true` 로 두면 `RawReceivePort` 를 거쳐 isolate 의 이벤트 루프로
넘어간다. 스레드 경계를 넘을 수 있다.

```dart
$p = jni$_.RawReceivePort(($m) {
  final $i = jni$_.MethodInvocation.fromMessage($m);
  final $r = _$invokeMethod($p.sendPort.nativePort, $i);
  $i.args?.release();
  jni$_.ProtectedJniExtensions.returnResult($i.result, $r);
});
```

**교훈: Java 콜백이 백그라운드 스레드에서 올 가능성이 있으면 `$async: true`
가 기본이어야 한다.** 기본값이 반대라서, 모르면 디버깅할 단서가 전혀 없다.

관련해서 비동기 콜백은 **인자를 직접 해제하면 안 된다.** 위 코드의
`$i.args?.release()` 가 정리한다. 내가 또 해제하면 `DoubleReleaseError` 다.
콜백 안에서 내가 *새로 얻은* 것(`event.values`)만 해제한다.

## 두 OS 의 API 모양이 다르다

| | Android | iOS |
|---|---|---|
| 모델 | 리스너 등록 (push) | 수집 시작 후 읽기 (pull) 또는 블록 |
| Bottom-up 구현 | `SensorEventListener.implement()` | `startAccelerometerUpdates()` + 폴링 |
| 복잡도 | 인터페이스 구현 + `$async` 주의 | 훨씬 단순 |

CoreMotion 은 `startAccelerometerUpdatesToQueue:withHandler:` 블록 방식도
있지만, 폴링 방식(`accelerometerData` 읽기)이 있어서 블록과
`NSOperationQueue` 를 다루지 않아도 됐다.

같은 "센서 스트림"인데 Bottom-up 구현의 구조가 플랫폼마다 다르다. Top-down
이라면 이 차이가 네이티브 구현체 안으로 숨겨졌을 것이다 — **할 수만
있었다면.**

## 스트림을 선택할 때

```
스트림이 필요하다
   │
   ├─ Pigeon 을 쓰고 싶다
   │     └─ 스트림만 별도 Pigeon 파일(useJni/useFfi 없이) → EventChannel 로 생성
   │        한 플러그인 안에 전송 방식이 둘로 갈린다
   │
   ├─ 고빈도이고 경계 비용을 줄이고 싶다
   │     └─ Bottom-up. 단 Android 는 $async: true 필수
   │
   └─ 단순하게 가고 싶다
         └─ EventChannel
```

공식 문서가 Pigeon Native Interop 의 용례로 "high-frequency data streaming
(for example, audio or camera frames)" 를 들면서 정작 `@EventChannelApi` 를
지원하지 않는 것은 모순처럼 보인다. 실제로는 "`@HostApi` 동기 메서드를
빠르게 반복 호출하는 것"을 뜻하는 것으로 읽어야 한다. push 형 스트림은
아직 범위 밖이다.

## iOS 실기기 검증 (2026-12-07 추가)

시뮬레이터에는 가속도계가 없어 "센서 없음" 경로만 확인했었는데, 실기기에서
스트리밍까지 확인했다.

```
[EventChannel] 5개, 마지막 x=-0.09 y=-0.03 z=-0.99
[FFIgen]       5개, 마지막 x=-0.10 y=-0.03 z=-0.99
```

**Bottom-up(FFIgen + CoreMotion) 경로가 실기기에서 정상 동작한다.** 두 방식의
값도 일치한다.

### 그 과정에서 발견 — 두 OS 의 단위가 다르다

| | API | 단위 | 정지 시 중력 |
|---|---|---|---|
| Android | `SensorManager` (`TYPE_ACCELEROMETER`) | m/s² | ≈ 9.81 |
| iOS | `CoreMotion` (`CMAcceleration`) | **G** | ≈ 1.0 |

실측이 그대로 보여준다.

```
Android  x=0.00  y=9.78  z=0.81     ← m/s²
iOS      x=-0.10 y=-0.03 z=-0.99    ← G
```

처음에 "중력 제곱합이 50 보다 커야 한다"고 단언했다가 iOS 실기기에서
`0.993` 이 나와 실패했다. 버그가 아니라 **정확히 1G** 였다.

이것은 **Bottom-up 의 구조적 성질**이다. 생성된 바인딩은 OS 가 주는 값을
그대로 올린다. 공통 인터페이스(`AccelerometerSample`)를 씌워도 **의미는
통일되지 않는다** — 같은 `x, y, z` 필드인데 플랫폼마다 단위가 다르다.

Top-down 이었다면 네이티브 구현체에서 맞출 수 있었겠지만, 이 기능은
Pigeon Native Interop 으로 만들 수 없다(위 참조). 그래서 **호출자가 알아야
한다.** `sensors_plus` 같은 플러그인은 내부에서 이 차이를 보정한다 —
"플러그인이 하는 일은 바인딩만이 아니다"의 네 번째 사례다.

테스트도 플랫폼별 기댓값으로 고쳤다.

```dart
final double expectedGravity = Platform.isAndroid ? 9.81 : 1.0;
```

## 유효기간 — 곧 바뀐다

이 결론은 **Flutter 3.50 / pigeon 30.0.4 시점 기준**이다.

메인테이너가 flutter/packages#13727 "[pigeon] native interop streams"
(2026-11-19 작성, 55개 파일)를 진행 중이다. 머지되면 Native Interop 에서도
스트림이 지원되고 이 기능의 전제가 무너진다.

그 PR 이 스트림 콜백에 `$async => true` 를 켜는 것도 확인했다 — 기능 #10
에서 발견한 문제와 같은 메커니즘이다. 다만 `@FlutterApi` 에는 적용하지
않아서 #10 의 문제는 그 PR 이후에도 남는다.

## 누적 상태

- 통합 테스트: 54개, 양 플랫폼 통과
