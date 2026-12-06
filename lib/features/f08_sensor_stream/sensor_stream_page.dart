import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../shared/comparison_scaffold.dart';
import 'method_channel/mc_sensor_stream.dart';
import 'native_interop/ni_sensor_stream.dart';
import 'sensor_stream.dart';

/// 기능 #8 — 가속도계 스트림 (Pigeon Native Interop 으로는 불가능).
class SensorStreamPage extends StatefulWidget {
  const SensorStreamPage({super.key});

  static const String routeTitle = '#8 센서 스트림';

  @override
  State<SensorStreamPage> createState() => _SensorStreamPageState();
}

class _SensorStreamPageState extends State<SensorStreamPage> {
  late final SensorStream _nativeInterop = createNativeInteropSensorStream();

  /// 스트림에서 몇 개를 받아보고 요약한다.
  static Future<String> _sample(SensorStream stream) async {
    if (!stream.isAvailable) {
      return '이 기기에 가속도계가 없습니다.\n'
          '(iOS 시뮬레이터에는 가속도계가 없습니다)';
    }
    final List<AccelerometerSample> got = await stream
        .samples()
        .take(5)
        .timeout(const Duration(seconds: 3), onTimeout: (sink) => sink.close())
        .toList();
    if (got.isEmpty) {
      return '샘플을 받지 못했습니다.';
    }
    return '${got.length}개 수신\n마지막: ${got.last}';
  }

  @override
  Widget build(BuildContext context) {
    return ComparisonScaffold(
      title: SensorStreamPage.routeTitle,
      description:
          '가속도계 샘플을 스트림으로 받는다. 이 기능은 Pigeon Native '
          'Interop으로 구현할 수 없다 — @EventChannelApi가 useJni/useFfi와 '
          '함께 쓰이면 생성 단계에서 거부된다. 따라서 선택지는 '
          'EventChannel이거나 Bottom-up 바인딩이다.',
      entries: <ComparisonEntry>[
        ComparisonEntry(
          label: 'EventChannel',
          approach: ApproachKind.methodChannel,
          note:
              'MethodChannel과 짝을 이루는 스트림 채널. 네이티브가 EventSink로 '
              '밀어 넣는다.',
          run: () async {
            final bool available =
                await EventChannelSensorStream.probeAvailability();
            return _sample(EventChannelSensorStream(isAvailable: available));
          },
        ),
        ComparisonEntry(
          label: _nativeInterop.label,
          approach: ApproachKind.bottomUp,
          note:
              'Android는 SensorEventListener.implement()로 Java 인터페이스를 '
              'Dart로 구현한다. 기능 #7과 달리 콜백 객체를 내가 넘기므로 '
              '가능하다. iOS는 CoreMotion을 폴링한다.',
          run: () => _sample(_nativeInterop),
        ),
        ComparisonEntry(
          label: 'Pigeon Native Interop',
          approach: ApproachKind.topDown,
          note:
              '생성 단계에서 거부된다. 스트림이 필요하면 useJni/useFfi 없는 '
              '별도 Pigeon 파일로 분리하거나 Bottom-up으로 가야 한다.',
          run: () async => '구현 불가\n\n'
              'Error: Kotlin JNI does not support event channels yet\n'
              '(in API "ProbeEvents"). Move them to a separate pigeon\n'
              'file that doesn\'t use Kotlin JNI.',
        ),
      ],
    );
  }
}
