# 기능 #9 — 네이티브 이미지 처리 (대용량 바이트 전달)

측정일: 2026-12-06 · Flutter 3.50.1 / Dart 3.14.0 / pigeon 30.0.4

## 구현한 것

512x512 RGBA 같은 큰 버퍼를 네이티브로 넘겨 그레이스케일로 바꿔 받는다.
Top-down(Pigeon Native Interop), `@async` 없이 — 동기 표면을 남겨서
Background Isolate 에서 직접 호출하는 것까지 보기 위해서다.

메서드는 셋이다.

| 메서드 | 입력 | 출력 | 목적 |
|---|---|---|---|
| `grayscale` | 큼 | 큼 | 실제 작업 |
| `averageLuminance` | 큼 | `double` | 입력만 큰 경우 |
| `echoBytes` | 큼 | 큼 | **연산 없음 — 전송 비용만 분리** |

MethodChannel 구현은 **같은 네이티브 구현체(`ImageProcessorImpl`)를
호출한다.** 연산이 아니라 경계 비용만 비교하기 위해서다.

## 검증 결과

양 플랫폼 9개 테스트 통과. 전체 스위트 65개.

두 방식이 **바이트 단위로 동일한 결과**를 낸다. 그레이스케일 출력이 실제로
R==G==B 이고 알파가 보존되는 것까지 확인했다.

## 핵심 측정 1 — 전송 비용만 (`echoBytes`, 연산 없음)

| 크기(왕복) | Android MC | Android Pigeon | 비율 | iOS MC | iOS Pigeon | 비율 |
|---|---|---|---|---|---|---|
| 16KB | 122µs | **24µs** | 5.08배 | 48µs | **23µs** | 2.09배 |
| 256KB | 384µs | **168µs** | 2.29배 | 125µs | **76µs** | 1.64배 |
| 1MB | 1316µs | **703µs** | 1.87배 | 288µs | **223µs** | 1.29배 |
| 4MB | 5675µs | **3554µs** | 1.60배 | 1471µs | **1225µs** | 1.20배 |

Android 기준 **절감되는 절대 시간**은 98 → 216 → 613 → 2121µs 로 데이터
양에 따라 커진다. 하지만 **비율은 5.08 → 1.60배로 줄어든다.**

이유는 두 비용이 성질이 다르기 때문이다.

```
MethodChannel 총비용 = 고정비(약 90~120µs) + 바이트당 비용 × 크기
Pigeon NI 총비용     = 고정비(약 20µs)      + 바이트당 비용 × 크기
```

작은 데이터에서는 고정비 차이가 지배해 비율이 크고, 큰 데이터에서는
바이트당 비용이 지배한다. 그리고 **바이트당 비용 자체는 1.6~2배 차이에
그친다.**

> **"대용량 데이터에서 Direct Native Interop 이 극적으로 유리하다"는 과장이다.**
> 전송에서 얻는 것은 상수배(약 1.6~2배)이고, 거기에 고정비 약 90µs 가
> 더해질 뿐이다. 데이터가 커질수록 *비율*은 오히려 1에 수렴한다.

이것은 공식 가이드의 경고와도 일치한다 — **직접 호출이 zero-copy 를 뜻하지
않는다.** JNI 쪽에서도 데이터 변환에 복사가 발생한다.

### iOS 실기기 측정 (2026-12-08 추가)

위 iOS 수치는 시뮬레이터다. 실기기(iPhone 16, iOS 26.3.1)에서 다시 쟀다.

| 크기(왕복) | MethodChannel | Pigeon NI | 비율 |
|---|---|---|---|
| 16KB | 48µs | **21µs** | 2.29배 |
| 256KB | 120µs | **97µs** | 1.24배 |
| 1MB | 462µs | **242µs** | 1.91배 |
| 4MB | 1306µs | 1421µs | **0.92배** |

4MB 에서 **MethodChannel 이 더 빨랐다.** 다만 Pigeon 쪽 p99 가 7473µs 로
튀어서(p50 1421µs 대비 5배) 단발성 변동일 가능성이 크다. 시뮬레이터에서는
같은 크기가 1.20배였다.

실기기든 시뮬레이터든 **데이터가 커질수록 비율이 1에 수렴한다**는 경향은
같다. 4MB 에서의 역전은 그 경향의 연장선으로 읽는 편이 안전하다 — 이 구간에서
전송 방식 선택은 성능에 의미가 없다.

> 실기기에서 p95/p99 변동이 시뮬레이터보다 훨씬 크다. 성능 판단을
> 시뮬레이터 수치로만 하면 안 된다는 또 하나의 이유다.

## 핵심 측정 2 — 연산이 섞이면 (`grayscale`)

| 크기 | Android MC | Android Pigeon | 비율 | iOS MC | iOS Pigeon | 비율 |
|---|---|---|---|---|---|---|
| 16KB | 140µs | 39µs | 3.59배 | 254µs | 216µs | 1.18배 |
| 256KB | 617µs | 405µs | 1.52배 | 3184µs | 2926µs | 1.09배 |
| 1MB | 2098µs | 1981µs | 1.06배 | 13259µs | 12458µs | 1.06배 |
| 4MB | 11209µs | 8664µs | 1.29배 | 53909µs | 49282µs | 1.09배 |

`echoBytes` 보다 비율이 더 낮다. **네이티브 연산이 전송 비용을 덮기
때문이다.** 픽셀 루프가 전체 시간의 대부분을 차지하면, 전송 방식을 바꿔 얻는
몫은 작아진다.

> iOS 의 `grayscale` 절대값이 Android 보다 4~5배 느린 것은 interop 과
> 무관하다. Swift `[UInt8]` 의 경계 검사 인덱싱이 debug 빌드에서 느려서다.
> 같은 구현체를 양쪽(MC/Pigeon) 모두 호출하므로 **비교 자체는 유효하다.**

## 그래서 언제 의미가 있나

기능 #4 에서 얻은 법칙이 여기서도 유지된다.

```
절감 = 고정비 차이(Android 약 90µs, iOS 약 30µs)
     + 전송 바이트당 차이(약 1.6~2배 구간)

→ 전체에서 "경계를 넘는 시간"이 차지하는 비중이 클 때만 체감된다.
```

| 상황 | 효과 |
|---|---|
| 작은 데이터를 **자주** (초당 수천 회) | 크다 — 고정비가 누적된다 |
| 큰 데이터를 **가끔** | 중간 — 1.6~2배 |
| 큰 데이터 + 무거운 연산 | 작다 — 연산이 지배 |

## Background Isolate — 설정 차이가 분명하다

`@async` 를 쓰지 않아 동기 표면이 살아 있고, 그것을 `Isolate.run` 안에서
그대로 부를 수 있다.

```dart
Future<Uint8List> grayscaleInBackground(Uint8List rgba) {
  return Isolate.run<Uint8List>(() {
    // 핸들을 isolate 안에서 새로 얻는다. API 객체는 경계를 넘길 수 없다.
    final api = ImageProcessorApiForNativeInterop.getInstance()!;
    return api.grayscale(rgba);
  });
}
```

같은 일을 MethodChannel 로 하면 실패한다. 테스트로 확인했다.

```
[MethodChannel @ background isolate]
Bad state: The BackgroundIsolateBinaryMessenger.instance value is invalid
until BackgroundIsolateBinaryMessenger.ensureInitialized is executed.
```

MethodChannel 로 하려면 루트 isolate 에서 `RootIsolateToken` 을 받아 워커로
넘기고, 워커에서 `BackgroundIsolateBinaryMessenger.ensureInitialized(token)`
를 불러야 한다. Pigeon Native Interop 은 그 단계가 전부 없다.

공식 가이드 그대로다.

> "Host APIs can be called directly from worker isolates (e.g., via
> Isolate.run) without requiring BackgroundIsolateBinaryMessenger or engine
> tokens."

**무거운 네이티브 작업을 UI 밖으로 빼는 일이 훨씬 쉬워진다.** 성능 수치보다
이쪽이 더 실질적인 이득으로 보인다.

## Swift 시그니처가 다르다

```swift
// platform channel 기반 Pigeon 이었다면
func grayscale(rgba: FlutterStandardTypedData) throws -> FlutterStandardTypedData

// Native Interop (useFfi)
func grayscale(rgba: [UInt8]) throws -> [UInt8]
```

FFI 경로에서는 바이트 배열이 코덱을 거치지 않으므로 Flutter 타입이 끼어들지
않는다. 네이티브 구현이 Flutter 에 덜 의존하게 된다 — 테스트하기도 쉽다.

처음에 `FlutterStandardTypedData` 로 구현했다가 컴파일 에러로 알았다.

## 닭-달걀을 한 번 더 겪었다

API 에 `echoBytes` 를 추가하면서 순서를 다시 밟아야 했다.

```
1. 네이티브 구현에 echoBytes 추가  →  "overrides nothing" 컴파일 실패
2. dart run pigeon                 →  인터페이스에 echoBytes 생성
3. flutter build apk --release     →  컴파일 성공
4. dart run pigeon                 →  JNIgen 성공
```

**API 를 바꿀 때마다 이 4단계다.** 반복 작업이라 `tool/generate.sh` 로
묶어 두는 것이 사실상 필수다.

## 누적 상태

- 통합 테스트: 65개, 양 플랫폼 통과
- Pigeon 파일 3개 (`key_value_store`, `secure_storage`, `image_processor`)
