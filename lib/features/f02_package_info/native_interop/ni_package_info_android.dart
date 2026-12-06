import 'package:jni/jni.dart';
import 'package:jni_flutter/jni_flutter.dart';

import '../../../gen/android/android/content/Context.dart';
import '../../../gen/android/android/content/pm/ApplicationInfo.dart';
import '../../../gen/android/android/content/pm/PackageInfo.dart';
import '../../../gen/android/android/content/pm/PackageManager.dart';
import '../../../gen/android/java/lang/CharSequence.dart';
import '../package_info.dart';

/// JNIgen 바인딩을 통한 Android 구현 (Bottom-up).
///
/// 기능 #1과 결정적으로 다른 점은 **Context가 필요하다**는 것이다.
/// MethodChannel 방식에서는 핸들러가 Activity 안에서 등록되므로 Context가
/// 거저 주어졌다. 여기서는 Dart 쪽에서 직접 구해야 한다.
///
/// `package:jni_flutter`의 `androidApplicationContext`가 그 역할을 한다.
/// 덕분에 여전히 Kotlin 코드는 0줄이다.
///
/// 대신 생명주기 관리 부담이 기능 #1보다 훨씬 커졌다. 이 함수 한 번에
/// 해제해야 할 JNI 객체가 여섯 개다. 하나라도 빠뜨리면 호출할 때마다
/// global reference가 누적되어 5만 개 한도에서 앱이 죽는다.
class JniGenPackageInfo implements SyncAppPackageInfo {
  const JniGenPackageInfo();

  @override
  String get label => 'JNIgen';

  @override
  Future<PackageInfoResult> read() async => readSync();

  @override
  PackageInfoResult readSync() {
    // using 블록을 벗어나면 arena에 등록된 JNI 참조가 모두 해제된다.
    // 수동으로 release()를 흩뿌리는 것보다 누락이 적다.
    return using((Arena arena) {
      final Context context = androidApplicationContext.as(
        Context.type,
        releaseOriginal: true,
      )..releasedBy(arena);

      final PackageManager manager = context.packageManager!
        ..releasedBy(arena);
      final JString packageName = context.packageName!..releasedBy(arena);
      final ApplicationInfo applicationInfo = context.applicationInfo!
        ..releasedBy(arena);

      // getPackageInfo 는 오버로드가 둘이라 JNIgen 이 $3 접미사를 붙였다.
      // (String, int) 쪽이 우리가 원하는 것이다.
      final PackageInfo info = manager.getPackageInfo$3(packageName, 0)!
        ..releasedBy(arena);

      final CharSequence label = manager.getApplicationLabel(applicationInfo)!
        ..releasedBy(arena);
      final JString labelString = label.toString$1()!..releasedBy(arena);
      final JString? versionName = info.versionName?..releasedBy(arena);

      return PackageInfoResult(
        appName: labelString.toDartString(),
        packageName: packageName.toDartString(),
        version: versionName?.toDartString() ?? '',
        buildNumber: info.longVersionCode.toString(),
      );
    });
  }
}
