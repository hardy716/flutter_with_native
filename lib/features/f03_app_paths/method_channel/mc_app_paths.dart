import 'package:flutter/services.dart';

import '../app_paths.dart';

/// MethodChannel 기반 구현.
class MethodChannelAppPaths implements AppPaths {
  const MethodChannelAppPaths();

  static const MethodChannel _channel = MethodChannel(
    'flutter_with_native/app_paths',
  );

  @override
  String get label => 'MethodChannel';

  @override
  Future<AppPathsResult> read() async {
    final Map<Object?, Object?>? raw =
        await _channel.invokeMethod<Map<Object?, Object?>>('read');
    if (raw == null) {
      throw StateError('read가 null을 반환했습니다');
    }
    return AppPathsResult(
      temporary: raw['temporary']! as String,
      appSupport: raw['appSupport']! as String,
      documents: raw['documents']! as String,
    );
  }
}
