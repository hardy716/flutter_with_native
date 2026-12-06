import 'package:flutter/services.dart';

import '../image_processor.dart';

/// MethodChannel 기반 구현.
///
/// `Uint8List` 는 `StandardMessageCodec` 이 typed data 블록으로 다루므로
/// JSON 직렬화 같은 최악은 아니다. 그래도 메시지로 감싸 엔진 큐를 거치고,
/// 양쪽에서 버퍼를 한 번씩 더 만든다.
class MethodChannelImageProcessor implements ImageProcessor {
  const MethodChannelImageProcessor();

  static const MethodChannel _channel = MethodChannel(
    'flutter_with_native/image_processor',
  );

  @override
  String get label => 'MethodChannel';

  @override
  Future<Uint8List> grayscale(Uint8List rgba) async {
    final Uint8List? out = await _channel.invokeMethod<Uint8List>(
      'grayscale',
      <String, Object>{'rgba': rgba},
    );
    if (out == null) {
      throw StateError('grayscale 가 null 을 반환했습니다');
    }
    return out;
  }

  @override
  Future<Uint8List> echoBytes(Uint8List data) async {
    final Uint8List? out = await _channel.invokeMethod<Uint8List>(
      'echoBytes',
      <String, Object>{'rgba': data},
    );
    if (out == null) {
      throw StateError('echoBytes 가 null 을 반환했습니다');
    }
    return out;
  }

  @override
  Future<double> averageLuminance(Uint8List rgba) async =>
      await _channel.invokeMethod<double>(
        'averageLuminance',
        <String, Object>{'rgba': rgba},
      ) ??
      0;
}
