import 'package:material_ui/material_ui.dart';

import '../../shared/comparison_scaffold.dart';
import 'device_info.dart';
import 'method_channel/mc_device_info.dart';
import 'native_interop/ni_device_info.dart';

/// 기능 #1 — 기기 정보 조회 비교.
///
/// OS가 이미 제공하는 값만 읽으므로 네이티브 쪽 작업 자체는 사실상 없다.
/// 따라서 두 방식의 차이가 거의 그대로 "호출 경계를 넘는 비용"으로 드러난다.
class DeviceInfoPage extends StatelessWidget {
  const DeviceInfoPage({super.key});

  static const String routeTitle = '#1 기기 정보';

  @override
  Widget build(BuildContext context) {
    final SyncDeviceInfo nativeInterop = createNativeInteropDeviceInfo();

    return ComparisonScaffold(
      title: routeTitle,
      description:
          '모델명과 OS 버전을 읽는다. Android는 android.os.Build, '
          'iOS는 UIDevice를 사용한다. 값이 OS에 이미 있으므로 '
          'Bottom-up(JNIgen/FFIgen)이 적합한 기능이다.',
      entries: <ComparisonEntry>[
        ComparisonEntry(
          label: const MethodChannelDeviceInfo().label,
          approach: ApproachKind.methodChannel,
          note:
              '채널 이름과 메서드 이름이 Dart·Kotlin·Swift 세 곳에 문자열로 '
              '흩어져 있다. 네이티브 핸들러를 양쪽 다 작성해야 하고, '
              '반환 타입은 항상 Future다.',
          run: () => _readAsync(const MethodChannelDeviceInfo()),
        ),
        ComparisonEntry(
          label: '${nativeInterop.label} (동기)',
          approach: ApproachKind.bottomUp,
          note:
              '네이티브 코드를 한 줄도 쓰지 않았다. 생성된 바인딩이 OS API를 '
              '직접 호출한다. await 없이 값이 바로 돌아오지만, 그만큼 호출한 '
              'isolate가 그 시간 동안 멈춘다.',
          run: () async => _readSync(nativeInterop),
        ),
      ],
    );
  }

  /// MethodChannel 경로. 두 번의 호출이 모두 메시지 왕복이다.
  static Future<String> _readAsync(DeviceInfo impl) async {
    final List<String> values = await Future.wait(<Future<String>>[
      impl.getModel(),
      impl.getOsVersion(),
    ]);
    return DeviceInfoResult(model: values[0], osVersion: values[1]).toString();
  }

  /// Bottom-up 경로. await가 전혀 없다.
  static String _readSync(SyncDeviceInfo impl) {
    return DeviceInfoResult(
      model: impl.getModelSync(),
      osVersion: impl.getOsVersionSync(),
    ).toString();
  }
}
