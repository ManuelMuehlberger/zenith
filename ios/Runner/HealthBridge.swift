import Flutter
import HealthKit

/// The other end of lib/services/health_bridge.dart: the body weights in Apple
/// Health.
@MainActor
final class HealthBridge {
  static let shared = HealthBridge()

  private let store = HKHealthStore()
  private let weight = HKQuantityType(.bodyMass)
  private let kilograms = HKUnit.gramUnit(with: .kilo)
  private var channel: FlutterMethodChannel?

  func connect(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "zenith/health", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(FlutterMethodNotImplemented) }
      Task { @MainActor in
        do {
          result(try await self.handle(call))
        } catch {
          result(FlutterError(code: "health", message: "\(error)", details: nil))
        }
      }
    }
    self.channel = channel
  }

  private func handle(_ call: FlutterMethodCall) async throws -> Any? {
    switch call.method {
    case "isAvailable":
      // What reads the changes came with iOS 15.4.
      guard #available(iOS 15.4, *) else { return false }
      return HKHealthStore.isHealthDataAvailable()
    case "ask":
      try await store.requestAuthorization(toShare: [weight], read: [weight])
      return access
    case "access":
      return access
    case "changes":
      guard #available(iOS 15.4, *) else { return FlutterMethodNotImplemented }
      return try await changes(since: call.arguments as? String)
    case "write":
      try await write(call.arguments as? [[String: Any]] ?? [])
      return nil
    case "openSettings":
      // Apple has no way into the permissions of the Health app.
      return false
    default:
      return FlutterMethodNotImplemented
    }
  }

  /// Apple does not tell whether reading was refused.
  private var access: [String: Any] {
    ["read": NSNull(), "write": store.authorizationStatus(for: weight) == .sharingAuthorized]
  }

  @available(iOS 15.4, *)
  private func changes(since token: String?) async throws -> [String: Any] {
    let anchor = token.flatMap { Data(base64Encoded: $0) }.flatMap {
      try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: $0)
    }
    let query = HKAnchoredObjectQueryDescriptor(
      predicates: [.quantitySample(type: weight)], anchor: anchor)
    let found = try await query.result(for: store)
    let next = try NSKeyedArchiver.archivedData(withRootObject: found.newAnchor, requiringSecureCoding: true)
    return [
      "weights": found.addedSamples.map(entry),
      "gone": found.deletedObjects.map(\.uuid.uuidString),
      "token": next.base64EncodedString(),
      "isAll": anchor == nil,
    ]
  }

  private func entry(_ sample: HKQuantitySample) -> [String: Any] {
    // Other apps mark their weights too, so only the mark of Zenith counts.
    let isOwn = sample.sourceRevision.source == HKSource.default()
    let own = isOwn ? sample.metadata?[HKMetadataKeySyncIdentifier] as? String : nil
    return [
      "id": sample.uuid.uuidString,
      "kg": sample.quantity.doubleValue(for: kilograms),
      "time": Int(sample.startDate.timeIntervalSince1970 * 1000),
      "ownId": own ?? NSNull(),
    ]
  }

  /// A weight with the same identifier and a higher version takes the place of
  /// the one before.
  private func write(_ entries: [[String: Any]]) async throws {
    let samples = entries.compactMap { entry -> HKQuantitySample? in
      guard let id = entry["ownId"] as? String,
        let kg = entry["kg"] as? Double,
        let time = entry["time"] as? Int
      else { return nil }
      let date = Date(timeIntervalSince1970: Double(time) / 1000)
      return HKQuantitySample(
        type: weight,
        quantity: HKQuantity(unit: kilograms, doubleValue: kg),
        start: date,
        end: date,
        metadata: [
          HKMetadataKeySyncIdentifier: id,
          HKMetadataKeySyncVersion: time,
          HKMetadataKeyWasUserEntered: true,
        ])
    }
    if !samples.isEmpty { try await store.save(samples) }
  }
}
