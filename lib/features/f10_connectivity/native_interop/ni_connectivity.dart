import 'dart:async';

import '../../../gen/pigeon/connectivity.g.dart' as pigeon;
import '../connectivity.dart';

/// Pigeon Native Interop 기반 구현 (Top-down, 양방향).
///
/// `@FlutterApi` 로 생성된 `ConnectivityEvents` 를 Dart 쪽에서 구현해
/// 등록한다. 네이티브가 그 인스턴스를 찾아 메서드를 호출한다.
///
/// 등록/해제가 수동이라는 점이 EventChannel 과 다르다. EventChannel 은
/// 구독자가 생기고 사라지는 것을 채널이 관리해 주지만, 여기서는
/// `setUp(api)` / `setUp(null)` 을 내가 불러야 한다.
class PigeonConnectivity implements Connectivity {
  PigeonConnectivity();

  late final pigeon.ConnectivityApiForNativeInterop _host =
      pigeon.ConnectivityApiForNativeInterop.getInstance()!;

  @override
  String get label => 'Pigeon NI (@FlutterApi)';

  /// 양 플랫폼 모두 true.
  ///
  /// 한때 Android 에서는 false 라고 적어 두었는데 **틀렸다.** 실제 앱에서는
  /// Dart 가 유휴 상태일 때도 정상 전달된다 (logcat 으로 확인).
  ///
  /// 그렇게 오해한 이유는 `integration_test` 하네스 때문이다. 테스트 본문은
  /// flutter_test 가 만든 zone 에서 돌고, 유휴 중 도착하는 JNI 콜백은 다른
  /// zone 으로 들어온다. 그 상태에서 `StreamController.add` 로 넘긴 이벤트가
  /// 테스트의 `await` 중에 배수되지 않아, 스트림이 조용해 보인다.
  /// `Timer.run` 으로 감싸면 테스트에서도 전달된다.
  ///
  /// 자세한 조사 기록은 `upstream/pigeon-jni-flutterapi` 브랜치의
  /// `repro/README.md` 참조.
  @override
  bool get pushesWhileIdle => true;

  @override
  Future<Connection> current() async => _toConnection(_host.current());

  @override
  Stream<Connection> changes() {
    late final StreamController<Connection> controller;

    void start() {
      // Dart 구현을 등록한다. 네이티브가 이 인스턴스를 찾아 호출한다.
      pigeon.ConnectivityEvents.setUp(
        _EventsSink((Connection status) {
          if (!controller.isClosed) {
            controller.add(status);
          }
        }),
      );
      _host.startMonitoring();
    }

    void stop() {
      _host.stopMonitoring();
      // 해제하지 않으면 isolate 가 사라진 뒤에도 네이티브 메모리에 등록이
      // 남는다. 공식 가이드가 "Stale @FlutterApi registrations" 로 경고하는
      // 상황이다 — Dart 에는 isolate 종료 훅이 없다.
      pigeon.ConnectivityEvents.setUp(null);
    }

    controller = StreamController<Connection>(onListen: start, onCancel: stop);
    return controller.stream;
  }

  static Connection _toConnection(pigeon.NetworkStatus status) =>
      switch (status) {
        pigeon.NetworkStatus.none => Connection.none,
        pigeon.NetworkStatus.wifi => Connection.wifi,
        pigeon.NetworkStatus.cellular => Connection.cellular,
        pigeon.NetworkStatus.other => Connection.other,
      };
}

/// 네이티브가 호출할 Dart 구현.
class _EventsSink implements pigeon.ConnectivityEvents {
  _EventsSink(this._onStatus);

  final void Function(Connection) _onStatus;

  @override
  void onStatusChanged(pigeon.NetworkStatus status) =>
      _onStatus(PigeonConnectivity._toConnection(status));
}
