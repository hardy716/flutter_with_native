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

## [2026-12-07 최종] 버그가 아니었다 — 테스트 하네스 현상이었다

이 문서는 원래 "Android 에서 `@FlutterApi` 가 유휴 중 전달되지 않는다"고
적고 있었다. **틀렸다.** 실제 앱에서는 양 플랫폼 모두 정상 전달된다.

### 결정적 증거

최소 재현 앱을 `integration_test` 없이 **그냥 앱으로** 띄우고 logcat 을 봤다.

```
PROBE_APP main zone=687434979
PigeonProbe: calling onPing(1) [reentrant] sink=true thread=main
PROBE_APP callback ping=1 zone=687434979
PROBE_APP stream received 1
PigeonProbe: calling onPing(2) [idle (postDelayed)] sink=true thread=main
PROBE_APP callback ping=2 zone=687434979
PROBE_APP stream received 2          ← 유휴 중에도 도착
PROBE_APP RESULT received=2 [1, 2]
```

콜백이 **같은 zone** 으로 들어오고 스트림까지 정상적으로 흐른다.

### 왜 테스트에서는 사라졌나

`integration_test` 안에서 같은 코드를 돌리면 zone 이 갈린다.

```
[direct]    수신 1건 [1]      zone: ping1=375302459 | ping2=655869473
[microtask] 수신 1건 [1]      zone: ping1=711413780 | ping2=655869473
[timer]     수신 2건 [1, 2]   zone: ping1=906682909 | ping2=655869473
                                   (테스트 zone 은 ping1 쪽과 같다)
```

- 재진입 콜백(ping 1)은 **테스트 zone** 안에서 실행된다 — Dart 가 네이티브
  호출을 기다리는 중이므로 호출자의 zone 이 그대로 유지된다.
- 유휴 중 콜백(ping 2)은 **다른 zone**(매번 같은 값)으로 들어온다.
- 그 zone 에서 `StreamController.add` 나 `scheduleMicrotask` 로 넘긴 일은
  테스트가 `await` 하는 동안 배수되지 않는다. `Timer.run` 으로 감싸면 실제
  이벤트 루프를 타서 전달된다.

즉 **Pigeon 도, 내 앱 코드도 정상이다.** 내 통합 테스트가 하네스 고유의
현상을 측정하고 있었다.

### 확인한 것과 배제한 것

| 가설 | 결과 |
|---|---|
| Pigeon JNI 생성 코드의 `$async` 누락 | ❌ 무관 |
| 생성물 세대 불일치 | ❌ 무관 |
| 호출 타이밍 (`post` vs `postDelayed`) | ❌ 무관 |
| Pigeon 파일 개수 / enum 인자 | ❌ 무관 |
| 순수 Dart `StreamController` + `onListen` | ❌ 정상 (`[1,2,3]`) |
| **`integration_test` zone 경계** | ✅ **원인** |

### 남는 교훈

1. **`@FlutterApi` 는 Android 에서도 정상 동작한다.** 기능 #8 에서 적은
   "Pigeon NI 로는 네이티브→Dart push 가 안 된다"는 `@EventChannelApi` 에만
   해당하고, `@FlutterApi` 로는 된다.
2. **통합 테스트에서 네이티브 콜백을 검증할 때 zone 을 조심해야 한다.**
   유휴 중 도착하는 콜백이 스트림/microtask 로 값을 넘기면 테스트가
   놓칠 수 있다. `Timer.run` 으로 감싸거나 동기적으로 수집해야 한다.
3. **"에러 없이 조용히 안 되는 것"을 보면 측정 장치부터 의심해야 한다.**
   나는 이것을 프레임워크 버그로 단정하고 이슈 초안까지 썼다.

전체 조사 기록(최소 재현 앱 + 이분 탐색 6단계)은
`upstream/pigeon-jni-flutterapi` 브랜치의 `repro/README.md` 에 있다.

---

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

최소 재현 결과를 반영하면 이렇게 말하는 것이 정확하다.

- `@FlutterApi` 는 Android 에서도 **원칙적으로 동작한다**
  (최소 재현 프로젝트에서 확인).
- 다만 이 프로젝트에서는 동작하지 않으며 **원인을 찾지 못했다.**
- 따라서 실무에서 `@FlutterApi` 를 쓸 때는 **유휴 중 전달이 실제로
  되는지 반드시 직접 확인**해야 한다. 실패해도 에러가 나지 않는다.
- 확실한 선택지가 필요하면 EventChannel 이 안전하다.

## 누적 상태

- 통합 테스트: 73개, 양 플랫폼 통과
- Pigeon 파일 4개
