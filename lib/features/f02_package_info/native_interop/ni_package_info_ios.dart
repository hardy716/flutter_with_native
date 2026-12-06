import 'package:objective_c/objective_c.dart';

import '../package_info.dart';

/// FFIgen 계열 바인딩을 통한 iOS 구현 (Bottom-up).
///
/// 여기서는 **바인딩을 생성할 필요조차 없었다.** `package:objective_c`가
/// 이미 `NSBundle`, `NSDictionary`, `NSString`의 Dart 바인딩을 제공한다.
/// ffigen 설정에 Foundation/NSBundle.h를 넣어도 FFIgen은 새로 만들지 않고
/// package:objective_c의 것을 import 한다.
///
/// 공식 문서의 3계층 모델로 보면, Apple 플랫폼은 Layer 1(저수준 바인딩)의
/// 상당 부분이 이미 패키지로 제공된다. Android에는 이에 해당하는 것이 없어서
/// `Context`, `PackageManager` 등을 직접 생성해야 했다.
class FfiGenPackageInfo implements SyncAppPackageInfo {
  const FfiGenPackageInfo();

  @override
  String get label => 'FFIgen';

  @override
  Future<PackageInfoResult> read() async => readSync();

  @override
  PackageInfoResult readSync() {
    final NSBundle bundle = NSBundle.getMainBundle();
    final NSDictionary? info = bundle.infoDictionary;

    // CFBundleDisplayName 은 설정하지 않으면 없다. CFBundleName 으로 폴백한다.
    final String appName = _stringFor(info, 'CFBundleDisplayName') ??
        _stringFor(info, 'CFBundleName') ??
        '';

    return PackageInfoResult(
      appName: appName,
      packageName: bundle.bundleIdentifier?.toDartString() ?? '',
      version: _stringFor(info, 'CFBundleShortVersionString') ?? '',
      buildNumber: _stringFor(info, 'CFBundleVersion') ?? '',
    );
  }

  /// Info.plist 의 문자열 값을 읽는다.
  ///
  /// `objectForKey` 가 돌려주는 것은 타입이 지워진 `ObjCObject` 다. Dart 의
  /// `is`/`as` 는 Objective-C 런타임 타입을 보지 않으므로 `isA`/`as` 를 써야
  /// 한다. 이것이 공식 문서가 경고하는 함정이다.
  static String? _stringFor(NSDictionary? info, String key) {
    if (info == null) {
      return null;
    }
    final ObjCObject? value = info.objectForKey(key.toNSString());
    if (value == null || !NSString.isA(value)) {
      return null;
    }
    return NSString.as(value).toDartString();
  }
}
