package com.example.flutter_with_native

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import io.flutter.embedding.engine.FlutterEngine
import android.os.Handler
import android.os.Looper

/**
 * Pigeon Native Interop 의 Android 구현체 — 연결 상태.
 *
 * 지금까지의 Pigeon 기능과 달리 **네이티브가 Dart 를 부른다**(`@FlutterApi`).
 *
 * `onStatusChanged` 에 `@async` 를 붙인 이유가 여기 있다. 붙이지 않으면
 * 생성되는 JNI 콜백이 **동기**가 되는데, 동기 JNI→Dart 호출은 Dart isolate 가
 * 네이티브 호출을 기다리는 동안(재진입)에만 전달된다. Dart 가 유휴 상태일 때
 * 부르면 호출은 정상 반환되지만 **Dart 는 아무것도 받지 못한다 — 에러도
 * 없다.** 네트워크 콜백은 당연히 유휴 중에 오므로 그대로는 쓸 수 없다.
 *
 * `@async` 를 붙이면 Kotlin 쪽이 `suspend fun` 이 되고, 내부적으로 포트를
 * 거쳐 Dart 의 이벤트 루프로 전달된다.
 */
class ConnectivityImpl(
  context: Context,
  private val engine: FlutterEngine,
) : ConnectivityApi {

  private val manager =
    context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
  private val mainHandler = Handler(Looper.getMainLooper())
  private var callback: ConnectivityManager.NetworkCallback? = null

  override fun current(): NetworkStatus = statusOf(manager.activeNetwork)

  override fun startMonitoring() {
    if (callback != null) {
      return
    }
    val created = object : ConnectivityManager.NetworkCallback() {
      override fun onAvailable(network: Network) = emit(statusOf(network))
      override fun onLost(network: Network) = emit(NetworkStatus.NONE)
      override fun onCapabilitiesChanged(
        network: Network,
        capabilities: NetworkCapabilities,
      ) = emit(statusOf(capabilities))
    }
    callback = created
    manager.registerNetworkCallback(NetworkRequest.Builder().build(), created)

    // 시작 직후 현재 상태를 한 번 보낸다.
    //
    // **이 호출만 Android 에서 Dart 에 도달한다.** startMonitoring 은
    // @HostApi 이므로 Dart isolate 가 이 네이티브 호출을 기다리는 중이고,
    // 그 상태에서의 JNI→Dart 호출은 재진입이라 전달된다.
    //
    // 아래 NetworkCallback 에서 오는 emit 은 Dart 가 유휴 상태일 때
    // 발생하므로 Android 에서는 조용히 사라진다. iOS 는 전달된다.
    emitReentrant(current())
  }

  override fun stopMonitoring() {
    callback?.let { manager.unregisterNetworkCallback(it) }
    callback = null
  }

  /**
   * 호출 스레드에서 바로 Dart 를 부른다.
   *
   * @HostApi 실행 중에만 유효하다. Dart isolate 가 네이티브 호출을 기다리는
   * 동안의 재진입 호출이기 때문이다.
   */
  private fun emitReentrant(status: NetworkStatus) {
    ConnectivityEventsRegistrar().getInstance(engine)?.onStatusChanged(status)
  }

  /**
   * 플랫폼 메인 스레드로 넘겨 Dart 를 부른다.
   *
   * 통합 테스트 안에서는 이 경로의 이벤트가 관측되지 않을 수 있다. 유휴 중
   * 도착하는 콜백이 테스트 zone 바깥으로 들어와, 스트림으로 넘긴 값이
   * 테스트의 await 중 배수되지 않기 때문이다. 앱으로 실행하면 정상 전달된다.
   */
  private fun emit(status: NetworkStatus) {
    mainHandler.post {
      ConnectivityEventsRegistrar().getInstance(engine)?.onStatusChanged(status)
    }
  }

  private fun statusOf(network: Network?): NetworkStatus {
    if (network == null) {
      return NetworkStatus.NONE
    }
    return statusOf(manager.getNetworkCapabilities(network))
  }

  private fun statusOf(capabilities: NetworkCapabilities?): NetworkStatus = when {
    capabilities == null -> NetworkStatus.NONE
    capabilities.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> NetworkStatus.WIFI
    capabilities.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> NetworkStatus.CELLULAR
    capabilities.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> NetworkStatus.OTHER
    capabilities.hasTransport(NetworkCapabilities.TRANSPORT_VPN) -> NetworkStatus.OTHER
    else -> NetworkStatus.NONE
  }
}
