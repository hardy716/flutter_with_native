import Flutter
import UIKit

/// 이미지 처리의 MethodChannel 구현 (비교용).
///
/// Pigeon 구현과 같은 `ImageProcessorImpl` 을 호출한다. 연산이 아니라
/// 경계 비용만 비교하기 위해서다.
///
/// MethodChannel 경로에서는 바이트가 `FlutterStandardTypedData` 로 들어오고
/// 나간다. Pigeon FFI 경로가 `[UInt8]` 을 그대로 주고받는 것과 대비된다.
enum ImageProcessorMethodChannel {
  private static let channelName = "flutter_with_native/image_processor"
  private static let impl = ImageProcessorImpl()

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard
        let args = call.arguments as? [String: Any],
        let typed = args["rgba"] as? FlutterStandardTypedData
      else {
        result(FlutterError(code: "bad-args", message: "rgba 가 필요합니다", details: nil))
        return
      }
      let bytes = [UInt8](typed.data)
      do {
        switch call.method {
        case "grayscale":
          result(FlutterStandardTypedData(bytes: Data(try impl.grayscale(rgba: bytes))))
        case "echoBytes":
          result(FlutterStandardTypedData(bytes: Data(try impl.echoBytes(data: bytes))))
        case "averageLuminance":
          result(try impl.averageLuminance(rgba: bytes))
        default:
          result(FlutterMethodNotImplemented)
        }
      } catch {
        result(FlutterError(code: "failed", message: "\(error)", details: nil))
      }
    }
  }
}
