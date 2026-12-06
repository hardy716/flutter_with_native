import 'package:material_ui/material_ui.dart';

import '../../shared/comparison_scaffold.dart';
import 'method_channel/mc_url_launcher.dart';
import 'native_interop/ni_url_launcher.dart';
import 'url_launcher.dart';

/// 기능 #4 — URL 열기 비교.
///
/// 주제는 **메인 스레드 제약**이다. 지금까지는 순수 조회라 어느 스레드에서
/// 불러도 상관없었다. UIKit과 Activity 전환은 다르다.
class UrlLauncherPage extends StatefulWidget {
  const UrlLauncherPage({super.key});

  static const String routeTitle = '#4 URL 열기';

  @override
  State<UrlLauncherPage> createState() => _UrlLauncherPageState();
}

class _UrlLauncherPageState extends State<UrlLauncherPage> {
  /// 확인해 볼 URL들. 마지막 것은 처리할 앱이 없어야 정상이다.
  static const List<String> _probes = <String>[
    'https://flutter.dev',
    'tel:+8215881588',
    'mailto:hello@example.com',
    'zzz-no-such-scheme://x',
  ];

  late final SyncUrlLauncher _nativeInterop = createNativeInteropUrlLauncher();
  static const UrlLauncher _methodChannel = MethodChannelUrlLauncher();

  @override
  Widget build(BuildContext context) {
    return ComparisonScaffold(
      title: UrlLauncherPage.routeTitle,
      description:
          '각 URL을 처리할 앱이 있는지 확인한다. 아래 "열어보기"는 실제로 '
          '외부 앱을 띄운다. Bottom-up 쪽은 호출한 isolate의 스레드에서 '
          '그대로 실행되므로, iOS에서는 메인 스레드인지가 중요해진다.',
      entries: <ComparisonEntry>[
        ComparisonEntry(
          label: _methodChannel.label,
          approach: ApproachKind.methodChannel,
          note: '핸들러가 항상 플랫폼 스레드에서 실행된다. 스레드를 신경 쓸 일이 없다.',
          run: () async {
            final List<String> lines = <String>[];
            for (final String url in _probes) {
              lines.add('${await _methodChannel.canOpen(url) ? "O" : "X"}  $url');
            }
            return lines.join('\n');
          },
        ),
        ComparisonEntry(
          label: '${_nativeInterop.label} (동기)',
          approach: ApproachKind.bottomUp,
          note:
              'iOS는 UIApplication이 메인 스레드 전용이다. 루트 isolate는 '
              '플랫폼 스레드에서 돌기 때문에 여기서는 안전하지만, 백그라운드 '
              'isolate에서 부르면 UIKit을 잘못된 스레드에서 건드리게 된다.',
          run: () async {
            final List<String> lines = <String>[];
            for (final String url in _probes) {
              lines.add('${_nativeInterop.canOpenSync(url) ? "O" : "X"}  $url');
            }
            return lines.join('\n');
          },
        ),
      ],
    );
  }
}
