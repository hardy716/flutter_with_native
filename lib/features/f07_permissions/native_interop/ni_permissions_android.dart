import 'dart:ui' show PlatformDispatcher;

import 'package:jni/jni.dart';
import 'package:jni_flutter/jni_flutter.dart';

import '../../../gen/android/android/app/Activity.dart';
import '../../../gen/android/android/content/Context.dart';
import '../../../gen/android/android/content/pm/PackageManager.dart';
import '../../../gen/android/android/Manifest.dart';
import '../../../gen/android/androidx/core/app/ActivityCompat.dart';
import '../../../gen/android/androidx/core/content/ContextCompat.dart';
import '../permissions.dart';

/// JNIgen 바인딩을 통한 Android 구현 (Bottom-up).
///
/// 상태 조회는 깔끔하다. 요청은 반쪽이다.
class JniGenCameraPermission implements CameraPermission {
  const JniGenCameraPermission();

  @override
  String get label => 'JNIgen';

  /// **false.** 요청 결과는 `Activity.onRequestPermissionsResult` 로
  /// 돌아오는데, 그 콜백을 받으려면 Activity 를 상속하거나 Flutter 플러그인의
  /// `RequestPermissionsResultListener` 를 등록해야 한다. 둘 다 Kotlin 코드다.
  /// 즉 Bottom-up 의 "네이티브 코드 0줄"이 여기서 깨진다.
  @override
  bool get canObserveRequestResult => false;

  @override
  Future<PermissionStatus> check() async => _checkSync();

  PermissionStatus _checkSync() {
    return using((Arena arena) {
      final Context context = androidApplicationContext.as(
        Context.type,
        releaseOriginal: true,
      )..releasedBy(arena);
      final JString permission = Manifest$permission.CAMERA!
        ..releasedBy(arena);

      final int result = ContextCompat.checkSelfPermission(context, permission);
      // Android 는 '아직 묻지 않음'과 '거부됨'을 구분해 주지 않는다.
      // shouldShowRequestPermissionRationale 로 추정할 수는 있지만 Activity 가
      // 필요하고 그마저도 정확하지 않다. iOS 는 세 상태를 명확히 구분한다.
      return result == PackageManager.PERMISSION_GRANTED
          ? PermissionStatus.granted
          : PermissionStatus.denied;
    });
  }

  @override
  Future<PermissionStatus?> request() async {
    // Activity 가 필요하다. applicationContext 로는 권한 다이얼로그를 띄울 수
    // 없다. jni_flutter 의 androidActivity 가 engineId 로 Activity 를 준다.
    //
    // 공식 문서 경고: 이 참조는 휘발성이다. 플랫폼 스레드에서, await 없이
    // 동기적으로 즉시 써야 한다.
    final int? engineId = PlatformDispatcher.instance.engineId;
    if (engineId == null) {
      return null;
    }

    return using<PermissionStatus?>((Arena arena) {
      final Activity? activity = androidActivity(engineId)?.as(
        Activity.type,
        releaseOriginal: true,
      )?..releasedBy(arena);
      if (activity == null) {
        return null;
      }

      final JString permission = Manifest$permission.CAMERA!
        ..releasedBy(arena);
      // JArray.of 는 생성자가 아니라 정적 메서드다.
      final JArray<JString> permissions =
          JArray.of(JString.type, <JString>[permission])..releasedBy(arena);

      ActivityCompat.requestPermissions(activity, permissions, 0);

      // 여기서 끝이다. 다이얼로그는 떴지만 사용자가 무엇을 눌렀는지 알
      // 방법이 없다. 결과는 Activity.onRequestPermissionsResult 로 가는데,
      // 그 콜백을 잡으려면 Kotlin 코드가 필요하다.
      return null;
    });
  }
}
