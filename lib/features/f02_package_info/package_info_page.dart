import 'package:material_ui/material_ui.dart';

import '../../shared/comparison_scaffold.dart';
import 'method_channel/mc_package_info.dart';
import 'native_interop/ni_package_info.dart';
import 'package_info.dart';

/// 기능 #2 — 앱/패키지 정보 조회 비교.
///
/// 기능 #1과의 차이는 두 가지다.
///
/// 1. **Android에서 Context가 필요하다.** MethodChannel은 핸들러가 Activity
///    안에 있어 거저 얻지만, Bottom-up은 `androidApplicationContext`로
///    직접 구해야 한다.
/// 2. **한 번의 호출로 네 개의 값을 가져온다.** 호출 횟수를 맞췄으므로
///    경계 비용 차이가 기능 #1보다 작게 나타난다.
class PackageInfoPage extends StatelessWidget {
  const PackageInfoPage({super.key});

  static const String routeTitle = '#2 앱/패키지 정보';

  @override
  Widget build(BuildContext context) {
    final SyncAppPackageInfo nativeInterop = createNativeInteropPackageInfo();

    return ComparisonScaffold(
      title: routeTitle,
      description:
          '앱 이름, 패키지명, 버전, 빌드 번호를 한 번에 읽는다. '
          'Android는 Context → PackageManager 경로가 필요하고, '
          'iOS는 NSBundle.main 하나면 된다.',
      entries: <ComparisonEntry>[
        ComparisonEntry(
          label: const MethodChannelPackageInfo().label,
          approach: ApproachKind.methodChannel,
          note:
              '네 값을 Map으로 받는다. 키 이름에 대한 타입 보장이 없어서 '
              '네이티브가 키를 바꿔도 런타임에야 null로 드러난다.',
          run: () async => (await const MethodChannelPackageInfo().read())
              .toString(),
        ),
        ComparisonEntry(
          label: '${nativeInterop.label} (동기)',
          approach: ApproachKind.bottomUp,
          note:
              'Kotlin/Swift 코드는 여전히 0줄이다. 다만 Android 쪽은 해제해야 '
              '할 JNI 객체가 여섯 개라 using() 블록이 필수다.',
          run: () async => nativeInterop.readSync().toString(),
        ),
      ],
    );
  }
}
