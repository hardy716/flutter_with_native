import 'package:jni/jni.dart';
import 'package:jni_flutter/jni_flutter.dart';

import '../../../gen/android/android/content/Context.dart';
import '../../../gen/android/java/io/File.dart';
import '../app_paths.dart';

/// JNIgen 바인딩을 통한 Android 구현 (Bottom-up).
///
/// 이번 기능의 주제는 **객체 반환값의 생명주기**다.
///
/// 기능 #1은 `Build.MODEL`이 문자열 하나를 돌려줬고, 기능 #2는 객체를 거쳐
/// 갔지만 모두 한 번에 쓰고 버렸다. 여기서는 `Context`가 `java.io.File`
/// 객체를 돌려주고, 그 객체에서 다시 `String`을 꺼내야 한다. 즉 호출 하나당
/// 해제해야 할 JNI 참조가 **두 개씩** 생긴다.
///
/// Kotlin으로 같은 코드를 쓰면 `context.cacheDir.absolutePath` 한 줄이고
/// JVM GC가 알아서 처리한다. JNI 경계를 넘어오는 순간 그 편의가 사라진다.
class JniGenAppPaths implements SyncAppPaths {
  const JniGenAppPaths();

  @override
  String get label => 'JNIgen';

  @override
  Future<AppPathsResult> read() async => readSync();

  @override
  AppPathsResult readSync() {
    return using((Arena arena) {
      final Context context = androidApplicationContext.as(
        Context.type,
        releaseOriginal: true,
      )..releasedBy(arena);

      return AppPathsResult(
        temporary: _pathOf(context.cacheDir, arena),
        appSupport: _pathOf(context.filesDir, arena),
        documents: _pathOf(context.dataDir, arena),
      );
    });
  }

  /// `File` 객체에서 절대 경로를 꺼낸다.
  ///
  /// 참조가 두 개 생긴다는 점이 핵심이다. `File` 자체와 그것이 돌려주는
  /// `JString`. 둘 다 arena에 등록해야 한다.
  static String _pathOf(File? directory, Arena arena) {
    if (directory == null) {
      return '';
    }
    directory.releasedBy(arena);
    final JString? path = directory.absolutePath?..releasedBy(arena);
    return path?.toDartString() ?? '';
  }
}
