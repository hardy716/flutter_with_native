package com.example.flutter_with_native

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

    // 기능 #1~#4 — MethodChannel 핸들러
    DeviceInfoMethodChannel.register(flutterEngine)
    PackageInfoMethodChannel.register(flutterEngine, applicationContext)
    AppPathsMethodChannel.register(flutterEngine, applicationContext)
    UrlLauncherMethodChannel.register(flutterEngine, applicationContext)
    KeyValueStoreMethodChannel.register(flutterEngine, applicationContext)

    // 기능 #5 — Pigeon Native Interop 호스트 구현 등록.
    //
    // Bottom-up 에는 이 단계가 없었다. 생성된 바인딩이 OS 가 이미 들고 있는
    // 객체를 가리켰기 때문이다. Top-down 은 내가 만든 구현체를 엔진에
    // 붙여 줘야 Dart 가 찾을 수 있다.
    KeyValueStoreApiRegistrar().register(
      KeyValueStoreImpl(applicationContext),
      flutterEngine,
    )

    // 기능 #6 — Pigeon Native Interop, @async (suspend) 구현
    SecureStorageApiRegistrar().register(
      SecureStorageImpl(applicationContext),
      flutterEngine,
    )
  }
}
