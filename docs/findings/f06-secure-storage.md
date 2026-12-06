# 기능 #6 — 보안 저장소 (Top-down + `@async`)

측정일: 2026-12-06 · Flutter 3.50.1 / Dart 3.14.0 / pigeon 30.0.4

대응 패키지: `flutter_secure_storage` (월 6.9M 다운로드, 5위)

## 구현한 것

같은 Dart 계약 뒤에 **완전히 다른 네이티브 구조**를 넣었다.

| | Android | iOS |
|---|---|---|
| 보관 | Android Keystore 의 AES-256-GCM 키 | Keychain (`kSecClassGenericPassword`) |
| 암복호화 | 앱이 직접 (`Cipher`) | Keychain 이 대신 |
| 저장 위치 | SharedPreferences 에 iv+ciphertext(Base64) | Keychain 항목 |
| 접근 제어 | Keystore 가 키를 프로세스 밖에 둠 | `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` |

Android 는 암복호화를 직접 하고, iOS 는 Keychain 에 위임한다. Dart 코드는
한 벌이다 — Top-down 이 가리는 차이가 기능 #5 보다 훨씬 크다.

## 검증 결과

`integration_test/f06_secure_storage_test.dart`, 양 플랫폼 9개 테스트 통과.
전체 스위트 40개, 양 플랫폼 모두 통과.

유니코드와 4KB 문자열 왕복, 덮어쓰기, 300회 반복 암복호화를 포함한다.

## `@async` 가 바꾸는 것

### 생성되는 네이티브 시그니처

```kotlin
// Kotlin
interface SecureStorageApi {
  suspend fun write(key: String, value: String)
  suspend fun read(key: String): String?
  suspend fun delete(key: String): Boolean
  suspend fun deleteAll(): Long
}
```

```swift
// Swift
protocol SecureStorageApi: AnyObject {
  func write(key: String, value: String) async throws
  func read(key: String) async throws -> String?
  func delete(key: String) async throws -> Bool
  func deleteAll() async throws -> Int64
}
```

덕분에 구현이 작업을 백그라운드로 넘길 수 있다.

```kotlin
override suspend fun write(key: String, value: String) = withContext(Dispatchers.IO) { ... }
```

```swift
// withCheckedThrowingContinuation + DispatchQueue.global(qos: .userInitiated)
```

### 동기 표면이 사라진다

이것이 기능 #5 와의 가장 큰 차이다.

```dart
// #5 — @async 없음. 동기 표면이 존재한다.
abstract class KeyValueStoreApiForNativeInterop {
  String? getString(String key);   // 동기
}

// #6 — @async. ForNativeInterop 도 Future 를 돌려준다.
abstract class SecureStorageApiForNativeInterop {
  Future<String?> read(String key);   // Future
}
```

**`@async` 는 동기 호출이라는 선택지를 없앤다.** 당연하지만 미리 알고
설계해야 한다. "Direct Native Interop 은 동기 호출이 된다"는 설명은
`@async` 를 쓰지 않는 메서드에만 해당한다.

바꿔 말하면 Pigeon Native Interop 에서 선택지는 둘이다.

| | 동기 | 백그라운드 실행 |
|---|---|---|
| `@async` 없음 | 가능 | 불가 (호출 isolate 를 막음) |
| `@async` | 불가 | 가능 |

무거운 네이티브 작업은 후자여야 한다. 테스트로도 확인했다 — 50회 write 가
진행되는 동안 Dart 이벤트 루프가 계속 돌았다.

## 호출 지연 — 300회

| 플랫폼 | 동작 | p50 | p95 | p99 |
|---|---|---|---|---|
| Android | read | 1583µs | 2030µs | 2370µs |
| Android | write | 1878µs | 2853µs | 3291µs |
| iOS | read | 244µs | 286µs | 335µs |
| iOS | write | 787µs | 1400µs | 3210µs |

**이 수치는 경계 비용 비교가 아니다.** 암복호화와 Keychain 접근 비용이
대부분이다. 기능 #4 에서 확인한 법칙(경계 비용 약 90µs)에 비추면, 여기서
전송 방식을 바꿔 아낄 수 있는 몫은 전체의 5% 미만이다.

Android 가 iOS 보다 느린 것은 Keystore 를 거친 AES-GCM 연산을 앱이 직접
수행하기 때문으로 보인다. iOS 는 Keychain 데몬에 위임한다.

## 실제로 겪은 함정

### 1. Kotlin 에도 `errorClassName` 충돌이 있다

두 번째 Pigeon 파일을 추가하자 컴파일이 깨졌다.

```
e: KeyValueStore.g.kt:44:7 Redeclaration:
e: SecureStorage.g.kt:50:7 Redeclaration:
```

Pigeon 은 파일마다 `FlutterError` 클래스를 만든다. 같은 Kotlin 패키지에
Pigeon 파일이 둘 이상이면 중복 선언이 된다.

```dart
kotlinOptions: KotlinOptions(
  errorClassName: 'SecureStorageFlutterError',
)
```

**공식 가이드는 Swift 쪽(`SwiftOptions.errorClassName`)만 언급하지만 Kotlin
도 동일하다.** Swift 쪽은 미리 설정해 두어 문제가 없었고, Kotlin 쪽에서
처음 터졌다.

### 2. `@async` 는 Objective-C 브릿지 `.m` 을 만든다

iOS 테스트가 전부 이렇게 실패했다.

```
Invalid argument(s): Couldn't resolve native function
'_1botrkl_wrapListenerBlock_xtuoz7' in
'package:flutter_with_native/gen/pigeon/secure_storage.g.ffi.dart'
```

`@async` 는 완료를 Dart 로 돌려주기 위해 Objective-C 블록 트램폴린을 쓴다.
그 구현이 `ios/Runner_objc_gen/SecureStorage.g.m` 에 생성되는데, Xcode
프로젝트에 등록하지 않아 컴파일되지 않았다.

공식 가이드 4단계가 정확히 이것을 설명한다.

> `.m` (Bridging Implementation): Generated when the schema contains
> callbacks, closures, Flutter APIs, or Objective-C blocks requiring
> trampoline implementations.

기능 #5 는 동기 `@HostApi()` 뿐이라 `.h` 만 생성됐고 등록이 필요 없었다.
**`@async` 를 쓰는 순간 조건이 바뀐다.**

`tool/add_ios_source.py` 가 `ios/Runner/` 바깥 경로도 받도록 확장했다.

```bash
python3 tool/add_ios_source.py ../Runner_objc_gen/SecureStorage.g.m
```

CocoaPods 로 플러그인을 만드는 경우라면 `.podspec` 의
`s.source_files = 'Sources/**/*.{swift,m,h}'` 로 해결된다. 우리처럼 앱
타깃에 직접 구현할 때는 수동 등록이 필요하다.

### 3. `.o` 파일이 또 생긴다

`SecureStorage.g.o` (334KB). 기능 #5 때와 같다. `.gitignore` 와
`tool/generate.sh` 가 지운다. `.m` 은 지우면 안 된다 — 빌드에 필요하다.

## 이번 기능의 결론

`@async` 는 단순한 어노테이션이 아니라 **생성물의 구조를 바꾼다.**

| | `@async` 없음 (#5) | `@async` (#6) |
|---|---|---|
| Kotlin | `fun` | `suspend fun` |
| Swift | `func ... throws` | `func ... async throws` |
| Dart 동기 표면 | 있음 | **없음** |
| iOS `.m` 브릿지 | 생성 안 됨 | **생성됨 — 빌드 등록 필수** |

무거운 작업에는 `@async` 가 맞다. 가벼운 조회라면 `@async` 없이 동기 표면을
쓰는 편이 낫고 빌드 설정도 단순해진다.

## 누적 상태

- 통합 테스트: 40개, 양 플랫폼 통과
- Pigeon 파일 2개 (`key_value_store`, `secure_storage`)
