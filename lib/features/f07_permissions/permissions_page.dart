import 'package:material_ui/material_ui.dart';

import '../../shared/comparison_scaffold.dart';
import 'method_channel/mc_permissions.dart';
import 'native_interop/ni_permissions.dart';
import 'permissions.dart';

/// 기능 #7 — 카메라 권한 (Bottom-up 의 한계).
class PermissionsPage extends StatefulWidget {
  const PermissionsPage({super.key});

  static const String routeTitle = '#7 권한 요청';

  @override
  State<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<PermissionsPage> {
  static const CameraPermission _methodChannel =
      MethodChannelCameraPermission();
  late final CameraPermission _nativeInterop =
      createNativeInteropCameraPermission();

  static Future<String> _describe(CameraPermission impl) async {
    final PermissionStatus status = await impl.check();
    final String observe =
        impl.canObserveRequestResult ? '받을 수 있음' : '받을 수 없음';
    return '현재 상태: $status\n요청 결과: $observe';
  }

  @override
  Widget build(BuildContext context) {
    return ComparisonScaffold(
      title: PermissionsPage.routeTitle,
      description:
          '카메라 권한 상태를 읽는다. 상태 조회는 양쪽 다 쉽지만, 권한을 '
          '요청했을 때 사용자의 응답을 받을 수 있느냐에서 갈린다. '
          'Android는 결과가 Activity.onRequestPermissionsResult로 돌아오고, '
          '그 콜백은 Kotlin 코드 없이는 잡을 수 없다.',
      entries: <ComparisonEntry>[
        ComparisonEntry(
          label: _methodChannel.label,
          approach: ApproachKind.methodChannel,
          note:
              'MainActivity가 onRequestPermissionsResult를 재정의해 핸들러로 '
              '넘긴다. 그래서 양 플랫폼 모두 결과를 받는다.',
          run: () => _describe(_methodChannel),
        ),
        ComparisonEntry(
          label: _nativeInterop.label,
          approach: ApproachKind.bottomUp,
          note:
              'iOS는 completionHandler 블록 덕분에 결과를 받는다. Android는 '
              '받을 방법이 없다 — 공식 permissions_plugin 데모도 이 지점에 '
              'TODO를 남겨 두었다.',
          run: () => _describe(_nativeInterop),
        ),
      ],
    );
  }
}
