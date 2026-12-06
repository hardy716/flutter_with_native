import 'dart:async';

import 'package:flutter/services.dart';

import '../sensor_stream.dart';

/// EventChannel 기반 구현.
///
/// MethodChannel 과 짝을 이루는 스트림 전용 채널이다. 네이티브가
/// `EventSink` 로 값을 밀어 넣고 Dart 가 `Stream` 으로 받는다.
///
/// Pigeon 에도 이에 대응하는 `@EventChannelApi` 가 있지만 Native Interop
/// (`useJni`/`useFfi`)과는 함께 쓸 수 없다.
class EventChannelSensorStream implements SensorStream {
  EventChannelSensorStream({required this.isAvailable});

  static const EventChannel _events = EventChannel(
    'flutter_with_native/accelerometer',
  );
  static const MethodChannel _control = MethodChannel(
    'flutter_with_native/accelerometer/control',
  );

  @override
  final bool isAvailable;

  @override
  String get label => 'EventChannel';

  /// 네이티브에 가속도계가 있는지 물어본다.
  static Future<bool> probeAvailability() async =>
      await _control.invokeMethod<bool>('isAvailable') ?? false;

  @override
  Stream<AccelerometerSample> samples() {
    return _events.receiveBroadcastStream().map((Object? event) {
      final List<Object?> values = (event! as List<Object?>);
      return AccelerometerSample(
        (values[0]! as num).toDouble(),
        (values[1]! as num).toDouble(),
        (values[2]! as num).toDouble(),
      );
    });
  }
}
