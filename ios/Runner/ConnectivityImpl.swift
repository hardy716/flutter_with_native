import Flutter
import Foundation
import Network

/// Pigeon Native Interop 의 iOS 구현체 — 연결 상태.
///
/// Android 와 같은 제약을 받는다. `NWPathMonitor` 는 자신이 가진 큐에서
/// 콜백하므로, Dart 를 부르기 전에 **메인 큐로 넘겨야 한다.**
///
/// 공식 가이드:
///   "Synchronous callbacks into Dart are isolate-local and must be invoked
///    from the isolate that registered them."
final class ConnectivityImpl: NSObject, ConnectivityApi {
  private let registrar: FlutterPluginRegistrar
  private let monitor = NWPathMonitor()
  private let queue = DispatchQueue(label: "flutter_with_native.connectivity")
  private var monitoring = false
  private var latest: NetworkStatus = .none

  init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    super.init()
    // 현재 상태를 알기 위해 감시는 항상 돌려 둔다. Dart 로의 통지만
    // startMonitoring 이후에 한다.
    monitor.pathUpdateHandler = { [weak self] path in
      guard let self else { return }
      let status = Self.status(of: path)
      self.latest = status
      guard self.monitoring else { return }
      DispatchQueue.main.async {
        try? ConnectivityEventsRegistrar
          .getInstance(registrar: self.registrar)?
          .onStatusChanged(status: status)
      }
    }
    monitor.start(queue: queue)
  }

  func current() throws -> NetworkStatus {
    return latest
  }

  func startMonitoring() throws {
    monitoring = true
    // 시작 직후 현재 상태를 한 번 보낸다.
    let status = latest
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      try? ConnectivityEventsRegistrar
        .getInstance(registrar: self.registrar)?
        .onStatusChanged(status: status)
    }
  }

  func stopMonitoring() throws {
    monitoring = false
  }

  private static func status(of path: NWPath) -> NetworkStatus {
    guard path.status == .satisfied else { return .none }
    if path.usesInterfaceType(.wifi) { return .wifi }
    if path.usesInterfaceType(.cellular) { return .cellular }
    if path.usesInterfaceType(.wiredEthernet) || path.usesInterfaceType(.other) {
      return .other
    }
    return .other
  }
}
