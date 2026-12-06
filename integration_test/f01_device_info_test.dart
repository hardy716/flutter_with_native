// 기능 #1 검증.
//
// 두 구현이 실제 기기에서 동작하고, 같은 값을 돌려주는지 확인한다.
// 설계 문서의 완료 기준 1~3번에 해당한다.

import 'dart:io' show Platform;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f01_device_info/device_info.dart';
import 'package:flutter_with_native/features/f01_device_info/method_channel/mc_device_info.dart';
import 'package:flutter_with_native/features/f01_device_info/native_interop/ni_device_info.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const DeviceInfo methodChannel = MethodChannelDeviceInfo();
  late SyncDeviceInfo nativeInterop;

  setUpAll(() {
    nativeInterop = createNativeInteropDeviceInfo();
  });

  test('MethodChannel 구현이 비어 있지 않은 값을 반환한다', () async {
    final String model = await methodChannel.getModel();
    final String osVersion = await methodChannel.getOsVersion();

    expect(model, isNotEmpty);
    expect(osVersion, isNotEmpty);
    // ignore: avoid_print
    print('[MethodChannel] model=$model osVersion=$osVersion');
  });

  test('Bottom-up 구현이 비어 있지 않은 값을 반환한다', () async {
    final String model = nativeInterop.getModelSync();
    final String osVersion = nativeInterop.getOsVersionSync();

    expect(model, isNotEmpty);
    expect(osVersion, isNotEmpty);
    // ignore: avoid_print
    print('[${nativeInterop.label}] model=$model osVersion=$osVersion');
  });

  test('두 방식이 같은 값을 반환한다', () async {
    expect(nativeInterop.getModelSync(), await methodChannel.getModel());
    expect(
      nativeInterop.getOsVersionSync(),
      await methodChannel.getOsVersion(),
    );
  });

  test('Bottom-up 구현은 플랫폼에 맞는 생성기를 쓴다', () {
    expect(
      nativeInterop.label,
      Platform.isAndroid ? 'JNIgen' : 'FFIgen',
    );
  });

  test('JNI 참조를 반복 호출해도 누수로 터지지 않는다', () {
    // JNI global reference 한도는 5만 개다. toDartString(releaseOriginal: true)
    // 를 빠뜨렸다면 여기서 드러난다.
    for (var i = 0; i < 60000; i++) {
      nativeInterop.getModelSync();
    }
    expect(nativeInterop.getModelSync(), isNotEmpty);
  });
}
