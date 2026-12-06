import Flutter
import Foundation
import Network

/// 연결 상태의 MethodChannel + EventChannel 구현 (비교용).
enum ConnectivityMethodChannel {
  private static let control = "flutter_with_native/connectivity"
  private static let events = "flutter_with_native/connectivity/events"
  private static let shared = SharedMonitor()

  static func register(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: control, binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "current":
          result(shared.latest)
        default:
          result(FlutterMethodNotImplemented)
        }
      }

    FlutterEventChannel(name: events, binaryMessenger: messenger)
      .setStreamHandler(ConnectivityStreamHandler(shared: shared))
  }
}

/// 현재 상태를 항상 들고 있는 모니터. `current` 가 즉시 답할 수 있어야 한다.
final class SharedMonitor {
  private let monitor = NWPathMonitor()
  private let queue = DispatchQueue(label: "flutter_with_native.connectivity.mc")
  private(set) var latest: Int = 0
  var onChange: ((Int) -> Void)?

  init() {
    monitor.pathUpdateHandler = { [weak self] path in
      guard let self else { return }
      let raw = Self.raw(of: path)
      self.latest = raw
      // EventSink 는 플랫폼 스레드에서 불러야 한다.
      DispatchQueue.main.async { self.onChange?(raw) }
    }
    monitor.start(queue: queue)
  }

  static func raw(of path: NWPath) -> Int {
    guard path.status == .satisfied else { return 0 }
    if path.usesInterfaceType(.wifi) { return 1 }
    if path.usesInterfaceType(.cellular) { return 2 }
    return 3
  }
}

private class ConnectivityStreamHandler: NSObject, FlutterStreamHandler {
  private let shared: SharedMonitor

  init(shared: SharedMonitor) {
    self.shared = shared
  }

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    shared.onChange = { raw in events(raw) }
    // 구독 직후 현재 상태를 한 번 보낸다.
    let raw = shared.latest
    DispatchQueue.main.async { events(raw) }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    shared.onChange = nil
    return nil
  }
}
