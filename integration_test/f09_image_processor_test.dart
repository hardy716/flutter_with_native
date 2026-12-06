// 기능 #9 검증 — 대용량 바이트 전달.

import 'dart:io' show Platform;
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f09_image_processor/image_processor.dart';
import 'package:flutter_with_native/features/f09_image_processor/method_channel/mc_image_processor.dart';
import 'package:flutter_with_native/features/f09_image_processor/native_interop/ni_image_processor.dart';
import 'package:flutter_with_native/shared/measurement.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const ImageProcessor methodChannel = MethodChannelImageProcessor();
  late SyncImageProcessor pigeon;

  setUpAll(() {
    pigeon = PigeonImageProcessor();
  });

  test('두 방식이 바이트 단위로 같은 결과를 낸다', () async {
    final Uint8List input = makeTestImage(64, 64);
    final Uint8List viaChannel = await methodChannel.grayscale(input);
    final Uint8List viaPigeon = pigeon.grayscaleSync(input);

    expect(viaPigeon.length, viaChannel.length);
    expect(viaPigeon, orderedEquals(viaChannel));
  });

  test('그레이스케일 결과가 실제로 회색이다', () async {
    final Uint8List out = pigeon.grayscaleSync(makeTestImage(8, 8));
    for (int i = 0; i + 3 < out.length; i += 4) {
      expect(out[i], out[i + 1], reason: 'R==G 여야 한다');
      expect(out[i + 1], out[i + 2], reason: 'G==B 여야 한다');
      expect(out[i + 3], 255, reason: '알파는 보존돼야 한다');
    }
  });

  test('평균 밝기가 두 방식에서 일치한다', () async {
    final Uint8List input = makeTestImage(128, 128);
    final double viaChannel = await methodChannel.averageLuminance(input);
    final double viaPigeon = pigeon.averageLuminanceSync(input);
    expect((viaPigeon - viaChannel).abs(), lessThan(0.001));
  });

  test('Background isolate 에서 설정 없이 호출된다', () async {
    // 이것이 이번 기능의 두 번째 결론이다. RootIsolateToken 도
    // BackgroundIsolateBinaryMessenger 도 없이 그냥 동작한다.
    final Uint8List input = makeTestImage(128, 128);
    final Uint8List out = await grayscaleInBackground(input);
    expect(out, orderedEquals(pigeon.grayscaleSync(input)));
  });

  test('MethodChannel 은 background isolate 에서 설정 없이는 실패한다', () async {
    // 대조군. 같은 일을 MethodChannel 로 하면 메신저가 없다고 막힌다.
    Object? caught;
    try {
      await Isolate.run<Uint8List>(() async {
        return const MethodChannelImageProcessor()
            .grayscale(makeTestImage(8, 8));
      });
    } catch (e) {
      caught = e;
    }
    // ignore: avoid_print
    print('[MethodChannel @ background isolate] ${caught ?? "성공(예상 밖)"}');
    expect(caught, isNotNull,
        reason: 'BackgroundIsolateBinaryMessenger 없이는 실패해야 한다');
  });

  test('크기별 처리량', () async {
    for (final int side in <int>[64, 256, 512, 1024]) {
      final Uint8List input = makeTestImage(side, side);
      final int kb = input.lengthInBytes ~/ 1024;

      final LatencyStats mcStats = await measure(
        () async => methodChannel.grayscale(input),
        iterations: side >= 512 ? 20 : 60,
        warmup: 3,
      );
      final LatencyStats piStats = await measure(
        () async => pigeon.grayscaleSync(input),
        iterations: side >= 512 ? 20 : 60,
        warmup: 3,
      );

      final double ratio =
          mcStats.p50.inMicroseconds / piStats.p50.inMicroseconds;
      // ignore: avoid_print
      print('${side}x$side (${kb}KB 입력 + ${kb}KB 출력)\n'
          '  MethodChannel  ${mcStats.summary}\n'
          '  Pigeon NI      ${piStats.summary}\n'
          '  비율           ${ratio.toStringAsFixed(2)}배');
    }
    // ignore: avoid_print
    print('\n(${Platform.operatingSystem}, debug 빌드)');
    expect(true, isTrue);
  });

  test('전송 비용만 분리 측정 (echoBytes)', () async {
    // grayscale 은 네이티브 연산이 무거워서 전송 비용이 묻힌다.
    // echoBytes 는 입력을 그대로 돌려주므로 측정값이 거의 전부 전송 비용이다.
    for (final int side in <int>[64, 256, 512, 1024]) {
      final Uint8List input = makeTestImage(side, side);
      final int kb = input.lengthInBytes ~/ 1024;

      final LatencyStats mcStats = await measure(
        () async => methodChannel.echoBytes(input),
        iterations: side >= 512 ? 30 : 100,
        warmup: 5,
      );
      final LatencyStats piStats = await measure(
        () async => pigeon.echoBytesSync(input),
        iterations: side >= 512 ? 30 : 100,
        warmup: 5,
      );
      final double ratio =
          mcStats.p50.inMicroseconds / piStats.p50.inMicroseconds;
      // ignore: avoid_print
      print('${side}x$side (${kb}KB 왕복, 연산 없음)\n'
          '  MethodChannel  ${mcStats.summary}\n'
          '  Pigeon NI      ${piStats.summary}\n'
          '  비율           ${ratio.toStringAsFixed(2)}배');
    }
    expect(true, isTrue);
  });

  test('echoBytes 가 입력을 그대로 돌려준다', () async {
    final Uint8List input = makeTestImage(32, 32);
    expect(pigeon.echoBytesSync(input), orderedEquals(input));
    expect(await methodChannel.echoBytes(input), orderedEquals(input));
  });

  test('큰 입력을 반복해도 안정적이다', () async {
    final Uint8List input = makeTestImage(512, 512);
    for (var i = 0; i < 50; i++) {
      final Uint8List out = pigeon.grayscaleSync(input);
      expect(out.lengthInBytes, input.lengthInBytes);
    }
  });
}
