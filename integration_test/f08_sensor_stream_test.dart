// 기능 #8 검증 — 센서 스트림.
//
// 핵심은 Pigeon Native Interop 으로 구현할 수 없다는 것인데, 그것은 생성
// 단계의 사실이라 런타임 테스트 대상이 아니다(docs/findings 에 에러 메시지를
// 기록했다). 여기서는 나머지 두 방식이 실제로 동작하는지 본다.

import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f08_sensor_stream/sensor_stream.dart';
import 'package:flutter_with_native/features/f08_sensor_stream/method_channel/mc_sensor_stream.dart';
import 'package:flutter_with_native/features/f08_sensor_stream/native_interop/ni_sensor_stream.dart';

/// 스트림에서 최대 [count] 개를 받되 [timeout] 안에 끝낸다.
Future<List<AccelerometerSample>> collect(
  SensorStream stream, {
  int count = 5,
  Duration timeout = const Duration(seconds: 5),
}) {
  return stream
      .samples()
      .take(count)
      .timeout(timeout, onTimeout: (sink) => sink.close())
      .toList();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late SensorStream nativeInterop;
  late SensorStream eventChannel;

  setUpAll(() async {
    nativeInterop = createNativeInteropSensorStream();
    eventChannel = EventChannelSensorStream(
      isAvailable: await EventChannelSensorStream.probeAvailability(),
    );
  });

  test('가용성 판정이 두 방식에서 일치한다', () {
    // ignore: avoid_print
    print('[${Platform.operatingSystem}] 가속도계: '
        'EventChannel=${eventChannel.isAvailable} '
        '${nativeInterop.label}=${nativeInterop.isAvailable}');
    expect(nativeInterop.isAvailable, eventChannel.isAvailable);
  });

  test('Android 에뮬레이터에는 가속도계가 있다', () {
    if (Platform.isAndroid) {
      expect(nativeInterop.isAvailable, isTrue);
    }
  });

  test('iOS 시뮬레이터에는 가속도계가 없다', () {
    if (Platform.isIOS) {
      // 실기기에서는 true 가 되어야 한다. 시뮬레이터 기준 사실을 기록한다.
      expect(nativeInterop.isAvailable, isFalse);
    }
  });

  test('EventChannel 이 샘플을 흘린다', () async {
    final List<AccelerometerSample> got = await collect(eventChannel);
    if (eventChannel.isAvailable) {
      expect(got, isNotEmpty);
      // ignore: avoid_print
      print('[EventChannel] ${got.length}개, 마지막 ${got.last}');
    } else {
      expect(got, isEmpty);
    }
  });

  test('Bottom-up 이 샘플을 흘린다', () async {
    final List<AccelerometerSample> got = await collect(nativeInterop);
    if (nativeInterop.isAvailable) {
      expect(got, isNotEmpty);
      // ignore: avoid_print
      print('[${nativeInterop.label}] ${got.length}개, 마지막 ${got.last}');
    } else {
      expect(got, isEmpty);
    }
  });

  test('두 방식이 비슷한 값을 준다', () async {
    if (!nativeInterop.isAvailable) {
      return;
    }
    final List<AccelerometerSample> viaChannel = await collect(eventChannel);
    final List<AccelerometerSample> viaInterop = await collect(nativeInterop);
    expect(viaChannel, isNotEmpty);
    expect(viaInterop, isNotEmpty);

    // 같은 센서를 읽으므로 중력 성분(약 9.8)의 크기가 비슷해야 한다.
    double magnitude(AccelerometerSample s) =>
        (s.x * s.x + s.y * s.y + s.z * s.z);
    final double a = magnitude(viaChannel.last);
    final double b = magnitude(viaInterop.last);
    expect((a - b).abs(), lessThan(50.0), reason: 'a=$a b=$b');
  });

  test('구독을 취소하면 리스너가 해제된다', () async {
    if (!nativeInterop.isAvailable) {
      return;
    }
    // 반복 구독/취소로 리스너나 JNI 참조가 새지 않는지 본다.
    for (var i = 0; i < 20; i++) {
      await collect(nativeInterop, count: 2, timeout: const Duration(seconds: 2));
    }
    final List<AccelerometerSample> still = await collect(nativeInterop, count: 1);
    expect(still, isNotEmpty);
  });
}
