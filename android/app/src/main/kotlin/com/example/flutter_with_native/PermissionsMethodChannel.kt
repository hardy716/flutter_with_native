package com.example.flutter_with_native

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 권한 조회/요청의 MethodChannel 구현.
 *
 * **Bottom-up 이 못 하는 일을 여기서는 한다.** 권한 요청 결과는
 * `Activity.onRequestPermissionsResult` 로 돌아오는데, MainActivity 가 그것을
 * 재정의해 이 객체로 넘겨준다. 그래서 Dart 가 사용자의 응답을 받을 수 있다.
 *
 * JNIgen 바인딩으로는 이 콜백을 가로챌 수 없다. Activity 를 상속하거나
 * Flutter 플러그인의 RequestPermissionsResultListener 를 등록해야 하는데,
 * 둘 다 Kotlin 코드다.
 */
object PermissionsMethodChannel {
  private const val CHANNEL = "flutter_with_native/permissions"
  private const val REQUEST_CODE = 7001

  private var channel: MethodChannel? = null
  private var pending: MethodChannel.Result? = null

  fun register(engine: FlutterEngine, activity: Activity) {
    channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).apply {
      setMethodCallHandler { call, result ->
        when (call.method) {
          "check" -> result.success(statusName(activity))
          "request" -> request(activity, result)
          else -> result.notImplemented()
        }
      }
    }
  }

  private fun statusName(activity: Activity): String =
    if (ContextCompat.checkSelfPermission(activity, Manifest.permission.CAMERA)
      == PackageManager.PERMISSION_GRANTED
    ) {
      "granted"
    } else {
      "denied"
    }

  private fun request(activity: Activity, result: MethodChannel.Result) {
    if (statusName(activity) == "granted") {
      result.success("granted")
      return
    }
    if (pending != null) {
      result.error("in-progress", "이미 요청이 진행 중입니다", null)
      return
    }
    pending = result
    ActivityCompat.requestPermissions(
      activity,
      arrayOf(Manifest.permission.CAMERA),
      REQUEST_CODE,
    )
  }

  /** MainActivity.onRequestPermissionsResult 가 호출한다. */
  fun onRequestPermissionsResult(
    requestCode: Int,
    grantResults: IntArray,
  ): Boolean {
    if (requestCode != REQUEST_CODE) {
      return false
    }
    val result = pending ?: return false
    pending = null
    val granted = grantResults.isNotEmpty() &&
      grantResults[0] == PackageManager.PERMISSION_GRANTED
    result.success(if (granted) "granted" else "denied")
    return true
  }
}
