import AVFoundation
import Flutter
import UIKit

/// 권한 조회/요청의 MethodChannel 구현.
///
/// iOS 에서는 Bottom-up 과 능력 차이가 없다. `requestAccess` 가 완료 핸들러를
/// 주기 때문에 어느 방식이든 결과를 받을 수 있다. 차이가 나는 쪽은 Android 다.
enum PermissionsMethodChannel {
  private static let channelName = "flutter_with_native/permissions"

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "check":
        result(name(of: AVCaptureDevice.authorizationStatus(for: .video)))
      case "request":
        AVCaptureDevice.requestAccess(for: .video) { granted in
          // 완료 핸들러는 임의의 큐에서 불린다. FlutterResult 는 플랫폼
          // 스레드에서 호출해야 하므로 메인으로 넘긴다.
          DispatchQueue.main.async {
            result(granted ? "granted" : "denied")
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func name(of status: AVAuthorizationStatus) -> String {
    switch status {
    case .authorized: return "granted"
    case .notDetermined: return "notDetermined"
    default: return "denied"
    }
  }
}
