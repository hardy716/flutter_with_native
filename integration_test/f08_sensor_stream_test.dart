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

  test('가속도계 유무는 환경에 따라 다르다 — 하드코딩하지 않는다', () {
    // iOS 시뮬레이터에는 가속도계가 없고 실기기에는 있다. 둘 중 무엇이든
    // 두 구현이 같은 답을 내야 한다는 것만 단언한다 (위 테스트가 이미 함).
    // 여기서는 그 사실을 기록만 한다.
    //
    // ignore: avoid_print
    print('[${Platform.operatingSystem}] 가속도계 사용 가능: '
        '${nativeInterop.isAvailable}');
    expect(nativeInterop.isAvailable, isA<bool>());
  });

  test('가속도계가 있으면 실제 샘플이 흘러야 한다', () async {
    if (!nativeInterop.isAvailable) {
      // ignore: avoid_print
      print('[${Platform.operatingSystem}] 가속도계 없음 — 건너뜀');
      return;
    }
    final List<AccelerometerSample> got = await collect(nativeInterop, count: 10);
    expect(got.length, greaterThanOrEqualTo(5),
        reason: '가속도계가 있다고 했으면 샘플이 흘러야 한다');
    // 중력 성분이 들어 있어야 한다. 단, **두 OS 의 단위가 다르다.**
    //
    //   Android SensorManager : m/s²  → 중력 ≈ 9.81, 제곱합 ≈ 96
    //   iOS CoreMotion        : G     → 중력 ≈ 1.0,  제곱합 ≈ 1.0
    //
    // 공통 인터페이스(AccelerometerSample)가 이 차이를 가린다. Top-down
    // 이었다면 네이티브 구현체에서 단위를 맞출 수 있었겠지만, Bottom-up 은
    // OS 가 주는 값을 그대로 올리므로 호출자가 알아야 한다.
    final double squaredSum = got
        .map((s) => s.x * s.x + s.y * s.y + s.z * s.z)
        .reduce((a, b) => a > b ? a : b);
    final double expectedGravity = Platform.isAndroid ? 9.81 : 1.0;
    final double expectedSquared = expectedGravity * expectedGravity;
    expect(
      squaredSum,
      inInclusiveRange(expectedSquared * 0.5, expectedSquared * 2.0),
      reason: '${Platform.operatingSystem} 중력 제곱합은 약 '
          '${expectedSquared.toStringAsFixed(2)} 이어야 한다. 실측 $squaredSum',
    );
    // ignore: avoid_print
    print('[${Platform.operatingSystem}] ${got.length}개 수신, '
        '마지막 ${got.last}');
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

    // 같은 플랫폼·같은 센서를 읽으므로 크기가 비슷해야 한다.
    // (플랫폼 간 단위 차이는 여기서 문제되지 않는다 — 같은 OS 끼리 비교한다)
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
