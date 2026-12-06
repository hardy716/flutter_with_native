import 'package:flutter/services.dart';

import '../key_value_store.dart';

/// MethodChannel 기반 구현.
///
/// 메서드 이름과 인자 키가 전부 문자열이다. 네이티브 쪽에서 `"key"` 를
/// `"name"` 으로 바꿔도 컴파일은 통과하고 런타임에 터진다.
///
/// Pigeon 은 정확히 이 문제를 없앤다. 아래 코드 전체가 생성물로 대체된다.
class MethodChannelKeyValueStore implements KeyValueStore {
  const MethodChannelKeyValueStore();

  static const MethodChannel _channel = MethodChannel(
    'flutter_with_native/key_value_store',
  );

  @override
  String get label => 'MethodChannel';

  @override
  Future<void> setString(String key, String value) =>
      _channel.invokeMethod<void>('setString', <String, String>{
        'key': key,
        'value': value,
      });

  @override
  Future<String?> getString(String key) =>
      _channel.invokeMethod<String>('getString', <String, String>{'key': key});

  @override
  Future<bool> remove(String key) async =>
      await _channel.invokeMethod<bool>('remove', <String, String>{
        'key': key,
      }) ??
      false;

  @override
  Future<List<String>> keys() async =>
      (await _channel.invokeListMethod<String>('keys')) ?? <String>[];

  @override
  Future<int> clear() async =>
      await _channel.invokeMethod<int>('clear') ?? 0;
}
