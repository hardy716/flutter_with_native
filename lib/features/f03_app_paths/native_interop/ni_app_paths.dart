import 'dart:io' show Platform;

import '../app_paths.dart';
import 'ni_app_paths_android.dart';
import 'ni_app_paths_ios.dart';

/// 플랫폼에 맞는 Bottom-up 구현을 고른다.
SyncAppPaths createNativeInteropAppPaths() {
  if (Platform.isAndroid) {
    return const JniGenAppPaths();
  }
  if (Platform.isIOS) {
    return const FfiGenAppPaths();
  }
  throw UnsupportedError(
    '이 프로젝트는 Android와 iOS만 다룹니다 (현재: ${Platform.operatingSystem})',
  );
}
