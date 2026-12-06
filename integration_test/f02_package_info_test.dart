// 기능 #2 검증.
//
// 핵심 확인 사항은 Android 에서 Dart 쪽이 직접 구한 Context 로 읽은 값이,
// Kotlin 핸들러가 Activity 의 Context 로 읽은 값과 같은가이다.

import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f02_package_info/package_info.dart';
import 'package:flutter_with_native/features/f02_package_info/method_channel/mc_package_info.dart';
import 'package:flutter_with_native/features/f02_package_info/native_interop/ni_package_info.dart';
import 'package:flutter_with_native/shared/measurement.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const AppPackageInfo methodChannel = MethodChannelPackageInfo();
  late SyncAppPackageInfo nativeInterop;

  setUpAll(() {
    nativeInterop = createNativeInteropPackageInfo();
  });

  test('MethodChannel 구현이 네 값을 모두 채운다', () async {
    final PackageInfoResult result = await methodChannel.read();

    expect(result.appName, isNotEmpty);
    expect(result.packageName, isNotEmpty);
    expect(result.version, isNotEmpty);
    expect(result.buildNumber, isNotEmpty);
    // ignore: avoid_print
    print('[MethodChannel] $result');
  });

  test('Bottom-up 구현이 네 값을 모두 채운다', () async {
    final PackageInfoResult result = nativeInterop.readSync();

    expect(result.appName, isNotEmpty);
    expect(result.packageName, isNotEmpty);
    expect(result.version, isNotEmpty);
    expect(result.buildNumber, isNotEmpty);
    // ignore: avoid_print
    print('[${nativeInterop.label}] $result');
  });

  test('두 방식이 같은 값을 반환한다', () async {
    expect(nativeInterop.readSync(), await methodChannel.read());
  });

  test('패키지명이 이 앱의 것이다', () async {
    final PackageInfoResult result = nativeInterop.readSync();
    expect(
      result.packageName,
      Platform.isAndroid
          ? 'com.example.flutter_with_native'
          : 'com.example.flutterWithNative',
    );
  });

  test('Context 경로를 반복해도 JNI 참조가 누수되지 않는다', () {
    // Android 구현은 호출마다 JNI 객체를 여섯 개 만든다. using() 블록이
    // 제대로 동작하지 않으면 5만 개 한도에 금방 도달한다.
    // 1만 회 x 6개 = 6만 개 > 5만 한도.
    for (var i = 0; i < 10000; i++) {
      nativeInterop.readSync();
    }
    expect(nativeInterop.readSync().packageName, isNotEmpty);
  });

  test('호출 지연 비교', () async {
    final LatencyStats mcStats = await measure(
      () async => methodChannel.read(),
      iterations: 1000,
      warmup: 100,
    );
    final LatencyStats niStats = await measure(
      () async => nativeInterop.readSync(),
      iterations: 1000,
      warmup: 100,
    );

    // ignore: avoid_print
    print('''

=== read() 1000회 (값 4개를 한 번에) ===
MethodChannel        ${mcStats.summary}   총 ${mcStats.total.inMilliseconds}ms
${nativeInterop.label.padRight(20)} ${niStats.summary}   총 ${niStats.total.inMilliseconds}ms
''');
    expect(mcStats.iterations, 1000);
  });
}
