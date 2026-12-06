import 'package:material_ui/material_ui.dart';

import '../../shared/comparison_scaffold.dart';
import 'app_paths.dart';
import 'method_channel/mc_app_paths.dart';
import 'native_interop/ni_app_paths.dart';

/// 기능 #3 — 디렉터리 경로 조회 비교.
///
/// 주제는 **객체 반환값의 생명주기**다. 네이티브가 문자열이 아니라 객체
/// (`java.io.File`, `NSURL`)를 돌려주고, 거기서 다시 값을 꺼내야 한다.
class AppPathsPage extends StatelessWidget {
  const AppPathsPage({super.key});

  static const String routeTitle = '#3 파일 경로';

  @override
  Widget build(BuildContext context) {
    final SyncAppPaths nativeInterop = createNativeInteropAppPaths();

    return ComparisonScaffold(
      title: routeTitle,
      description:
          '캐시·지원·문서 디렉터리 경로를 읽는다. 네이티브가 문자열이 아니라 '
          '객체(java.io.File / NSURL)를 돌려주므로, Bottom-up 쪽은 호출당 '
          'JNI 참조가 두 개씩 생긴다.',
      entries: <ComparisonEntry>[
        ComparisonEntry(
          label: const MethodChannelAppPaths().label,
          approach: ApproachKind.methodChannel,
          note:
              'Kotlin/Swift 쪽에서는 File·URL 객체의 수명을 신경 쓸 필요가 '
              '없다. 각 런타임의 GC/ARC가 처리한다.',
          run: () async => (await const MethodChannelAppPaths().read()).toString(),
        ),
        ComparisonEntry(
          label: '${nativeInterop.label} (동기)',
          approach: ApproachKind.bottomUp,
          note:
              'Android는 File 객체와 경로 문자열을 각각 해제해야 한다. '
              'iOS는 NSFileManager 바인딩을 생성해야 했고, 그 과정에서 '
              'FFIgen이 apple_bindings.m을 함께 만들었다.',
          run: () async => nativeInterop.readSync().toString(),
        ),
      ],
    );
  }
}
