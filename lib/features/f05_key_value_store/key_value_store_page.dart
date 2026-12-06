import 'package:material_ui/material_ui.dart';

import '../../shared/comparison_scaffold.dart';
import 'key_value_store.dart';
import 'method_channel/mc_key_value_store.dart';
import 'native_interop/ni_key_value_store.dart';

/// 기능 #5 — 키-값 저장소 비교 (Top-down 첫 사례).
class KeyValueStorePage extends StatefulWidget {
  const KeyValueStorePage({super.key});

  static const String routeTitle = '#5 키-값 저장소';

  @override
  State<KeyValueStorePage> createState() => _KeyValueStorePageState();
}

class _KeyValueStorePageState extends State<KeyValueStorePage> {
  static const KeyValueStore _methodChannel = MethodChannelKeyValueStore();
  late final SyncKeyValueStore _pigeon = PigeonKeyValueStore();

  /// 쓰기 → 읽기 → 키 목록 → 삭제를 한 번 돌리고 결과를 요약한다.
  static Future<String> _roundTrip(KeyValueStore store, String tag) async {
    final String key = 'probe.$tag';
    await store.setString(key, 'hello-$tag');
    final String? read = await store.getString(key);
    final List<String> keys = await store.keys();
    final bool removed = await store.remove(key);
    return 'set→get: $read\nkeys: ${keys.length}개\nremove: $removed';
  }

  static String _roundTripSync(SyncKeyValueStore store, String tag) {
    final String key = 'probe.$tag';
    store.setStringSync(key, 'hello-$tag');
    final String? read = store.getStringSync(key);
    final List<String> keys = store.keysSync();
    final bool removed = store.removeSync(key);
    return 'set→get: $read\nkeys: ${keys.length}개\nremove: $removed';
  }

  @override
  Widget build(BuildContext context) {
    return ComparisonScaffold(
      title: KeyValueStorePage.routeTitle,
      description:
          'SharedPreferences(Android) / UserDefaults(iOS)에 값을 쓰고 읽는다. '
          '지금까지와 달리 Top-down 방식이다 — Dart 계약을 먼저 정하고 '
          'Kotlin·Swift 구현체를 직접 작성했다. 대신 Dart 쪽에는 플랫폼 '
          '분기도 JNI 참조 해제도 없다.',
      entries: <ComparisonEntry>[
        ComparisonEntry(
          label: _methodChannel.label,
          approach: ApproachKind.methodChannel,
          note:
              '메서드 이름과 인자 키가 전부 문자열이다. 네이티브에서 키 '
              '이름을 바꿔도 컴파일은 통과하고 런타임에 터진다.',
          run: () => _roundTrip(_methodChannel, 'mc'),
        ),
        ComparisonEntry(
          label: '${_pigeon.label} (Future 표면)',
          approach: ApproachKind.topDown,
          note:
              'createWithNativeInteropApi()가 돌려주는 표면. 전송은 JNI/FFI '
              '직접 호출이지만 API는 Future를 유지한다. 이름과 달리 동기가 '
              '아니다.',
          run: () => _roundTrip(_pigeon, 'pigeon-async'),
        ),
        ComparisonEntry(
          label: '${_pigeon.label} (동기 표면)',
          approach: ApproachKind.topDown,
          note:
              'ForNativeInterop.getInstance()로 얻는 표면. 이쪽이 진짜 '
              '동기다. await가 전혀 없다.',
          run: () async => _roundTripSync(_pigeon, 'pigeon-sync'),
        ),
      ],
    );
  }
}
