package com.example.flutter_with_native

import android.content.Context
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * URL 열기의 MethodChannel 구현.
 *
 * 이 핸들러는 항상 플랫폼 스레드에서 호출된다. Flutter 엔진이 메시지를
 * 그 스레드로 디스패치하기 때문이다. 그래서 스레드를 신경 쓸 필요가 없다.
 */
object UrlLauncherMethodChannel {
  private const val CHANNEL = "flutter_with_native/url_launcher"

  fun register(engine: FlutterEngine, context: Context) {
    MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
      .setMethodCallHandler { call, result ->
        val url = call.argument<String>("url")
        if (url == null) {
          result.error("missing-url", "url 인자가 없습니다", null)
          return@setMethodCallHandler
        }
        when (call.method) {
          "canOpen" -> result.success(canOpen(context, url))
          "open" -> result.success(open(context, url))
          else -> result.notImplemented()
        }
      }
  }

  private fun viewIntent(url: String): Intent =
    Intent(Intent.ACTION_VIEW, Uri.parse(url))

  private fun canOpen(context: Context, url: String): Boolean =
    viewIntent(url).resolveActivity(context.packageManager) != null

  private fun open(context: Context, url: String): Boolean {
    val intent = viewIntent(url)
    if (intent.resolveActivity(context.packageManager) == null) {
      return false
    }
    // applicationContext 로 Activity 를 띄우려면 NEW_TASK 플래그가 필요하다.
    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    context.startActivity(intent)
    return true
  }
}
