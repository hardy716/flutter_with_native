// NSString.toDartString() 확장은 package:objective_c 가 제공한다.
import 'package:objective_c/objective_c.dart';

import '../../../gen/ios/apple_bindings.dart';
import '../device_info.dart';

/// FFIgen 바인딩을 통한 iOS 구현 (Bottom-up).
///
/// Android 쪽과 마찬가지로 대응하는 Swift 코드가 없다. `UIDevice`는 UIKit이
/// 제공하는 클래스이고, FFIgen이 그 Objective-C 헤더에서 Dart 바인딩을
/// 생성했다.
///
/// Objective-C는 참조 카운팅을 쓰고 Dart는 GC를 쓴다. 생성된 바인딩이
/// `retain`/`release`를 처리하므로 JNI처럼 수동 해제가 필요하지는 않지만,
/// Dart 클로저가 네이티브 래퍼 객체를 캡처하면 참조 순환이 생길 수 있다.
/// 여기서는 값을 즉시 Dart 문자열로 복사하므로 그 문제가 없다.
class FfiGenDeviceInfo implements SyncDeviceInfo {
  const FfiGenDeviceInfo();

  @override
  String get label => 'FFIgen';

  @override
  String getModelSync() => UIDevice.getCurrentDevice().model.toDartString();

  @override
  String getOsVersionSync() =>
      UIDevice.getCurrentDevice().systemVersion.toDartString();

  @override
  Future<String> getModel() async => getModelSync();

  @override
  Future<String> getOsVersion() async => getOsVersionSync();
}
