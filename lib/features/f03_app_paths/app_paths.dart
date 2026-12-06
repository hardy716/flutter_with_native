/// 앱이 쓸 수 있는 디렉터리 경로 세 가지.
///
/// 플랫폼마다 대응하는 개념이 정확히 같지는 않다. `path_provider`도 내부에서
/// 아래와 비슷한 매핑을 한다.
///
/// | | Android | iOS |
/// |---|---|---|
/// | [temporary] | `Context.getCacheDir()` | `NSFileManager.temporaryDirectory` |
/// | [appSupport] | `Context.getFilesDir()` | `NSApplicationSupportDirectory` |
/// | [documents] | `Context.getDataDir()` | `NSDocumentDirectory` |
class AppPathsResult {
  const AppPathsResult({
    required this.temporary,
    required this.appSupport,
    required this.documents,
  });

  /// OS가 공간이 부족하면 지울 수 있는 캐시 영역.
  final String temporary;

  /// 앱이 만든 파일 중 사용자에게 보이지 않아도 되는 것.
  final String appSupport;

  /// 앱의 주 데이터 영역.
  final String documents;

  @override
  String toString() =>
      'temporary:  $temporary\nappSupport: $appSupport\ndocuments:  $documents';

  @override
  bool operator ==(Object other) =>
      other is AppPathsResult &&
      other.temporary == temporary &&
      other.appSupport == appSupport &&
      other.documents == documents;

  @override
  int get hashCode => Object.hash(temporary, appSupport, documents);
}

/// 디렉터리 경로 조회의 공통 계약.
abstract interface class AppPaths {
  String get label;

  Future<AppPathsResult> read();
}

/// 동기 호출이 가능한 구현이 추가로 따르는 계약.
abstract interface class SyncAppPaths implements AppPaths {
  AppPathsResult readSync();
}
