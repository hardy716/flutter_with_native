/// URL 열기 기능의 공통 계약.
///
/// 이번 기능의 주제는 **메인 스레드 제약**이다.
///
/// 지금까지의 세 기능은 어느 스레드에서 호출하든 상관없는 순수 조회였다.
/// URL 열기는 다르다. iOS의 `UIApplication`은 UIKit 클래스이므로 반드시
/// 메인 스레드에서 호출해야 하고, Android의 `startActivity`도 Activity
/// 전환을 일으킨다.
///
/// MethodChannel에서는 이 문제가 드러나지 않는다. 메시지가 항상 플랫폼
/// 스레드에서 처리되기 때문이다. Direct Native Interop은 **호출한 스레드에서
/// 그대로 실행**되므로, 어느 isolate에서 부르는지가 곧 어느 OS 스레드에서
/// 실행되는지가 된다.
abstract interface class UrlLauncher {
  String get label;

  /// 이 URL을 처리할 수 있는 앱이 있는지 확인한다.
  Future<bool> canOpen(String url);

  /// URL을 연다. 처리할 앱이 없으면 false.
  Future<bool> open(String url);
}

/// 동기 호출이 가능한 구현이 추가로 따르는 계약.
abstract interface class SyncUrlLauncher implements UrlLauncher {
  bool canOpenSync(String url);

  bool openSync(String url);
}
