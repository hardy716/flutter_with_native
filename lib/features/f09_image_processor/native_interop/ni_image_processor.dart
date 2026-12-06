import 'dart:isolate';

import 'dart:typed_data';

import '../../../gen/pigeon/image_processor.g.dart';
import '../image_processor.dart';

/// Pigeon Native Interop 기반 구현 (Top-down).
///
/// `@async` 를 쓰지 않았으므로 동기 표면이 살아 있다. 덕분에
/// **Background Isolate 에서 직접 호출**할 수 있다 —
/// `BackgroundIsolateBinaryMessenger` 설정이 필요 없다.
///
/// 공식 가이드:
///   "Host APIs can be called directly from worker isolates (e.g., via
///    Isolate.run) without requiring BackgroundIsolateBinaryMessenger or
///    engine tokens."
class PigeonImageProcessor implements SyncImageProcessor {
  PigeonImageProcessor();

  late final ImageProcessorApiForNativeInterop _sync =
      ImageProcessorApiForNativeInterop.getInstance()!;

  late final ImageProcessorApi _async =
      ImageProcessorApi.createWithNativeInteropApi();

  @override
  String get label => 'Pigeon NI';

  @override
  Uint8List grayscaleSync(Uint8List rgba) => _sync.grayscale(rgba);

  @override
  double averageLuminanceSync(Uint8List rgba) => _sync.averageLuminance(rgba);

  @override
  Uint8List echoBytesSync(Uint8List data) => _sync.echoBytes(data);

  @override
  Future<Uint8List> echoBytes(Uint8List data) => _async.echoBytes(data);

  @override
  Future<Uint8List> grayscale(Uint8List rgba) => _async.grayscale(rgba);

  @override
  Future<double> averageLuminance(Uint8List rgba) =>
      _async.averageLuminance(rgba);
}

/// Background isolate 에서 그레이스케일 변환을 수행한다.
///
/// 핸들을 **isolate 안에서** 새로 얻는 것이 중요하다. `ImageProcessorApi`
/// 객체 자체는 isolate 경계를 넘길 수 없다.
///
/// MethodChannel 로 같은 일을 하려면 루트 isolate 에서
/// `RootIsolateToken` 을 받아 넘기고, 워커에서
/// `BackgroundIsolateBinaryMessenger.ensureInitialized(token)` 을 불러야
/// 한다. 여기서는 그 단계가 전부 없다.
Future<Uint8List> grayscaleInBackground(Uint8List rgba) {
  return Isolate.run<Uint8List>(() {
    final ImageProcessorApiForNativeInterop api =
        ImageProcessorApiForNativeInterop.getInstance()!;
    return api.grayscale(rgba);
  });
}
