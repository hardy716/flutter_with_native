import 'dart:async';

import 'package:jni/jni.dart';
import 'package:jni_flutter/jni_flutter.dart';

import '../../../gen/android/android/content/Context.dart';
import '../../../gen/android/android/hardware/Sensor.dart';
import '../../../gen/android/android/hardware/SensorEvent.dart';
import '../../../gen/android/android/hardware/SensorEventListener.dart';
import '../../../gen/android/android/hardware/SensorManager.dart';
import '../sensor_stream.dart';

/// JNIgen 바인딩을 통한 Android 구현 (Bottom-up).
///
/// **기능 #7 과 결정적으로 다른 점**: 여기서는 콜백 객체를 내가 만들어
/// 넘긴다. JNIgen 의 `SensorEventListener.implement()` 가 Java 인터페이스의
/// Dart 구현체를 만들어 준다. 그래서 Kotlin 코드 없이 콜백을 받는다.
///
/// 권한 요청에서는 결과가 Activity 로 갔다. 프레임워크가 소유한 객체라
/// 가로챌 수 없었다. 리스너는 내가 소유하므로 가능하다.
///
/// 공식 문서 경고: Java 에서 온 Dart 콜백은 **그 콜백을 만든 isolate 에서**
/// 실행된다. Java 스레드가 Dart 스레드를 기다리는 구조가 되면 교착이 생길
/// 수 있다.
class JniGenSensorStream implements SensorStream {
  JniGenSensorStream._(this._manager, this._sensor);

  factory JniGenSensorStream.create() {
    final Context context =
        androidApplicationContext.as(Context.type, releaseOriginal: true);
    final JString serviceName = Context.SENSOR_SERVICE!;
    final JObject? service = context.getSystemService$1(serviceName);
    serviceName.release();
    context.release();

    if (service == null) {
      return JniGenSensorStream._(null, null);
    }
    final SensorManager manager =
        service.as(SensorManager.type, releaseOriginal: true);
    final Sensor? sensor = manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER);
    return JniGenSensorStream._(manager, sensor);
  }

  final SensorManager? _manager;
  final Sensor? _sensor;

  @override
  String get label => 'JNIgen';

  @override
  bool get isAvailable => _manager != null && _sensor != null;

  @override
  Stream<AccelerometerSample> samples() {
    final SensorManager? manager = _manager;
    final Sensor? sensor = _sensor;
    if (manager == null || sensor == null) {
      return const Stream<AccelerometerSample>.empty();
    }

    late final StreamController<AccelerometerSample> controller;
    SensorEventListener? listener;

    void start() {
      // Java 인터페이스를 Dart 로 구현한다. 이것이 Bottom-up 으로 콜백을
      // 받는 유일한 경로다.
      listener = SensorEventListener.implement(
        $SensorEventListener(
          // `$async: true` 가 핵심이다.
          //
          // 기본값(false)은 Java 스레드에서 Dart 함수를 **동기로** 부른다.
          // 센서 이벤트는 SensorManager 가 소유한 백그라운드 스레드에서
          // 오므로, 그 스레드는 우리 isolate 에 동기로 진입할 수 없다.
          // 콜백이 그냥 오지 않고 스트림이 조용히 비어 있게 된다.
          //
          // true 로 두면 JNIgen 이 RawReceivePort 를 거쳐 isolate 의
          // 이벤트 루프로 넘긴다. 스레드 경계를 넘을 수 있다.
          onSensorChanged$async: true,
          onSensorChanged: (SensorEvent? event) {
            if (event == null) {
              return;
            }
            final JFloatArray? values = event.values;
            if (values == null || values.length < 3) {
              values?.release();
              return;
            }
            // JFloatArray 에서 Dart double 로 복사한다. 직접 호출이라고
            // 해서 zero-copy 가 되는 것은 아니다.
            controller.add(
              AccelerometerSample(values[0], values[1], values[2]),
            );
            values.release();
            // event 자체는 해제하지 않는다. 비동기 콜백의 인자는 JNIgen 이
            // 호출 후 정리한다($i.args?.release()). 여기서 또 해제하면
            // DoubleReleaseError 가 난다.
          },
          onAccuracyChanged$async: true,
          onAccuracyChanged: (Sensor? sensor, int accuracy) {},
        ),
      );
      manager.registerListener(
        listener,
        sensor,
        SensorManager.SENSOR_DELAY_GAME,
      );
    }

    void stop() {
      final SensorEventListener? current = listener;
      if (current != null) {
        manager.unregisterListener(current);
        current.release();
        listener = null;
      }
    }

    controller = StreamController<AccelerometerSample>(
      onListen: start,
      onCancel: stop,
    );
    return controller.stream;
  }
}
