import 'dart:async';

import '../../../gen/ios/apple_bindings.dart';
import '../sensor_stream.dart';

/// FFIgen 바인딩을 통한 iOS 구현 (Bottom-up).
///
/// Android 가 리스너 콜백 방식인 것과 달리 CoreMotion 은 **풀링도 지원한다**.
/// `startAccelerometerUpdates()` 로 수집을 켜고 `accelerometerData` 를 읽는
/// 구조다. 블록과 NSOperationQueue 를 다루지 않아도 되어 훨씬 간단하다.
///
/// 같은 "센서 스트림"인데 두 OS 의 API 모양이 전혀 달라서, Bottom-up 구현도
/// 구조가 다르다. Top-down 이라면 이 차이가 네이티브 구현체 안으로 숨겨졌을
/// 것이다 — 할 수만 있었다면.
class FfiGenSensorStream implements SensorStream {
  FfiGenSensorStream._(this._motion, this.isAvailable);

  factory FfiGenSensorStream.create() {
    final CMMotionManager motion = CMMotionManager();
    return FfiGenSensorStream._(motion, motion.isAccelerometerAvailable);
  }

  final CMMotionManager _motion;

  @override
  final bool isAvailable;

  @override
  String get label => 'FFIgen';

  @override
  Stream<AccelerometerSample> samples() {
    if (!isAvailable) {
      // iOS 시뮬레이터 경로.
      return const Stream<AccelerometerSample>.empty();
    }

    late final StreamController<AccelerometerSample> controller;
    Timer? poller;

    void start() {
      _motion.accelerometerUpdateInterval = 1.0 / 60.0;
      _motion.startAccelerometerUpdates();
      poller = Timer.periodic(const Duration(milliseconds: 16), (_) {
        final CMAccelerometerData? data = _motion.accelerometerData;
        if (data == null) {
          return;
        }
        final CMAcceleration a = data.acceleration;
        controller.add(AccelerometerSample(a.x, a.y, a.z));
      });
    }

    void stop() {
      poller?.cancel();
      poller = null;
      _motion.stopAccelerometerUpdates();
    }

    controller = StreamController<AccelerometerSample>(
      onListen: start,
      onCancel: stop,
    );
    return controller.stream;
  }
}
