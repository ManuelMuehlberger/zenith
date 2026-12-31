import Flutter
import UIKit
import UniformTypeIdentifiers

/// The other end of lib/services/sync/phone_folders.dart: folders that the
/// person picked in Files. They need no entitlement.
@MainActor
final class FolderBridge: NSObject, UIDocumentPickerDelegate {
  static let shared = FolderBridge()

  private var channel: FlutterMethodChannel?
  private var picked: FlutterResult?

  /// Reading can wait for a download, and must not hold up the app.
  private let queue = DispatchQueue(
    label: "zenith.folders", qos: .utility, attributes: .concurrent)

  func connect(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "zenith/folders", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(FlutterMethodNotImplemented) }
      if call.method == "pick" { return self.pick(result) }
      guard let work = Self.workOf(call) else { return result(FlutterMethodNotImplemented) }
      self.queue.async {
        let answer: Any?
        do {
          answer = try work()
        } catch {
          let code = PhoneFolder.problem(of: error).rawValue
          answer = FlutterError(code: code, message: nil, details: nil)
        }
        DispatchQueue.main.async { result(answer) }
      }
    }
    self.channel = channel
  }

  private nonisolated static func workOf(_ call: FlutterMethodCall) -> (() throws -> Any?)? {
    let sent = call.arguments as? [String: String]
    guard let bookmark = sent?["bookmark"].flatMap({ Data(base64Encoded: $0) }) else { return nil }
    switch (call.method, sent?["name"], sent?["path"]) {
    case ("list", _, _):
      return {
        try PhoneFolder.open(bookmark) { folder, renewed in
          [
            "files": try folder.list().mapValues { $0 ?? NSNull() as Any },
            "isCloud": folder.isCloud,
            "renewed": renewed?.base64EncodedString() ?? NSNull() as Any,
          ] as [String: Any]
        }
      }
    case ("read", let name?, let path?):
      return { try PhoneFolder.open(bookmark) { folder, _ in try folder.read(name, to: path) }; return nil }
    case ("write", let name?, let path?):
      return { try PhoneFolder.open(bookmark) { folder, _ in try folder.write(name, from: path) }; return nil }
    case ("delete", let name?, _):
      return { try PhoneFolder.open(bookmark) { folder, _ in try folder.delete(name) }; return nil }
    default: return nil
    }
  }

  private func pick(_ result: @escaping FlutterResult) {
    guard let below = Self.topmost else {
      return result(FlutterError(code: "strange", message: nil, details: nil))
    }
    answer(nil)
    picked = result
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
    picker.delegate = self
    below.present(picker, animated: true)
  }

  private static var topmost: UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    var top = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
    while let above = top?.presentedViewController { top = above }
    return top
  }

  private func answer(_ value: Any?) {
    picked?(value)
    picked = nil
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let url = urls.first else { return answer(nil) }
    let isOpen = url.startAccessingSecurityScopedResource()
    defer { if isOpen { url.stopAccessingSecurityScopedResource() } }
    do {
      let bookmark = try PhoneFolder.bookmarkOf(url)
      let name = try? url.resourceValues(forKeys: [.localizedNameKey]).localizedName
      answer(["name": name ?? url.lastPathComponent, "bookmark": bookmark.base64EncodedString()])
    } catch {
      let code = PhoneFolder.problem(of: error).rawValue
      answer(FlutterError(code: code, message: nil, details: nil))
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    answer(nil)
  }
}
