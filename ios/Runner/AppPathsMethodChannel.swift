import Flutter
import UIKit

/// 디렉터리 경로 조회의 MethodChannel 구현.
enum AppPathsMethodChannel {
  private static let channelName = "flutter_with_native/app_paths"

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "read":
        result(read())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func read() -> [String: String] {
    let manager = FileManager.default
    return [
      "temporary": manager.temporaryDirectory.path,
      "appSupport": first(manager, .applicationSupportDirectory),
      "documents": first(manager, .documentDirectory),
    ]
  }

  private static func first(
    _ manager: FileManager,
    _ directory: FileManager.SearchPathDirectory
  ) -> String {
    return manager.urls(for: directory, in: .userDomainMask).first?.path ?? ""
  }
}
