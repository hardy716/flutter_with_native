import 'package:material_ui/material_ui.dart';

import '../../shared/comparison_scaffold.dart';
import 'native_interop/ni_secure_storage.dart';
import 'secure_storage.dart';

/// 기능 #6 — 보안 저장소 (Top-down, `@async`).
///
/// 이번 기능에는 MethodChannel 비교 구현을 두지 않았다. 기능 #5 에서
/// 두 방식의 보일러플레이트 차이를 이미 측정했고, 여기서 보려는 것은
/// `@async` 가 생성 코드를 어떻게 바꾸는지이기 때문이다.
class SecureStoragePage extends StatefulWidget {
  const SecureStoragePage({super.key});

  static const String routeTitle = '#6 보안 저장소';

  @override
  State<SecureStoragePage> createState() => _SecureStoragePageState();
}

class _SecureStoragePageState extends State<SecureStoragePage> {
  late final SecureStorage _store = PigeonSecureStorage();

  @override
  Widget build(BuildContext context) {
    return ComparisonScaffold(
      title: SecureStoragePage.routeTitle,
      description:
          'Android는 Keystore에 둔 AES-256-GCM 키로 직접 암복호화하고, '
          'iOS는 Keychain에 위임한다. 네이티브 구조가 전혀 다른데도 Dart '
          '코드는 한 벌이다. 모든 메서드가 @async라서 네이티브가 '
          'Dispatchers.IO / DispatchQueue.global로 넘길 수 있다.',
      entries: <ComparisonEntry>[
        ComparisonEntry(
          label: _store.label,
          approach: ApproachKind.topDown,
          note:
              '@async를 붙이면 Kotlin suspend / Swift async throws가 생성된다. '
              '대신 동기 표면이 사라진다 — ForNativeInterop도 Future를 '
              '돌려준다.',
          run: () async {
            const String key = 'probe.secret';
            await _store.write(key, 'top-secret-value');
            final String? read = await _store.read(key);
            final bool deleted = await _store.delete(key);
            final int remaining = await _store.deleteAll();
            return 'write→read: $read\n'
                'delete: $deleted\n'
                'deleteAll: $remaining개 정리';
          },
        ),
      ],
    );
  }
}
