import 'package:flutter/services.dart';

import '../permissions.dart';

/// MethodChannel 기반 구현.
///
/// **양 플랫폼 모두 요청 결과를 받는다.** Android 쪽은 `MainActivity` 가
/// `onRequestPermissionsResult` 를 재정의해 핸들러로 넘겨 주기 때문이다.
/// 그 Kotlin 코드가 Bottom-up 에는 없다.
class MethodChannelCameraPermission implements CameraPermission {
  const MethodChannelCameraPermission();

  static const MethodChannel _channel = MethodChannel(
    'flutter_with_native/permissions',
  );

  @override
  String get label => 'MethodChannel';

  @override
  bool get canObserveRequestResult => true;

  @override
  Future<PermissionStatus> check() async =>
      _parse(await _channel.invokeMethod<String>('check'));

  @override
  Future<PermissionStatus?> request() async =>
      _parse(await _channel.invokeMethod<String>('request'));

  static PermissionStatus _parse(String? raw) => switch (raw) {
        'granted' => PermissionStatus.granted,
        'notDetermined' => PermissionStatus.notDetermined,
        _ => PermissionStatus.denied,
      };
}
