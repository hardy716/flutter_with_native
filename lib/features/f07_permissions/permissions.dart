/// 권한 상태.
enum PermissionStatus {
  /// 아직 묻지 않았다. 요청하면 시스템 다이얼로그가 뜬다.
  notDetermined,

  /// 허용됨.
  granted,

  /// 거부됨.
  denied;

  @override
  String toString() => switch (this) {
        PermissionStatus.notDetermined => '아직 묻지 않음',
        PermissionStatus.granted => '허용됨',
        PermissionStatus.denied => '거부됨',
      };
}

/// 카메라 권한 조회/요청의 공통 계약.
///
/// 이번 기능의 주제는 **콜백이 돌아올 곳**이다.
///
/// 상태를 *읽는* 것은 양쪽 플랫폼 모두 순수 조회라 Bottom-up 으로 쉽게 된다.
/// 하지만 권한을 *요청*하면 시스템 UI 가 뜨고, 사용자가 답한 결과는
/// Android 의 경우 `Activity.onRequestPermissionsResult` 로 돌아온다.
/// **그 콜백을 Dart 가 가로챌 방법이 Bottom-up 에는 없다.**
///
/// 공식 `permissions_plugin` 데모도 이 지점에서 멈춰 있다
/// (`// TODO: Flow to show UI to reshow perms dialog`).
///
/// 반면 iOS 는 `requestAccessForMediaType:completionHandler:` 가 완료 블록을
/// 받고, FFIgen 이 그 블록을 Dart 함수로 감싸 준다. **같은 Bottom-up 인데
/// 한쪽은 되고 한쪽은 안 된다.** 네이티브 API 가 콜백을 어떤 모양으로
/// 돌려주느냐에 달렸다.
abstract interface class CameraPermission {
  String get label;

  /// 현재 상태를 읽는다. 다이얼로그를 띄우지 않는다.
  Future<PermissionStatus> check();

  /// 권한을 요청한다.
  ///
  /// 결과를 관측할 수 있는 구현은 사용자가 답한 뒤의 상태를 돌려준다.
  /// 관측할 수 없는 구현은 `null` 을 돌려준다 — 요청은 띄웠지만 사용자가
  /// 무엇을 눌렀는지 알 수 없다는 뜻이다.
  Future<PermissionStatus?> request();

  /// 이 구현이 요청 결과를 직접 받을 수 있는가.
  ///
  /// 플랫폼마다 다르다는 것이 이번 기능의 결론이다.
  bool get canObserveRequestResult;
}
