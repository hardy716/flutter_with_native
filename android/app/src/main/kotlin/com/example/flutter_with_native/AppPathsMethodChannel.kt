package com.example.flutter_with_native

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 디렉터리 경로 조회의 MethodChannel 구현.
 *
 * Kotlin 쪽에서는 File 객체의 생명주기를 신경 쓸 일이 없다. JVM GC가
 * 알아서 처리한다. Bottom-up 구현에서는 같은 File 객체가 JNI global
 * reference 로 넘어오므로 직접 해제해야 한다.
 */
object AppPathsMethodChannel {
  private const val CHANNEL = "flutter_with_native/app_paths"

  fun register(engine: FlutterEngine, context: Context) {
    MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "read" -> result.success(read(context))
          else -> result.notImplemented()
        }
      }
  }

  private fun read(context: Context): Map<String, String> = mapOf(
    "temporary" to context.cacheDir.absolutePath,
    "appSupport" to context.filesDir.absolutePath,
    "documents" to context.dataDir.absolutePath,
  )
}
