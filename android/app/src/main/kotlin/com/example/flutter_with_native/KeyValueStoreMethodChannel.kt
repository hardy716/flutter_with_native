package com.example.flutter_with_native

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 키-값 저장소의 MethodChannel 구현 (비교용).
 *
 * Pigeon 구현과 **같은 SharedPreferences 를 쓴다**. 그래야 두 방식이 같은
 * 데이터를 보는지 검증할 수 있다.
 *
 * 이 파일과 KeyValueStore.g.kt(생성물) 를 나란히 두고 보면 Pigeon 이 무엇을
 * 대신 해주는지 분명해진다. 여기서는 메서드 이름 문자열 분기, 인자 추출,
 * null 검사, 타입 캐스팅을 전부 손으로 쓴다.
 */
object KeyValueStoreMethodChannel {
  private const val CHANNEL = "flutter_with_native/key_value_store"

  fun register(engine: FlutterEngine, context: Context) {
    val prefs = context.getSharedPreferences(
      KeyValueStoreImpl.STORE_NAME,
      Context.MODE_PRIVATE,
    )

    MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "setString" -> {
            val key = call.argument<String>("key")
            val value = call.argument<String>("value")
            if (key == null || value == null) {
              result.error("bad-args", "key 와 value 가 필요합니다", null)
            } else {
              prefs.edit().putString(key, value).apply()
              result.success(null)
            }
          }
          "getString" -> {
            val key = call.argument<String>("key")
            if (key == null) {
              result.error("bad-args", "key 가 필요합니다", null)
            } else {
              result.success(prefs.getString(key, null))
            }
          }
          "remove" -> {
            val key = call.argument<String>("key")
            if (key == null) {
              result.error("bad-args", "key 가 필요합니다", null)
            } else if (!prefs.contains(key)) {
              result.success(false)
            } else {
              prefs.edit().remove(key).apply()
              result.success(true)
            }
          }
          "keys" -> result.success(prefs.all.keys.toList())
          "clear" -> {
            val count = prefs.all.size.toLong()
            prefs.edit().clear().apply()
            result.success(count)
          }
          else -> result.notImplemented()
        }
      }
  }
}
