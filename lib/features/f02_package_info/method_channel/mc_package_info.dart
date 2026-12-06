import 'package:flutter/services.dart';

import '../package_info.dart';

/// MethodChannel 기반 구현.
///
/// 네 개의 값을 한 번에 받기 위해 네이티브가 Map을 돌려준다. Pigeon 없이
/// MethodChannel을 직접 쓰면 이 Map에 타입 보장이 전혀 없다. 네이티브가
/// 키 이름을 바꿔도 Dart는 컴파일 타임에 알 수 없고, 런타임에 null이
/// 돌아올 뿐이다.
class MethodChannelPackageInfo implements AppPackageInfo {
  const MethodChannelPackageInfo();

  static const MethodChannel _channel = MethodChannel(
    'flutter_with_native/package_info',
  );

  @override
  String get label => 'MethodChannel';

  @override
  Future<PackageInfoResult> read() async {
    final Map<Object?, Object?>? raw =
        await _channel.invokeMethod<Map<Object?, Object?>>('read');
    if (raw == null) {
      throw StateError('read가 null을 반환했습니다');
    }
    return PackageInfoResult(
      appName: raw['appName']! as String,
      packageName: raw['packageName']! as String,
      version: raw['version']! as String,
      buildNumber: raw['buildNumber']! as String,
    );
  }
}
