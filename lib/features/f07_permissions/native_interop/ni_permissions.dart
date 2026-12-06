import 'dart:io' show Platform;

import '../permissions.dart';
import 'ni_permissions_android.dart';
import 'ni_permissions_ios.dart';

/// 플랫폼에 맞는 Bottom-up 구현을 고른다.
CameraPermission createNativeInteropCameraPermission() {
  if (Platform.isAndroid) {
    return const JniGenCameraPermission();
  }
  if (Platform.isIOS) {
    return const FfiGenCameraPermission();
  }
  throw UnsupportedError(
    '이 프로젝트는 Android와 iOS만 다룹니다 (현재: ${Platform.operatingSystem})',
  );
}
