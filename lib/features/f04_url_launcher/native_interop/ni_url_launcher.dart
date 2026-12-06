import 'dart:io' show Platform;

import '../url_launcher.dart';
import 'ni_url_launcher_android.dart';
import 'ni_url_launcher_ios.dart';

/// 플랫폼에 맞는 Bottom-up 구현을 고른다.
SyncUrlLauncher createNativeInteropUrlLauncher() {
  if (Platform.isAndroid) {
    return const JniGenUrlLauncher();
  }
  if (Platform.isIOS) {
    return const FfiGenUrlLauncher();
  }
  throw UnsupportedError(
    '이 프로젝트는 Android와 iOS만 다룹니다 (현재: ${Platform.operatingSystem})',
  );
}
