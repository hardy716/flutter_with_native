package com.example.flutter_with_native

import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 기기 정보 조회의 MethodChannel 구현.
 *
 * Dart가 보낸 메시지를 메서드 이름 문자열로 분기해 처리한다. 채널 이름과
 * 메서드 이름이 Dart 쪽과 문자열로만 묶여 있어서, 어느 한쪽을 고쳐도
 * 컴파일러가 알려주지 않는다.
 */
object DeviceInfoMethodChannel {
  private const val CHANNEL = "flutter_with_native/device_info"

  fun register(engine: FlutterEngine) {
    MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "getModel" -> result.success(Build.MODEL)
          "getOsVersion" -> result.success(Build.VERSION.RELEASE)
          else -> result.notImplemented()
        }
      }
  }
}
