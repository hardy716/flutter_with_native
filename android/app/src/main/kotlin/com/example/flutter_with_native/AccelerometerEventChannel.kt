package com.example.flutter_with_native

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * 가속도계의 EventChannel 구현.
 *
 * Pigeon 에도 `@EventChannelApi` 가 있지만 Native Interop 과는 함께 쓸 수
 * 없다. 스트림이 필요하면 이 방식이거나 Bottom-up 바인딩이다.
 */
object AccelerometerEventChannel {
  private const val EVENTS = "flutter_with_native/accelerometer"
  private const val CONTROL = "flutter_with_native/accelerometer/control"

  fun register(engine: FlutterEngine, context: Context) {
    val manager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    val sensor: Sensor? = manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)

    MethodChannel(engine.dartExecutor.binaryMessenger, CONTROL)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "isAvailable" -> result.success(sensor != null)
          else -> result.notImplemented()
        }
      }

    EventChannel(engine.dartExecutor.binaryMessenger, EVENTS)
      .setStreamHandler(object : EventChannel.StreamHandler {
        private var listener: SensorEventListener? = null

        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
          if (sensor == null || events == null) {
            events?.endOfStream()
            return
          }
          val created = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
              events.success(listOf(event.values[0], event.values[1], event.values[2]))
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
          }
          listener = created
          manager.registerListener(created, sensor, SensorManager.SENSOR_DELAY_GAME)
        }

        override fun onCancel(arguments: Any?) {
          listener?.let { manager.unregisterListener(it) }
          listener = null
        }
      })
  }
}
