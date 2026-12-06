import 'dart:io' show Platform;

import '../device_info.dart';
import 'ni_device_info_android.dart';
import 'ni_device_info_ios.dart';

/// 플랫폼에 맞는 Bottom-up 구현을 고른다.
///
/// **이 분기 자체가 Bottom-up 방식의 비용이다.** 생성된 바인딩이 네이티브
/// API의 모양을 그대로 따르기 때문에, `android.os.Build`와 `UIDevice`처럼
/// 애초에 다르게 생긴 두 API가 Dart까지 서로 다른 타입으로 올라온다.
///
/// Top-down(Pigeon Native Interop)에서는 Dart 계약이 하나이므로 이런 분기가
/// 생기지 않는다. 대신 Kotlin/Swift 구현체를 직접 작성해야 한다.
/// 어느 쪽이 나은지는 "그 기능이 OS에 이미 있는가"에 달려 있다.
SyncDeviceInfo createNativeInteropDeviceInfo() {
  if (Platform.isAndroid) {
    return const JniGenDeviceInfo();
  }
  if (Platform.isIOS) {
    return const FfiGenDeviceInfo();
  }
  throw UnsupportedError(
    '이 프로젝트는 Android와 iOS만 다룹니다 (현재: ${Platform.operatingSystem})',
  );
}
