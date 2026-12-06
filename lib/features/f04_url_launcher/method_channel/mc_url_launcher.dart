import 'package:flutter/services.dart';

import '../url_launcher.dart';

/// MethodChannel 기반 구현.
///
/// 스레드를 신경 쓸 일이 없다. 핸들러는 항상 플랫폼 스레드에서 실행된다.
/// 이것이 MethodChannel의 숨은 장점이다 — 비동기를 강제하는 대가로
/// 스레드 안전성을 보장받는다.
class MethodChannelUrlLauncher implements UrlLauncher {
  const MethodChannelUrlLauncher();

  static const MethodChannel _channel = MethodChannel(
    'flutter_with_native/url_launcher',
  );

  @override
  String get label => 'MethodChannel';

  @override
  Future<bool> canOpen(String url) async =>
      await _channel.invokeMethod<bool>('canOpen', <String, String>{
        'url': url,
      }) ??
      false;

  @override
  Future<bool> open(String url) async =>
      await _channel.invokeMethod<bool>('open', <String, String>{
        'url': url,
      }) ??
      false;
}
