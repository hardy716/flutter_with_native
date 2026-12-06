import 'package:flutter/services.dart';

import '../device_info.dart';

/// MethodChannel 기반 구현.
///
/// 호출 하나하나가 메시지로 직렬화되어 Flutter 엔진의 binary messenger를
/// 거쳐 네이티브로 전달되고, 응답도 같은 경로로 돌아온다. 그래서 반환 타입이
/// 항상 `Future`이며, 채널 이름과 메서드 이름을 문자열로 맞춰야 한다.
/// 이 문자열이 틀려도 컴파일은 통과하고 런타임에야 실패한다.
class MethodChannelDeviceInfo implements DeviceInfo {
  const MethodChannelDeviceInfo();

  static const MethodChannel _channel = MethodChannel(
    'flutter_with_native/device_info',
  );

  @override
  String get label => 'MethodChannel';

  @override
  Future<String> getModel() async {
    final String? model = await _channel.invokeMethod<String>('getModel');
    if (model == null) {
      throw StateError('getModel이 null을 반환했습니다');
    }
    return model;
  }

  @override
  Future<String> getOsVersion() async {
    final String? version = await _channel.invokeMethod<String>('getOsVersion');
    if (version == null) {
      throw StateError('getOsVersion이 null을 반환했습니다');
    }
    return version;
  }
}
