// 기능 #9 — 네이티브 이미지 처리의 Pigeon 정의 (Top-down).
//
// 이번 기능의 주제는 **대용량 바이트 전달**이다.
//
// 공식 가이드:
//   "Values of type bool, int, double, String, enums, Uint8List, Int32List,
//    Int64List and Float64List (nullable or not) cross the language boundary
//    directly as their own arguments and return values, while data classes,
//    List, Map and Object values of a call are encoded together into a single
//    buffer per call."
//
// 즉 `Uint8List` 는 버퍼 인코딩을 거치지 않고 **직접** 경계를 넘는다.
// MethodChannel 은 StandardMessageCodec 으로 직렬화한다. 데이터가 커질수록
// 차이가 벌어져야 한다 — 그것을 측정하는 것이 이 기능의 목적이다.
//
// `@async` 를 쓰지 않는다. 동기 표면을 남겨서 Background Isolate 에서
// 직접 호출하는 것까지 보기 위해서다.
//
// 생성: dart run pigeon --input pigeons/image_processor.dart

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    appDirectory: './',
    dartOut: 'lib/gen/pigeon/image_processor.g.dart',
    dartOptions: DartOptions(),
    // ignore: lines_longer_than_80_chars
    kotlinOut: 'android/app/src/main/kotlin/com/example/flutter_with_native/ImageProcessor.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'com.example.flutter_with_native',
      useJni: true,
      jniClassPaths: <String>['build/app/tmp/kotlin-classes/release'],
      // 세 번째 Pigeon 파일. 같은 패키지에 FlutterError 가 이미 둘 있다.
      errorClassName: 'ImageProcessorFlutterError',
    ),
    swiftOut: 'ios/Runner/ImageProcessor.g.swift',
    swiftOptions: SwiftOptions(
      useFfi: true,
      ffiModuleName: 'Runner',
      errorClassName: 'ImageProcessorPigeonError',
    ),
  ),
)
@HostApi()
abstract class ImageProcessorApi {
  /// RGBA 바이트 배열을 그레이스케일로 바꿔 돌려준다.
  ///
  /// 들어가는 것도 나오는 것도 큰 `Uint8List` 다. 경계를 왕복하는 데이터가
  /// 가장 많은 경우다.
  Uint8List grayscale(Uint8List rgba);

  /// 입력을 그대로 돌려준다.
  ///
  /// 네이티브 연산이 사실상 없으므로 측정값이 거의 전부 **전송 비용**이다.
  /// grayscale 과 비교하면 "연산이 비용을 얼마나 덮는지"를 분리해 볼 수 있다.
  Uint8List echoBytes(Uint8List data);

  /// 평균 밝기만 돌려준다.
  ///
  /// 들어가는 데이터는 크지만 나오는 것은 `double` 하나다. 입력만 큰 경우와
  /// 왕복 모두 큰 경우를 나눠 보기 위해 둔다.
  double averageLuminance(Uint8List rgba);
}
