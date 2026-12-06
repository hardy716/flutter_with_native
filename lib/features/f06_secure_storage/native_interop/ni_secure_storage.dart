import '../../../gen/pigeon/secure_storage.g.dart';
import '../secure_storage.dart';

/// Pigeon Native Interop 기반 구현 (Top-down, `@async`).
///
/// 기능 #5 와 마찬가지로 플랫폼 분기가 없다. 네이티브 쪽 구조는 전혀
/// 다른데도(Android 는 Keystore + AES-GCM 직접 암복호화, iOS 는 Keychain
/// 위임) Dart 코드는 한 벌이다. Top-down 이 가리는 것이 이 차이다.
class PigeonSecureStorage implements SecureStorage {
  PigeonSecureStorage();

  /// `@async` 라서 이 표면도 Future 를 돌려준다. 기능 #5 처럼 동기 변형을
  /// 고를 수 없다.
  ///
  /// `late final` 은 공식 가이드 5.5 의 권고다 — 즉시 평가하면 main() 이전에
  /// 호출되어 Android 에서 "JNI is not initialized" 로 죽을 수 있다.
  late final SecureStorageApiForNativeInterop _api =
      SecureStorageApiForNativeInterop.getInstance()!;

  @override
  String get label => 'Pigeon NI (@async)';

  @override
  Future<void> write(String key, String value) => _api.write(key, value);

  @override
  Future<String?> read(String key) => _api.read(key);

  @override
  Future<bool> delete(String key) => _api.delete(key);

  @override
  Future<int> deleteAll() => _api.deleteAll();
}
