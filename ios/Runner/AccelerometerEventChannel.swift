import CoreMotion
import Flutter
import UIKit

/// 가속도계의 EventChannel 구현.
///
/// iOS 시뮬레이터에는 가속도계가 없다. `isAccelerometerAvailable` 이 false 를
/// 돌려주므로 그 경로도 함께 검증할 수 있다.
enum AccelerometerEventChannel {
  private static let events = "flutter_with_native/accelerometer"
  private static let control = "flutter_with_native/accelerometer/control"
  private static let motion = CMMotionManager()

  static func register(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: control, binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "isAvailable":
          result(motion.isAccelerometerAvailable)
        default:
          result(FlutterMethodNotImplemented)
        }
      }

    FlutterEventChannel(name: events, binaryMessenger: messenger)
      .setStreamHandler(AccelerometerStreamHandler())
  }
}

private class AccelerometerStreamHandler: NSObject, FlutterStreamHandler {
  private let motion = CMMotionManager()

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    guard motion.isAccelerometerAvailable else {
      // 시뮬레이터 경로. 스트림을 바로 닫는다.
      events(FlutterEndOfEventStream)
      return nil
    }
    motion.accelerometerUpdateInterval = 1.0 / 60.0
    motion.startAccelerometerUpdates(to: .main) { data, _ in
      guard let a = data?.acceleration else { return }
      events([a.x, a.y, a.z])
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    motion.stopAccelerometerUpdates()
    return nil
  }
}
