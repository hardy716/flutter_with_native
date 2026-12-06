/// 보안 저장소의 공통 계약.
///
/// 기능 #5 와 같은 Top-down 이지만 모든 메서드가 `@async` 다. 암복호화와
/// Keychain 접근은 밀리초 단위로 걸릴 수 있어서, 호출한 isolate 를 막으면
/// 안 되기 때문이다.
///
/// 그 결과 **Pigeon 이 생성하는 두 표면이 모두 `Future` 가 된다.**
/// 기능 #5 에서는 `SyncKeyValueStore` 가 성립했지만 여기서는 동기 변형
/// 자체가 존재하지 않는다. `@async` 는 동기 호출이라는 선택지를 없앤다.
abstract interface class SecureStorage {
  String get label;

  Future<void> write(String key, String value);

  Future<String?> read(String key);

  Future<bool> delete(String key);

  Future<int> deleteAll();
}
