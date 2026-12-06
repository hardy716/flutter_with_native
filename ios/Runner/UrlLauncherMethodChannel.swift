import Flutter
import UIKit

/// URL 열기의 MethodChannel 구현.
///
/// `UIApplication` 은 메인 스레드 전용이지만, 이 핸들러는 항상 메인 스레드에서
/// 호출되므로 따로 디스패치할 필요가 없다.
enum UrlLauncherMethodChannel {
  private static let channelName = "flutter_with_native/url_launcher"

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard
        let args = call.arguments as? [String: Any],
        let raw = args["url"] as? String
      else {
        result(FlutterError(code: "missing-url", message: "url 인자가 없습니다", details: nil))
        return
      }
      guard let url = URL(string: raw) else {
        result(false)
        return
      }
      switch call.method {
      case "canOpen":
        result(UIApplication.shared.canOpenURL(url))
      case "open":
        guard UIApplication.shared.canOpenURL(url) else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:]) { ok in result(ok) }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
