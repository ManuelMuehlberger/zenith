import Flutter
import Security
import UIKit

/// The other end of lib/services/secret_store.dart: short texts in the keychain
/// that stay on this iPhone and are in no backup.
@MainActor
final class SecretBridge {
  static let shared = SecretBridge()

  /// Only the code gets out, as it gets into the log.
  private struct Failure: Error {
    let code: OSStatus
  }

  private let service = "zenith.secrets"
  private let installed = "secretsOfThisInstallation"
  private var channel: FlutterMethodChannel?

  func connect(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "zenith/secrets", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(FlutterMethodNotImplemented) }
      let sent = call.arguments as? [String: Any]
      do {
        try self.forgetEarlierInstallation()
        switch (call.method, sent?["name"] as? String) {
        case ("clear", _):
          try self.check(SecItemDelete(self.query() as CFDictionary), orMissing: true)
          result(nil)
        case ("read", let name?): result(try self.read(name))
        case ("write", let name?):
          try self.write(name, sent?["value"] as? String)
          result(nil)
        default: result(FlutterMethodNotImplemented)
        }
      } catch {
        let code = (error as? Failure)?.code ?? errSecInternalError
        result(FlutterError(code: "secrets", message: "\(code)", details: nil))
      }
    }
    self.channel = channel
  }

  /// The keychain outlives a deleted app, but not what the app remembers. That
  /// cannot be read before the iPhone was unlocked once, and must not look as
  /// if it were gone then.
  private func forgetEarlierInstallation() throws {
    let defaults = UserDefaults.standard
    if defaults.bool(forKey: installed) { return }
    guard UIApplication.shared.isProtectedDataAvailable else {
      throw Failure(code: errSecInteractionNotAllowed)
    }
    try check(SecItemDelete(query() as CFDictionary), orMissing: true)
    defaults.set(true, forKey: installed)
  }

  private func query(_ name: String? = nil) -> [CFString: Any] {
    var query: [CFString: Any] = [
      kSecClass: kSecClassGenericPassword,
      kSecAttrService: service,
      kSecUseDataProtectionKeychain: true,
    ]
    if let name { query[kSecAttrAccount] = name }
    return query
  }

  private func read(_ name: String) throws -> String? {
    var found: CFTypeRef?
    let asked = query(name).merging([kSecReturnData: true]) { $1 }
    let status = SecItemCopyMatching(asked as CFDictionary, &found)
    if status == errSecItemNotFound { return nil }
    try check(status)
    return (found as? Data).flatMap { String(data: $0, encoding: .utf8) }
  }

  private func write(_ name: String, _ value: String?) throws {
    guard let value else {
      return try check(SecItemDelete(query(name) as CFDictionary), orMissing: true)
    }
    let content: [CFString: Any] = [
      kSecValueData: Data(value.utf8),
      kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    let status = SecItemUpdate(query(name) as CFDictionary, content as CFDictionary)
    guard status == errSecItemNotFound else { return try check(status) }
    try check(SecItemAdd(query(name).merging(content) { $1 } as CFDictionary, nil))
  }

  private func check(_ status: OSStatus, orMissing: Bool = false) throws {
    if status == errSecSuccess || orMissing && status == errSecItemNotFound { return }
    throw Failure(code: status)
  }
}
