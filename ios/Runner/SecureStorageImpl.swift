import Foundation
import Security

/// Pigeon Native Interop 의 iOS 구현체 — Keychain 기반.
///
/// Android 가 Keystore 로 키를 보관하고 직접 암복호화하는 것과 달리, iOS 는
/// Keychain 자체가 저장과 보호를 함께 해준다. 같은 Dart 계약 뒤에 전혀 다른
/// 구조가 들어가는 셈이다 — Top-down 이 가리는 것이 바로 이 차이다.
///
/// `@async` 덕분에 생성된 프로토콜이 `async throws` 라서, Keychain 호출을
/// 백그라운드로 넘길 수 있다. Keychain 접근은 기기 잠금 상태나 생체 인증에
/// 따라 수십 밀리초가 걸릴 수 있다.
final class SecureStorageImpl: NSObject, SecureStorageApi {
  private static let service = "flutter_with_native.secure"

  private func query(_ key: String? = nil) -> [String: Any] {
    var q: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: Self.service,
    ]
    if let key {
      q[kSecAttrAccount as String] = key
    }
    return q
  }

  func write(key: String, value: String) async throws {
    try await Self.offMainThread {
      SecItemDelete(self.query(key) as CFDictionary)

      var attributes = self.query(key)
      attributes[kSecValueData as String] = Data(value.utf8)
      // 기기가 잠금 해제된 적이 있어야 접근 가능. 백업으로 옮겨가지 않는다.
      attributes[kSecAttrAccessible as String] =
        kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

      let status = SecItemAdd(attributes as CFDictionary, nil)
      guard status == errSecSuccess else {
        throw SecureStoragePigeonError(
          code: "keychain-write-failed",
          message: "SecItemAdd 실패 (OSStatus \(status))",
          details: nil
        )
      }
    }
  }

  func read(key: String) async throws -> String? {
    return try await Self.offMainThread {
      var q = self.query(key)
      q[kSecReturnData as String] = true
      q[kSecMatchLimit as String] = kSecMatchLimitOne

      var item: CFTypeRef?
      let status = SecItemCopyMatching(q as CFDictionary, &item)
      if status == errSecItemNotFound {
        return nil
      }
      guard status == errSecSuccess, let data = item as? Data else {
        throw SecureStoragePigeonError(
          code: "keychain-read-failed",
          message: "SecItemCopyMatching 실패 (OSStatus \(status))",
          details: nil
        )
      }
      return String(data: data, encoding: .utf8)
    }
  }

  func delete(key: String) async throws -> Bool {
    return try await Self.offMainThread {
      let status = SecItemDelete(self.query(key) as CFDictionary)
      if status == errSecItemNotFound {
        return false
      }
      guard status == errSecSuccess else {
        throw SecureStoragePigeonError(
          code: "keychain-delete-failed",
          message: "SecItemDelete 실패 (OSStatus \(status))",
          details: nil
        )
      }
      return true
    }
  }

  func deleteAll() async throws -> Int64 {
    return try await Self.offMainThread {
      // 지운 개수를 돌려줘야 하므로 먼저 센다.
      var q = self.query()
      q[kSecMatchLimit as String] = kSecMatchLimitAll
      q[kSecReturnAttributes as String] = true

      var items: CFTypeRef?
      let found = SecItemCopyMatching(q as CFDictionary, &items)
      let count: Int64
      if found == errSecSuccess, let array = items as? [[String: Any]] {
        count = Int64(array.count)
      } else {
        count = 0
      }

      let status = SecItemDelete(self.query() as CFDictionary)
      guard status == errSecSuccess || status == errSecItemNotFound else {
        throw SecureStoragePigeonError(
          code: "keychain-delete-all-failed",
          message: "SecItemDelete 실패 (OSStatus \(status))",
          details: nil
        )
      }
      return count
    }
  }

  /// Keychain 호출을 메인 스레드 밖으로 넘긴다.
  ///
  /// `@async` 로 생성된 `async throws` 시그니처가 있어야 이것이 가능하다.
  /// 동기 메서드였다면 호출한 Dart isolate 가 그대로 막혔을 것이다.
  private static func offMainThread<T: Sendable>(
    _ body: @escaping @Sendable () throws -> T
  ) async throws -> T {
    return try await withCheckedThrowingContinuation { continuation in
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          continuation.resume(returning: try body())
        } catch {
          continuation.resume(throwing: error)
        }
      }
    }
  }
}
