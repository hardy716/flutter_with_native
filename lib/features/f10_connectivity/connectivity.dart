/// 연결 상태.
///
/// Pigeon 이 생성한 `NetworkStatus` 를 그대로 쓰지 않고 별도 enum 을 두는
/// 이유는, MethodChannel 구현도 같은 타입을 써야 비교가 성립하기 때문이다.
enum Connection {
  none,
  wifi,
  cellular,
  other;

  @override
  String toString() => switch (this) {
        Connection.none => '연결 없음',
        Connection.wifi => 'Wi-Fi',
        Connection.cellular => '셀룰러',
        Connection.other => '기타',
      };
}

/// 연결 상태 조회/감시의 공통 계약.
///
/// 이번 기능의 주제는 **네이티브 → Dart 역방향 호출**이다.
///
/// 기능 #8 에서 "Pigeon Native Interop 으로는 스트림을 만들 수 없다"고
/// 적었다. 그것은 `@EventChannelApi` 에 한정된 이야기다. `@FlutterApi` 는
/// 지원되므로, **네이티브가 Dart 메서드를 호출하는 형태**로는 값을 밀어
/// 넣을 수 있다.
///
/// 차이는 이렇다.
///
/// | | EventChannel | `@FlutterApi` |
/// |---|---|---|
/// | Dart 쪽 모양 | `Stream` | 콜백 인터페이스 구현 |
/// | 다중 구독 | 채널이 관리 | 직접 관리 |
/// | Pigeon NI 지원 | X | **O** |
/// | 타입 안전 | 없음 (`Object?`) | 있음 |
abstract interface class Connectivity {
  String get label;

  /// Dart 가 **유휴 상태일 때** 네이티브가 값을 밀어 넣을 수 있는가.
  ///
  /// 이 플래그 자체가 이번 기능의 결론이다. Pigeon Native Interop 의
  /// `@FlutterApi` 는 iOS 에서는 되고 Android 에서는 되지 않는다.
  /// 자세한 실험 결과는 docs/findings/f10-connectivity.md 참조.
  bool get pushesWhileIdle;

  /// 지금 상태를 한 번 읽는다.
  Future<Connection> current();

  /// 상태 변화를 받는다. 구독 직후 현재 상태가 한 번 온다.
  Stream<Connection> changes();
}
