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
    PermissionsMethodChannel.register(flutterEngine, this)
    AccelerometerEventChannel.register(flutterEngine, applicationContext)
    ImageProcessorMethodChannel.register(flutterEngine)
    ConnectivityMethodChannel.register(flutterEngine, applicationContext)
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

    // 기능 #9 — Pigeon Native Interop, 대용량 바이트 전달
    ImageProcessorApiRegistrar().register(ImageProcessorImpl(), flutterEngine)

    // 기능 #10 — Pigeon Native Interop, 네이티브 → Dart 역방향 호출
    ConnectivityApiRegistrar().register(
      ConnectivityImpl(applicationContext, flutterEngine),
      flutterEngine,
    )
  }

  /**
   * 권한 요청 결과를 MethodChannel 구현으로 넘긴다.
   *
   * 이 재정의가 Bottom-up 과의 결정적 차이다. JNIgen 바인딩만으로는 이
   * 콜백을 받을 수 없어서, Dart 가 사용자의 응답을 알 수 없다.
   */
  override fun onRequestPermissionsResult(
    requestCode: Int,
    permissions: Array<out String>,
    grantResults: IntArray,
  ) {
    if (!PermissionsMethodChannel.onRequestPermissionsResult(requestCode, grantResults)) {
      super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
  }
}
