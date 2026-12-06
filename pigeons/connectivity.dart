// 기능 #10 — 연결 상태의 Pigeon 정의 (Top-down, 양방향).
//
// 지금까지의 Pigeon 기능(#5, #6, #9)은 전부 `@HostApi` 뿐이었다 —
// Dart 가 네이티브를 부르는 한 방향. 여기서는 `@FlutterApi` 로 **네이티브가
// Dart 를 부른다.**
//
// 이것이 기능 #8 의 결론을 보정한다. Pigeon Native Interop 은
// `@EventChannelApi` 를 지원하지 않지만, `@FlutterApi` 는 지원한다. 즉
// "네이티브에서 Dart 로 값을 밀어 넣는 것" 자체가 불가능한 것은 아니다.
// EventChannel 이라는 **특정 형태**가 안 될 뿐이다.
//
// 공식 가이드의 제약:
//   "Flutter APIs (Native → Dart): Synchronous callbacks into Dart are
//    isolate-local and must be invoked from the isolate that registered them."
//
// 네트워크 콜백은 백그라운드 스레드에서 온다. 그래서 네이티브 구현이
// 메인 스레드로 넘긴 뒤에 Dart 를 불러야 한다.
//
// 생성: dart run pigeon --input pigeons/connectivity.dart

import 'package:pigeon/pigeon.dart';

/// 네트워크 연결 종류.
enum NetworkStatus {
  none,
  wifi,
  cellular,
  other,
}

@ConfigurePigeon(
  PigeonOptions(
    appDirectory: './',
    dartOut: 'lib/gen/pigeon/connectivity.g.dart',
    dartOptions: DartOptions(),
    // ignore: lines_longer_than_80_chars
    kotlinOut: 'android/app/src/main/kotlin/com/example/flutter_with_native/Connectivity.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'com.example.flutter_with_native',
      useJni: true,
      jniClassPaths: <String>['build/app/tmp/kotlin-classes/release'],
      errorClassName: 'ConnectivityFlutterError',
    ),
    swiftOut: 'ios/Runner/Connectivity.g.swift',
    swiftOptions: SwiftOptions(
      useFfi: true,
      ffiModuleName: 'Runner',
      errorClassName: 'ConnectivityPigeonError',
    ),
  ),
)
@HostApi()
abstract class ConnectivityApi {
  /// 지금 연결 상태를 한 번 읽는다.
  NetworkStatus current();

  /// 감시를 시작한다. 시작 직후 현재 상태로 한 번 콜백이 온다.
  void startMonitoring();

  /// 감시를 멈춘다.
  void stopMonitoring();
}

/// 네이티브가 Dart 를 부르는 쪽.
@FlutterApi()
abstract class ConnectivityEvents {
  /// 연결 상태가 바뀌었다.
  ///
  /// `@async` 를 붙여 봤지만 Android 의 동작은 달라지지 않았다. Pigeon 이
  /// 생성하는 JNI 브릿지는 `onStatusChanged$async` 를 켜지 않아서
  /// (`[if ($impl.onStatusChanged$async) r'onStatusChanged(J)V']` 가 항상
  /// 거짓), 어느 쪽이든 동기 콜백이 된다. 자세한 내용은
  /// docs/findings/f10-connectivity.md 참조.
  void onStatusChanged(NetworkStatus status);
}
