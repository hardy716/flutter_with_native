import Flutter
import UIKit

/// 앱/패키지 정보 조회의 MethodChannel 구현.
///
/// iOS에서는 `Bundle.main`이 전역이라 Android의 Context 같은 문제가 없다.
/// Android와 iOS의 비대칭이 여기서 드러난다.
enum PackageInfoMethodChannel {
  private static let channelName = "flutter_with_native/package_info"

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
    let info = Bundle.main.infoDictionary ?? [:]
    // CFBundleDisplayName 은 설정하지 않으면 없다. CFBundleName 으로 폴백한다.
    let appName = (info["CFBundleDisplayName"] as? String)
      ?? (info["CFBundleName"] as? String)
      ?? ""
    return [
      "appName": appName,
      "packageName": Bundle.main.bundleIdentifier ?? "",
      "version": (info["CFBundleShortVersionString"] as? String) ?? "",
      "buildNumber": (info["CFBundleVersion"] as? String) ?? "",
    ]
  }
}
