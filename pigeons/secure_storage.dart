// 기능 #6 — 보안 저장소의 Pigeon 정의 (Top-down).
//
// 기능 #5 와 다른 점은 모든 메서드가 `@async` 라는 것이다.
//
// 암복호화는 밀리초 단위로 걸릴 수 있다. Pigeon Native Interop 의 동기
// 메서드는 호출한 isolate 를 그대로 막으므로, UI isolate 에서 부르면 프레임이
// 드랍된다. `@async` 를 붙이면 Kotlin `suspend` / Swift `async throws` 가
// 생성되고, 네이티브 구현이 백그라운드 디스패처로 넘길 수 있다.
//
// 공식 가이드:
//   "To run host operations on background threads, annotate the method with
//    @async in the Pigeon file and implement it using Swift async or Kotlin
//    suspend functions (with DispatchQueue.global or Dispatchers.IO)."
//
// 생성: dart run pigeon --input pigeons/secure_storage.dart

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    appDirectory: './',
    dartOut: 'lib/gen/pigeon/secure_storage.g.dart',
    dartOptions: DartOptions(),
    // ignore: lines_longer_than_80_chars
    kotlinOut: 'android/app/src/main/kotlin/com/example/flutter_with_native/SecureStorage.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'com.example.flutter_with_native',
      useJni: true,
      jniClassPaths: <String>['build/app/tmp/kotlin-classes/release'],
      // Swift 와 똑같은 제약이 Kotlin 에도 있다. 생성 파일마다 FlutterError
      // 클래스를 만들기 때문에, 같은 패키지에 Pigeon 파일이 둘 이상이면
      // "Redeclaration" 으로 컴파일이 깨진다. 공식 가이드는 Swift 쪽만
      // 언급하지만 Kotlin 도 동일하다.
      errorClassName: 'SecureStorageFlutterError',
    ),
    swiftOut: 'ios/Runner/SecureStorage.g.swift',
    swiftOptions: SwiftOptions(
      useFfi: true,
      ffiModuleName: 'Runner',
      // 같은 Swift 모듈에 FFI 파일이 둘 이상이면 에러 클래스 이름이 충돌한다.
      // 기능 #5 가 기본값 PigeonError 를 쓰므로 여기는 다른 이름을 준다.
      // 공식 가이드가 명시하는 제약이다.
      errorClassName: 'SecureStoragePigeonError',
    ),
  ),
)
@HostApi()
abstract class SecureStorageApi {
  /// 값을 암호화해 저장한다.
  @async
  void write(String key, String value);

  /// 값을 복호화해 읽는다. 없으면 null.
  @async
  String? read(String key);

  /// 키를 지운다. 없던 키면 false.
  @async
  bool delete(String key);

  /// 이 앱이 저장한 항목을 전부 지운다. 지운 개수를 돌려준다.
  @async
  int deleteAll();
}
