import 'package:objective_c/objective_c.dart';

import '../../../gen/ios/apple_bindings.dart';
import '../app_paths.dart';

/// FFIgen 바인딩을 통한 iOS 구현 (Bottom-up).
///
/// 기능 #2와 달리 이번에는 바인딩을 **직접 생성해야 했다**.
/// `package:objective_c`는 `NSURL`은 제공하지만 `NSFileManager`는 제공하지
/// 않는다.
///
/// 그 과정에서 FFIgen이 `apple_bindings.m`(Objective-C 블록 트램폴린)을
/// 함께 생성했다. 이 파일은 반드시 앱과 함께 컴파일되어야 한다. Bottom-up이
/// "네이티브 코드 0줄"이라는 말에 붙는 첫 번째 단서다 — 내가 쓰지 않을 뿐,
/// 빌드에는 네이티브 파일이 들어간다.
class FfiGenAppPaths implements SyncAppPaths {
  const FfiGenAppPaths();

  @override
  String get label => 'FFIgen';

  @override
  Future<AppPathsResult> read() async => readSync();

  @override
  AppPathsResult readSync() {
    final NSFileManager manager = NSFileManager.getDefaultManager();

    return AppPathsResult(
      temporary: _trimTrailingSlash(manager.temporaryDirectory.path?.toDartString() ?? ''),
      appSupport: _firstPath(
        manager,
        NSSearchPathDirectory.NSApplicationSupportDirectory,
      ),
      documents: _firstPath(
        manager,
        NSSearchPathDirectory.NSDocumentDirectory,
      ),
    );
  }

  /// 해당 검색 경로의 첫 번째 URL을 파일 경로로 돌려준다.
  static String _firstPath(
    NSFileManager manager,
    NSSearchPathDirectory directory,
  ) {
    final NSArray urls = manager.URLsForDirectory(
      directory,
      inDomains: NSSearchPathDomainMask.NSUserDomainMask,
    );
    if (urls.count == 0) {
      return '';
    }
    // NSArray 는 타입이 지워져 있다. NSURL 인지 런타임에 확인해야 한다.
    final ObjCObject first = urls.objectAtIndex(0);
    if (!NSURL.isA(first)) {
      return '';
    }
    return NSURL.as(first).path?.toDartString() ?? '';
  }

  /// `temporaryDirectory` 는 경로 끝에 슬래시를 붙여 돌려준다.
  /// MethodChannel 쪽 Swift 코드(`URL.path`)는 붙이지 않으므로 맞춰준다.
  static String _trimTrailingSlash(String path) =>
      path.endsWith('/') && path.length > 1
          ? path.substring(0, path.length - 1)
          : path;
}
