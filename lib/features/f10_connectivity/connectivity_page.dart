import 'package:material_ui/material_ui.dart';

import '../../shared/comparison_scaffold.dart';
import 'connectivity.dart';
import 'method_channel/mc_connectivity.dart';
import 'native_interop/ni_connectivity.dart';

/// 기능 #10 — 연결 상태 (네이티브 → Dart 역방향 호출).
class ConnectivityPage extends StatefulWidget {
  const ConnectivityPage({super.key});

  static const String routeTitle = '#10 연결 상태';

  @override
  State<ConnectivityPage> createState() => _ConnectivityPageState();
}

class _ConnectivityPageState extends State<ConnectivityPage> {
  static const Connectivity _methodChannel = MethodChannelConnectivity();
  late final Connectivity _pigeon = PigeonConnectivity();

  static Future<String> _probe(Connectivity impl) async {
    final Connection now = await impl.current();
    final List<Connection> pushed = await impl
        .changes()
        .take(1)
        .timeout(const Duration(seconds: 3), onTimeout: (sink) => sink.close())
        .toList();
    return 'current(): $now\n'
        '구독 직후 수신: ${pushed.isEmpty ? "없음" : pushed.first}';
  }

  @override
  Widget build(BuildContext context) {
    return ComparisonScaffold(
      title: ConnectivityPage.routeTitle,
      description:
          '연결 상태를 읽고, 변화를 네이티브에서 Dart로 밀어 넣는다. '
          '기능 #8에서 Pigeon NI는 @EventChannelApi를 못 쓴다고 했는데, '
          '@FlutterApi는 지원된다. 밀어 넣는 것 자체가 불가능한 게 아니라 '
          'EventChannel이라는 형태가 안 되는 것이다.',
      entries: <ComparisonEntry>[
        ComparisonEntry(
          label: _methodChannel.label,
          approach: ApproachKind.methodChannel,
          note:
              '구독자 생명주기를 채널이 관리한다. onListen/onCancel이 '
              '네이티브에서 자동으로 불린다.',
          run: () => _probe(_methodChannel),
        ),
        ComparisonEntry(
          label: _pigeon.label,
          approach: ApproachKind.topDown,
          note:
              '네이티브가 Dart 메서드를 직접 호출한다. 대신 setUp(api) / '
              'setUp(null) 등록·해제를 내가 관리해야 한다. 네이티브는 '
              '반드시 메인 스레드로 넘긴 뒤 호출해야 한다.',
          run: () => _probe(_pigeon),
        ),
      ],
    );
  }
}
