package com.example.flutter_with_native

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 이미지 처리의 MethodChannel 구현 (비교용).
 *
 * Pigeon 구현과 **같은 ImageProcessorImpl 을 호출한다.** 연산이 아니라
 * 경계를 넘는 비용만 비교하기 위해서다.
 *
 * StandardMessageCodec 은 ByteArray 를 typed data 블록으로 다루므로 JSON
 * 같은 직렬화보다는 낫다. 그래도 메시지로 감싸 엔진 큐를 거치는 것은 같다.
 */
object ImageProcessorMethodChannel {
  private const val CHANNEL = "flutter_with_native/image_processor"
  private val impl = ImageProcessorImpl()

  fun register(engine: FlutterEngine) {
    MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
      .setMethodCallHandler { call, result ->
        val rgba = call.argument<ByteArray>("rgba")
        if (rgba == null) {
          result.error("bad-args", "rgba 가 필요합니다", null)
          return@setMethodCallHandler
        }
        when (call.method) {
          "grayscale" -> result.success(impl.grayscale(rgba))
          "echoBytes" -> result.success(impl.echoBytes(rgba))
          "averageLuminance" -> result.success(impl.averageLuminance(rgba))
          else -> result.notImplemented()
        }
      }
  }
}
