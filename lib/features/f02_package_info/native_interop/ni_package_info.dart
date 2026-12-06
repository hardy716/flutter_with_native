import 'dart:io' show Platform;

import '../package_info.dart';
import 'ni_package_info_android.dart';
import 'ni_package_info_ios.dart';

/// 플랫폼에 맞는 Bottom-up 구현을 고른다.
///
/// 기능 #1과 같은 분기지만, 이번에는 두 플랫폼의 코드 모양 차이가 훨씬
/// 크다. Android는 Context를 구해 PackageManager를 거쳐야 하고 JNI 참조를
/// 여섯 개 해제해야 한다. iOS는 `NSBundle.getMainBundle()` 한 줄로 끝난다.
SyncAppPackageInfo createNativeInteropPackageInfo() {
  if (Platform.isAndroid) {
    return const JniGenPackageInfo();
  }
  if (Platform.isIOS) {
    return const FfiGenPackageInfo();
  }
  throw UnsupportedError(
    '이 프로젝트는 Android와 iOS만 다룹니다 (현재: ${Platform.operatingSystem})',
  );
}
