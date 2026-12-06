import 'dart:io' show Platform;

import '../sensor_stream.dart';
import 'ni_sensor_stream_android.dart';
import 'ni_sensor_stream_ios.dart';

/// 플랫폼에 맞는 Bottom-up 구현을 고른다.
SensorStream createNativeInteropSensorStream() {
  if (Platform.isAndroid) {
    return JniGenSensorStream.create();
  }
  if (Platform.isIOS) {
    return FfiGenSensorStream.create();
  }
  throw UnsupportedError(
    '이 프로젝트는 Android와 iOS만 다룹니다 (현재: ${Platform.operatingSystem})',
  );
}
