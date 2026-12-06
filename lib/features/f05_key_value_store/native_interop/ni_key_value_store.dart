import '../../../gen/pigeon/key_value_store.g.dart';
import '../key_value_store.dart';

/// Pigeon Native Interop 기반 구현 (Top-down).
///
/// **플랫폼 분기가 없다.** 기능 #1~#4 의 Bottom-up 구현은 모두
/// `ni_xxx_android.dart` / `ni_xxx_ios.dart` 로 나뉘고 `Platform.isAndroid`
/// 로 골라야 했다. 여기에는 그런 파일이 없다. Pigeon 이 양쪽 네이티브
/// 인터페이스를 같은 모양으로 생성했기 때문이다.
///
/// JNI 참조 해제도 없다. 생성 코드가 처리한다.
///
/// 그 대가는 네이티브 구현체다 — `KeyValueStoreImpl.kt` 와
/// `KeyValueStoreImpl.swift` 를 직접 작성했다.
class PigeonKeyValueStore implements SyncKeyValueStore {
  PigeonKeyValueStore();

  /// 동기 표면.
  ///
  /// Pigeon 은 Dart 표면을 **두 개** 생성한다. 이것이 native interop 전용
  /// 동기 API 다. `getInstance()` 로 얻는다.
  ///
  /// `late final` 이 중요하다. 공식 가이드 5.5 에 따르면, 이것을 생성자
  /// 초기화 목록에서 즉시 평가하면 플러그인 등록 시점(= main() 이전)에
  /// 호출되어 Android 에서 "JNI is not initialized" 로 죽을 수 있다.
  late final KeyValueStoreApiForNativeInterop _sync =
      KeyValueStoreApiForNativeInterop.getInstance()!;

  /// 포터블 표면.
  ///
  /// 전송은 JNI/FFI 로 하지만 API 는 Future 를 유지한다.
  /// `createWithNativeInteropApi()` 가 돌려주는 것이 이쪽이다 —
  /// 이름과 달리 동기 API 가 아니다.
  late final KeyValueStoreApi _async =
      KeyValueStoreApi.createWithNativeInteropApi();

  @override
  String get label => 'Pigeon Native Interop';

  // ---- 동기 표면 ----

  @override
  void setStringSync(String key, String value) => _sync.setString(key, value);

  @override
  String? getStringSync(String key) => _sync.getString(key);

  @override
  bool removeSync(String key) => _sync.remove(key);

  @override
  List<String> keysSync() => _sync.keys();

  @override
  int clearSync() => _sync.clear();

  // ---- Future 표면 ----

  @override
  Future<void> setString(String key, String value) =>
      _async.setString(key, value);

  @override
  Future<String?> getString(String key) => _async.getString(key);

  @override
  Future<bool> remove(String key) => _async.remove(key);

  @override
  Future<List<String>> keys() => _async.keys();

  @override
  Future<int> clear() => _async.clear();
}
