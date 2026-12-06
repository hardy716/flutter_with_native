package com.example.flutter_with_native

import android.content.Context
import android.content.pm.PackageManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 앱/패키지 정보 조회의 MethodChannel 구현.
 *
 * 기능 #1과 달리 Context가 필요하다. MethodChannel 방식에서는 이게 거저
 * 주어진다 — 핸들러가 Activity 안에서 등록되므로 Context를 그냥 넘기면 된다.
 * Bottom-up 방식에서는 Dart 쪽에서 Context를 직접 구해야 한다.
 */
object PackageInfoMethodChannel {
  private const val CHANNEL = "flutter_with_native/package_info"

  fun register(engine: FlutterEngine, context: Context) {
    MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "read" -> result.success(read(context))
          else -> result.notImplemented()
        }
      }
  }

  private fun read(context: Context): Map<String, String> {
    val pm: PackageManager = context.packageManager
    val packageName = context.packageName
    val info = pm.getPackageInfo(packageName, 0)

    // 반환 타입이 Map<String, String> 일 뿐, Dart 쪽과 키 이름을 묶어주는
    // 타입은 없다. 여기서 "version" 을 "versionName" 으로 바꿔도 컴파일은
    // 통과하고 런타임에 Dart 가 null 을 받는다.
    return mapOf(
      "appName" to context.applicationInfo.loadLabel(pm).toString(),
      "packageName" to packageName,
      "version" to (info.versionName ?: ""),
      "buildNumber" to info.longVersionCode.toString(),
    )
  }
}
