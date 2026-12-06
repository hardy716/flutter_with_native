import 'dart:typed_data';

/// 네이티브 이미지 처리의 공통 계약.
///
/// 이번 기능의 주제는 **대용량 바이트가 경계를 넘는 비용**이다.
///
/// 앞의 기능들은 넘기는 데이터가 작았다. 문자열 몇 개, 불리언 하나. 그래서
/// 측정된 차이가 거의 "호출 한 번의 고정 비용"이었다. 여기서는 수 MB 를
/// 넘긴다. 고정 비용이 아니라 **데이터 양에 비례하는 비용**이 드러난다.
///
/// 공식 가이드에 따르면 Pigeon Native Interop 에서 `Uint8List` 는 버퍼
/// 인코딩을 거치지 않고 직접 전달된다. MethodChannel 은
/// `StandardMessageCodec` 으로 감싼다.
abstract interface class ImageProcessor {
  String get label;

  /// RGBA 바이트를 그레이스케일로 바꾼다. 입력과 출력이 모두 크다.
  Future<Uint8List> grayscale(Uint8List rgba);

  /// 평균 밝기. 입력은 크고 출력은 `double` 하나다.
  Future<double> averageLuminance(Uint8List rgba);

  /// 입력을 그대로 돌려받는다.
  ///
  /// 네이티브 연산이 없으므로 측정값이 거의 전부 전송 비용이다.
  /// [grayscale] 과 비교하면 연산이 전송 비용을 얼마나 덮는지 분리된다.
  Future<Uint8List> echoBytes(Uint8List data);
}

/// 동기 호출이 가능한 구현이 추가로 따르는 계약.
abstract interface class SyncImageProcessor implements ImageProcessor {
  Uint8List grayscaleSync(Uint8List rgba);

  double averageLuminanceSync(Uint8List rgba);

  Uint8List echoBytesSync(Uint8List data);
}

/// 테스트용 RGBA 버퍼를 만든다.
///
/// 결정적인 패턴이라 두 구현의 결과를 바이트 단위로 비교할 수 있다.
Uint8List makeTestImage(int width, int height) {
  final Uint8List bytes = Uint8List(width * height * 4);
  for (int i = 0; i < width * height; i++) {
    final int o = i * 4;
    bytes[o] = i % 256;
    bytes[o + 1] = (i ~/ 3) % 256;
    bytes[o + 2] = (i ~/ 7) % 256;
    bytes[o + 3] = 255;
  }
  return bytes;
}
