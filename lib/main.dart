import 'package:material_ui/material_ui.dart';

import 'features/f01_device_info/device_info_page.dart';
import 'features/f02_package_info/package_info_page.dart';
import 'features/f03_app_paths/app_paths_page.dart';
import 'features/f04_url_launcher/url_launcher_page.dart';
import 'features/f05_key_value_store/key_value_store_page.dart';
import 'features/f06_secure_storage/secure_storage_page.dart';
import 'features/f07_permissions/permissions_page.dart';
import 'features/f08_sensor_stream/sensor_stream_page.dart';
import 'features/f09_image_processor/image_processor_page.dart';
import 'features/f10_connectivity/connectivity_page.dart';

void main() {
  runApp(const FlutterWithNativeApp());
}

class FlutterWithNativeApp extends StatelessWidget {
  const FlutterWithNativeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter ↔ Native',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      home: const FeatureListPage(),
    );
  }
}

/// 구현한 기능 목록. 각 항목이 두 방식을 나란히 비교하는 페이지로 이어진다.
class FeatureListPage extends StatelessWidget {
  const FeatureListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final features = <({String title, String subtitle, WidgetBuilder build})>[
      (
        title: DeviceInfoPage.routeTitle,
        subtitle: 'Bottom-up · android.os.Build / UIDevice',
        build: (_) => const DeviceInfoPage(),
      ),
      (
        title: PackageInfoPage.routeTitle,
        subtitle: 'Bottom-up · Context/PackageManager / NSBundle',
        build: (_) => const PackageInfoPage(),
      ),
      (
        title: AppPathsPage.routeTitle,
        subtitle: 'Bottom-up · java.io.File / NSFileManager',
        build: (_) => const AppPathsPage(),
      ),
      (
        title: UrlLauncherPage.routeTitle,
        subtitle: 'Bottom-up · Intent / UIApplication (메인 스레드 제약)',
        build: (_) => const UrlLauncherPage(),
      ),
      (
        title: KeyValueStorePage.routeTitle,
        subtitle: 'Top-down · Pigeon Native Interop (Preview)',
        build: (_) => const KeyValueStorePage(),
      ),
      (
        title: SecureStoragePage.routeTitle,
        subtitle: 'Top-down · Keystore / Keychain (@async)',
        build: (_) => const SecureStoragePage(),
      ),
      (
        title: PermissionsPage.routeTitle,
        subtitle: 'Bottom-up 한계 · Activity 콜백을 잡을 수 없다',
        build: (_) => const PermissionsPage(),
      ),
      (
        title: SensorStreamPage.routeTitle,
        subtitle: 'Pigeon NI 불가 · EventChannel vs Bottom-up',
        build: (_) => const SensorStreamPage(),
      ),
      (
        title: ImageProcessorPage.routeTitle,
        subtitle: 'Top-down · 대용량 Uint8List + Background Isolate',
        build: (_) => const ImageProcessorPage(),
      ),
      (
        title: ConnectivityPage.routeTitle,
        subtitle: 'Top-down · @FlutterApi (네이티브 → Dart)',
        build: (_) => const ConnectivityPage(),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Flutter ↔ Native')),
      body: ListView.separated(
        itemCount: features.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final feature = features[index];
          return ListTile(
            title: Text(feature.title),
            subtitle: Text(feature.subtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: feature.build),
            ),
          );
        },
      ),
    );
  }
}
