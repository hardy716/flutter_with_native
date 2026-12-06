package com.example.flutter_with_native

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * 연결 상태의 MethodChannel + EventChannel 구현 (비교용).
 *
 * Pigeon 구현과 같은 판정 로직을 쓴다. EventSink 로 밀어 넣는 것도 메인
 * 스레드에서 해야 하는 것은 같다.
 */
object ConnectivityMethodChannel {
  private const val CONTROL = "flutter_with_native/connectivity"
  private const val EVENTS = "flutter_with_native/connectivity/events"

  fun register(engine: FlutterEngine, context: Context) {
    val manager =
      context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
    val mainHandler = Handler(Looper.getMainLooper())

    MethodChannel(engine.dartExecutor.binaryMessenger, CONTROL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "current" -> result.success(rawOf(manager, manager.activeNetwork))
          else -> result.notImplemented()
        }
      }

    EventChannel(engine.dartExecutor.binaryMessenger, EVENTS)
      .setStreamHandler(object : EventChannel.StreamHandler {
        private var callback: ConnectivityManager.NetworkCallback? = null

        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
          if (events == null) return
          val created = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) =
              post(events, rawOf(manager, network))

            override fun onLost(network: Network) = post(events, 0)

            override fun onCapabilitiesChanged(
              network: Network,
              capabilities: NetworkCapabilities,
            ) = post(events, rawOf(capabilities))
          }
          callback = created
          manager.registerNetworkCallback(NetworkRequest.Builder().build(), created)
          post(events, rawOf(manager, manager.activeNetwork))
        }

        override fun onCancel(arguments: Any?) {
          callback?.let { manager.unregisterNetworkCallback(it) }
          callback = null
        }

        private fun post(events: EventChannel.EventSink, raw: Int) {
          mainHandler.post { events.success(raw) }
        }
      })
  }

  private fun rawOf(manager: ConnectivityManager, network: Network?): Int =
    if (network == null) 0 else rawOf(manager.getNetworkCapabilities(network))

  private fun rawOf(capabilities: NetworkCapabilities?): Int = when {
    capabilities == null -> 0
    capabilities.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> 1
    capabilities.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> 2
    capabilities.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> 3
    capabilities.hasTransport(NetworkCapabilities.TRANSPORT_VPN) -> 3
    else -> 0
  }
}
