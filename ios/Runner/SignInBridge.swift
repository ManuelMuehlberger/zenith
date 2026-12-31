import AuthenticationServices
import Flutter
import UIKit

/// The other end of lib/services/sync/sign_in_page.dart. The system shows the
/// page in its own browser, and hands the answer to this app alone, so the
/// scheme needs no entry in Info.plist.
///
/// https://developer.apple.com/documentation/authenticationservices/aswebauthenticationsession
@MainActor
final class SignInBridge: NSObject, ASWebAuthenticationPresentationContextProviding {
  static let shared = SignInBridge()

  private var channel: FlutterMethodChannel?
  private var session: ASWebAuthenticationSession?
  private var asked: FlutterResult?

  /// So that the end of an earlier page is not taken for that of this one.
  private var count = 0

  func connect(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "zenith/signIn", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      let sent = call.arguments as? [String: String]
      guard let self, call.method == "open",
        let page = sent?["page"].flatMap(URL.init), let scheme = sent?["scheme"]
      else { return result(FlutterMethodNotImplemented) }
      self.open(page, scheme, result)
    }
    self.channel = channel
  }

  private func open(_ page: URL, _ scheme: String, _ result: @escaping FlutterResult) {
    session?.cancel()
    finish(nil)
    asked = result
    count += 1
    let mine = count
    // No text of an error gets out, as errors get into the log.
    let failure = FlutterError(code: "signIn", message: nil, details: nil)
    let session = ASWebAuthenticationSession(url: page, callbackURLScheme: scheme) {
      [weak self] answer, error in
      let isClosed = (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin
      let answer = answer?.absoluteString
      DispatchQueue.main.async {
        guard let self, self.count == mine else { return }
        self.finish(answer ?? (isClosed ? nil : failure))
      }
    }
    session.presentationContextProvider = self
    self.session = session
    if !session.start() { finish(failure) }
  }

  private func finish(_ answer: Any?) {
    asked?(answer)
    asked = nil
  }

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    return scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? ASPresentationAnchor()
  }
}
