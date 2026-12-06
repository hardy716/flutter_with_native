import 'package:jni/jni.dart';

import '../../../gen/android/android/os/Build.dart';
import '../device_info.dart';

/// JNIgen 바인딩을 통한 Android 구현 (Bottom-up).
///
/// 대응하는 Kotlin 코드가 없다. `android.os.Build`는 Android OS가 제공하는
/// 클래스이고, JNIgen이 그 클래스의 Dart 바인딩을 생성했을 뿐이다.
/// MethodChannel 버전에 있던 `DeviceInfoMethodChannel.kt`에 해당하는 파일이
/// 이 구현에는 존재하지 않는다.
///
/// 대신 JNI 객체의 생명주기를 직접 관리해야 한다. `Build.MODEL`이 돌려주는
/// `JString`은 Java global reference이며, 활성 참조에는 5만 개 제한이 있다.
/// 반드시 해제해야 한다.
class JniGenDeviceInfo implements SyncDeviceInfo {
  const JniGenDeviceInfo();

  @override
  String get label => 'JNIgen';

  @override
  String getModelSync() => _readStaticString(() => Build.MODEL);

  @override
  String getOsVersionSync() => _readStaticString(() => Build$VERSION.RELEASE);

  @override
  Future<String> getModel() async => getModelSync();

  @override
  Future<String> getOsVersion() async => getOsVersionSync();

  /// Java의 static String 필드를 읽어 Dart 문자열로 복사하고 참조를 해제한다.
  ///
  /// `releaseOriginal: true`가 핵심이다. 이것을 빠뜨리면 호출할 때마다
  /// global reference가 쌓여 결국 JNI 참조 한도에 걸린다.
  static String _readStaticString(JString? Function() read) {
    final JString? value = read();
    if (value == null) {
      return '(null)';
    }
    return value.toDartString(releaseOriginal: true);
  }
}
