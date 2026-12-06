import Flutter
import UIKit

/// 키-값 저장소의 MethodChannel 구현 (비교용).
///
/// Pigeon 구현과 같은 UserDefaults 키 접두사를 쓴다.
enum KeyValueStoreMethodChannel {
  private static let channelName = "flutter_with_native/key_value_store"
  private static let prefix = "flutter_with_native.kv."

  private static func storageKey(_ key: String) -> String { prefix + key }

  static func register(messenger: FlutterBinaryMessenger) {
    let defaults = UserDefaults.standard
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)

    channel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any]
      let key = args?["key"] as? String

      switch call.method {
      case "setString":
        guard let key, let value = args?["value"] as? String else {
          result(FlutterError(code: "bad-args", message: "key 와 value 가 필요합니다", details: nil))
          return
        }
        defaults.set(value, forKey: storageKey(key))
        result(nil)

      case "getString":
        guard let key else {
          result(FlutterError(code: "bad-args", message: "key 가 필요합니다", details: nil))
          return
        }
        result(defaults.string(forKey: storageKey(key)))

      case "remove":
        guard let key else {
          result(FlutterError(code: "bad-args", message: "key 가 필요합니다", details: nil))
          return
        }
        let full = storageKey(key)
        guard defaults.object(forKey: full) != nil else {
          result(false)
          return
        }
        defaults.removeObject(forKey: full)
        result(true)

      case "keys":
        result(
          defaults.dictionaryRepresentation().keys
            .filter { $0.hasPrefix(prefix) }
            .map { String($0.dropFirst(prefix.count)) }
        )

      case "clear":
        let matching = defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix(prefix) }
        matching.forEach { defaults.removeObject(forKey: $0) }
        result(Int64(matching.count))

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
