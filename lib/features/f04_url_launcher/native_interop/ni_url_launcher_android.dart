import 'package:jni/jni.dart';
import 'package:jni_flutter/jni_flutter.dart';

import '../../../gen/android/android/content/Context.dart';
import '../../../gen/android/android/content/Intent.dart';
import '../../../gen/android/android/content/pm/PackageManager.dart';
import '../../../gen/android/android/net/Uri.dart';
import '../url_launcher.dart';

/// JNIgen 바인딩을 통한 Android 구현 (Bottom-up).
///
/// `Intent` 를 만들어 `startActivity` 로 던진다. Kotlin 구현과 같은 일을
/// 하지만, 중간 객체를 모두 직접 해제해야 한다.
///
/// 스레드: `startActivity` 자체는 임의의 스레드에서 호출해도 Android 가
/// 내부적으로 메인 루퍼에 올려 처리한다. 그래서 Android 는 iOS 만큼
/// 까다롭지 않다. 다만 Activity 전환이 비동기로 일어난다는 점은 같다.
class JniGenUrlLauncher implements SyncUrlLauncher {
  const JniGenUrlLauncher();

  @override
  String get label => 'JNIgen';

  @override
  Future<bool> canOpen(String url) async => canOpenSync(url);

  @override
  Future<bool> open(String url) async => openSync(url);

  @override
  bool canOpenSync(String url) {
    return using((Arena arena) {
      final Context context = _context(arena);
      final Intent intent = _viewIntent(url, arena);
      final PackageManager manager = context.packageManager!
        ..releasedBy(arena);
      // resolveActivity 가 null 이면 이 URL 을 처리할 앱이 없다.
      final resolved = intent.resolveActivity(manager);
      if (resolved == null) {
        return false;
      }
      resolved.releasedBy(arena);
      return true;
    });
  }

  @override
  bool openSync(String url) {
    return using((Arena arena) {
      final Context context = _context(arena);
      final Intent intent = _viewIntent(url, arena);
      final PackageManager manager = context.packageManager!
        ..releasedBy(arena);

      final resolved = intent.resolveActivity(manager);
      if (resolved == null) {
        return false;
      }
      resolved.releasedBy(arena);

      // applicationContext 로 Activity 를 띄우려면 NEW_TASK 가 필요하다.
      // addFlags 는 자기 자신을 돌려주므로 그 참조도 해제해야 한다.
      intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)?.releasedBy(arena);
      context.startActivity(intent);
      return true;
    });
  }

  static Context _context(Arena arena) => androidApplicationContext.as(
        Context.type,
        releaseOriginal: true,
      )..releasedBy(arena);

  /// `Intent(Intent.ACTION_VIEW, Uri.parse(url))` 를 만든다.
  ///
  /// Kotlin 한 줄이 Dart 에서는 네 줄이 된다. 중간에 생기는 `JString` 두 개와
  /// `Uri` 하나를 모두 arena 에 등록해야 하기 때문이다.
  static Intent _viewIntent(String url, Arena arena) {
    final JString action = Intent.ACTION_VIEW!..releasedBy(arena);
    final JString target = url.toJString()..releasedBy(arena);
    final Uri uri = Uri.parse(target)!..releasedBy(arena);
    return Intent.new$4(action, uri)..releasedBy(arena);
  }
}
