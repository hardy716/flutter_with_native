/// 키-값 저장소의 공통 계약.
///
/// 기능 #1~#4 는 Bottom-up(JNIgen/FFIgen)이었다. 이번 기능은
/// **Top-down(Pigeon Native Interop)** 이다. 방향이 반대다.
///
/// | | Bottom-up | Top-down |
/// |---|---|---|
/// | 출발점 | 이미 있는 네이티브 API | 내가 정의한 Dart 계약 |
/// | 네이티브 코드 | 안 씀 | 직접 씀 |
/// | Dart 코드 | 플랫폼별로 갈림 | 한 벌 |
///
/// SharedPreferences(Android) / UserDefaults(iOS) 는 OS 가 제공하지만,
/// 두 API 의 모양이 달라서 그대로 Dart 로 끌어올리면 쓰기 불편하다.
/// 공통 인터페이스를 정하고 양쪽을 맞추는 편이 낫다 — Top-down 이 맞는
/// 상황이다. 실제로 공식 `shared_preferences` 플러그인이 이 방식을 쓴다.
abstract interface class KeyValueStore {
  String get label;

  Future<void> setString(String key, String value);

  Future<String?> getString(String key);

  Future<bool> remove(String key);

  Future<List<String>> keys();

  Future<int> clear();
}

/// 동기 호출이 가능한 구현이 추가로 따르는 계약.
abstract interface class SyncKeyValueStore implements KeyValueStore {
  void setStringSync(String key, String value);

  String? getStringSync(String key);

  bool removeSync(String key);

  List<String> keysSync();

  int clearSync();
}
