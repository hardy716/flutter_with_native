// 기능 #1 — 호출 경계 비용 측정.
//
// 기기 정보 조회는 네이티브 쪽 작업이 사실상 없는 기능이다. 따라서 여기서
// 측정되는 값은 거의 전부 "Dart에서 네이티브로 넘어갔다 오는 비용"이다.
//
// 이 수치는 측정한 기기와 빌드 모드에서의 관측값이다. 다른 환경에 그대로
// 적용되는 배율이 아니다. 특히 debug 빌드는 Dart 코드가 JIT로 돌기 때문에
// release 빌드와 다르다.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:flutter_with_native/features/f01_device_info/device_info.dart';
import 'package:flutter_with_native/features/f01_device_info/method_channel/mc_device_info.dart';
import 'package:flutter_with_native/features/f01_device_info/native_interop/ni_device_info.dart';
import 'package:flutter_with_native/shared/measurement.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('MethodChannel vs Bottom-up 호출 지연', () async {
    const DeviceInfo methodChannel = MethodChannelDeviceInfo();
    final SyncDeviceInfo nativeInterop = createNativeInteropDeviceInfo();

    final LatencyStats mcStats = await measure(
      () async => methodChannel.getModel(),
      iterations: 2000,
      warmup: 200,
    );

    final LatencyStats niStats = await measure(
      () async => nativeInterop.getModelSync(),
      iterations: 2000,
      warmup: 200,
    );

    // ignore: avoid_print
    print('''

=== getModel() 2000회 ===
MethodChannel        ${mcStats.summary}   총 ${mcStats.total.inMilliseconds}ms
${nativeInterop.label.padRight(20)} ${niStats.summary}   총 ${niStats.total.inMilliseconds}ms
''');

    expect(mcStats.iterations, 2000);
    expect(niStats.iterations, 2000);
  });
}
