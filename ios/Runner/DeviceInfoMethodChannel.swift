import Flutter
import UIKit

/// 기기 정보 조회의 MethodChannel 구현.
///
/// Android 쪽 구현과 마찬가지로 채널 이름과 메서드 이름을 문자열로 맞춘다.
/// Dart, Kotlin, Swift 세 곳에 같은 문자열이 흩어져 있고 이를 묶어주는
/// 타입은 없다.
enum DeviceInfoMethodChannel {
  private static let channelName = "flutter_with_native/device_info"

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "getModel":
        result(UIDevice.current.model)
      case "getOsVersion":
        result(UIDevice.current.systemVersion)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
