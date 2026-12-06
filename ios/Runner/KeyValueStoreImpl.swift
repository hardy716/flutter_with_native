import Foundation

/// Pigeon Native Interop 의 iOS 구현체.
///
/// Android 쪽과 같은 이유로 이 파일이 필요하다. Top-down 은 각 플랫폼의
/// 구현을 직접 작성하는 대신, Dart 코드를 한 벌로 유지한다.
///
/// 생성된 프로토콜(`KeyValueStoreApi`)은 `AnyObject` 를 따르므로 구현체는
/// 반드시 참조 타입(class)이어야 한다. 공식 가이드가 지적하는 제약이다 —
/// `unregister(api:registrar:)` 가 인스턴스를 동일성으로 찾기 때문이다.
final class KeyValueStoreImpl: NSObject, KeyValueStoreApi {
  private static let prefix = "flutter_with_native.kv."

  private let defaults = UserDefaults.standard

  private func storageKey(_ key: String) -> String {
    return Self.prefix + key
  }

  func setString(key: String, value: String) throws {
    defaults.set(value, forKey: storageKey(key))
  }

  func getString(key: String) throws -> String? {
    return defaults.string(forKey: storageKey(key))
  }

  func remove(key: String) throws -> Bool {
    let full = storageKey(key)
    guard defaults.object(forKey: full) != nil else {
      return false
    }
    defaults.removeObject(forKey: full)
    return true
  }

  func keys() throws -> [String] {
    return defaults.dictionaryRepresentation().keys
      .filter { $0.hasPrefix(Self.prefix) }
      .map { String($0.dropFirst(Self.prefix.count)) }
  }

  func clear() throws -> Int64 {
    let matching = defaults.dictionaryRepresentation().keys
      .filter { $0.hasPrefix(Self.prefix) }
    for key in matching {
      defaults.removeObject(forKey: key)
    }
    return Int64(matching.count)
  }
}
