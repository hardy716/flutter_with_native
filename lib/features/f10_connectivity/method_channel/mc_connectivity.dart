import 'package:flutter/services.dart';

import '../connectivity.dart';

/// MethodChannel + EventChannel 기반 구현.
///
/// 상태 조회는 MethodChannel, 변화 감시는 EventChannel 이다. 전통적인
/// 조합이고 `connectivity_plus` 도 이 구조다.
///
/// Pigeon 쪽과 비교하면 **등록/해제를 내가 관리하지 않아도 된다**는 것이
/// 장점으로 드러난다. 구독자가 생기면 `onListen`, 사라지면 `onCancel` 이
/// 네이티브에서 불린다.
class MethodChannelConnectivity implements Connectivity {
  const MethodChannelConnectivity();

  static const MethodChannel _control = MethodChannel(
    'flutter_with_native/connectivity',
  );
  static const EventChannel _events = EventChannel(
    'flutter_with_native/connectivity/events',
  );

  @override
  String get label => 'MethodChannel + EventChannel';

  /// EventChannel 은 양 플랫폼 모두 유휴 중에도 밀어 넣는다. 엔진의
  /// 메시지 큐를 거치기 때문이다.
  @override
  bool get pushesWhileIdle => true;

  @override
  Future<Connection> current() async =>
      _parse(await _control.invokeMethod<int>('current'));

  @override
  Stream<Connection> changes() =>
      _events.receiveBroadcastStream().map((Object? e) => _parse(e as int?));

  static Connection _parse(int? raw) => switch (raw) {
        1 => Connection.wifi,
        2 => Connection.cellular,
        3 => Connection.other,
        _ => Connection.none,
      };
}
