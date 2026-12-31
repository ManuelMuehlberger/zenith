import Foundation
import Network

/// Named like PlaceProblem in lib/services/sync/place.dart. Nothing else of an
/// error gets out, as its text can hold a path.
enum FolderProblem: String, Error {
  case offline, refused, full, gone, strange
}

/// A folder that a person picked, in iCloud Drive, in another app of Files or on
/// this iPhone. All of it can block, so it is used beside the main thread.
///
/// https://developer.apple.com/documentation/uikit/providing-access-to-directories
struct PhoneFolder {
  let url: URL

  /// Whether the system keeps it the same as one on a server.
  var isCloud: Bool

  /// How long all of one call may take, with every download and upload in it.
  /// Only taking away a file that did not arrive comes on top, see `tidying`.
  /// Together that has to stay below the patience of PhoneFolderPlace in Dart,
  /// so that it is always this side that ends a call.
  var patience: TimeInterval = 120
  var tidying: TimeInterval = 10

  /// By the clock, so that the time in which the app was asleep counts too.
  private let begin = Date()

  /// How long an app of Files may say nothing about a file that it was given.
  var silence: TimeInterval = 10
  var isOnline: () -> Bool = PhoneFolder.hasNetwork

  init(_ url: URL) throws {
    var url = url
    url.removeAllCachedResourceValues()
    self.url = url
    let values = try url.resourceValues(forKeys: [.isUbiquitousItemKey, .isDirectoryKey])
    guard values.isDirectory == true else { throw FolderProblem.gone }
    isCloud = values.isUbiquitousItem ?? false
  }

  /// Opens the folder of a `bookmark` for as long as `use` needs it. `renewed`
  /// is another bookmark, if the system says that this one is old.
  static func open<T>(_ bookmark: Data, _ use: (PhoneFolder, _ renewed: Data?) throws -> T)
    throws -> T
  {
    do {
      var isOld = false
      let url = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isOld)
      // The person can take the right away in the settings of the iPhone.
      guard url.startAccessingSecurityScopedResource() else { throw FolderProblem.refused }
      defer { url.stopAccessingSecurityScopedResource() }
      return try use(PhoneFolder(url), isOld ? try? bookmarkOf(url) : nil)
    } catch {
      throw problem(of: error)
    }
  }

  static func bookmarkOf(_ url: URL) throws -> Data {
    try url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
  }

  /// Every file with its size, or nil where it is not known. Without a network
  /// it could be the folder of last month, or an empty one on a new iPhone, so
  /// there is no answer then.
  func list() throws -> [String: Int?] {
    try needNetwork()
    let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey]
    // Without `immediatelyAvailableMetadataOnly`, which would not wait for what
    // is not here yet.
    return try coordinate { coordinator, error, take in
      coordinator.coordinate(readingItemAt: url, options: .withoutChanges, error: error) { folder in
        take {
          var found: [String: Int?] = [:]
          let files = try FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: Array(keys))
          for file in files {
            let (name, isPlaceholder) = Self.nameOf(file.lastPathComponent)
            let values = try? file.resourceValues(forKeys: keys)
            if values?.isRegularFile == false { continue }
            found.updateValue(isPlaceholder ? nil : values?.fileSize, forKey: name)
          }
          return found
        }
      }
    }
  }

  /// `.name.icloud` stands for a file that an older system has not downloaded.
  static func nameOf(_ file: String) -> (name: String, isPlaceholder: Bool) {
    guard file.hasPrefix("."), file.hasSuffix(".icloud"), file.count > 8 else { return (file, false) }
    return (String(file.dropFirst().dropLast(7)), true)
  }

  /// A coordinated read waits until the file was downloaded.
  func read(_ name: String, to path: String) throws {
    do {
      let bytes = try coordinate { coordinator, error, take in
        coordinator.coordinate(readingItemAt: file(name), options: .withoutChanges, error: error) { file in
          take { try Data(contentsOf: file) }
        }
      }
      try bytes.write(to: URL(fileURLWithPath: path))
    } catch where Self.problem(of: error) == .gone && isCloud {
      // Listed and not to be had is not gone.
      throw try list().keys.contains(name) ? FolderProblem.offline : .gone
    }
  }

  /// In a cloud it is only done once the file is there. One that does not get
  /// there in time is taken away again, as nobody may take it for saved.
  func write(_ name: String, from path: String) throws {
    try needNetwork()
    let bytes = try Data(contentsOf: URL(fileURLWithPath: path))
    do {
      try coordinate { coordinator, error, take in
        coordinator.coordinate(writingItemAt: file(name), options: .forReplacing, error: error) { file in
          take { try bytes.write(to: file, options: .atomic) }
        }
      }
      if isCloud { try waitUntilSent(file(name)) }
    } catch {
      try? delete(name, within: tidying)
      throw error
    }
  }

  func delete(_ name: String) throws { try delete(name, within: timeLeft) }

  private func delete(_ name: String, within limit: TimeInterval) throws {
    try coordinate(within: limit) { coordinator, error, take in
      coordinator.coordinate(writingItemAt: file(name), options: .forDeleting, error: error) { file in
        take { try FileManager.default.removeItem(at: file) }
      }
    }
  }

  private func file(_ name: String) -> URL { url.appendingPathComponent(name, isDirectory: false) }

  private var timeLeft: TimeInterval { patience - Date().timeIntervalSince(begin) }

  /// The system goes on sending while the app is asleep, so the file is looked at
  /// once more before giving up.
  private func waitUntilSent(_ file: URL) throws {
    let written = Date()
    var isTold = false
    while true {
      var file = file
      file.removeAllCachedResourceValues()
      let values = try file.resourceValues(forKeys: [
        .ubiquitousItemIsUploadedKey, .ubiquitousItemUploadingErrorKey,
      ])
      if values.ubiquitousItemIsUploaded == true { return }
      if let error = values.ubiquitousItemUploadingError { throw error }
      isTold = isTold || values.ubiquitousItemIsUploaded != nil
      // Not every app of Files says how far it is.
      if !isTold && Date().timeIntervalSince(written) > silence { return }
      if timeLeft < 0 { throw FolderProblem.offline }
      Thread.sleep(forTimeInterval: 0.25)
    }
  }

  private func needNetwork() throws {
    if isCloud && !isOnline() { throw FolderProblem.offline }
  }

  private static func hasNetwork() -> Bool {
    final class Answer: @unchecked Sendable { var isOnline = false }
    let answer = Answer()
    let came = DispatchSemaphore(value: 0)
    let monitor = NWPathMonitor()
    monitor.pathUpdateHandler = { path in
      answer.isOnline = path.status == .satisfied
      came.signal()
    }
    monitor.start(queue: DispatchQueue(label: "zenith.folders.network"))
    let isAnswered = came.wait(timeout: .now() + 3) == .success
    monitor.cancel()
    return isAnswered && answer.isOnline
  }

  /// Ends the waiting for other apps and for a download after a while.
  private func coordinate<T>(
    within limit: TimeInterval? = nil,
    _ start: (NSFileCoordinator, NSErrorPointer, (() throws -> T) -> Void) -> Void
  ) throws -> T {
    let coordinator = NSFileCoordinator()
    let end = DispatchWorkItem { coordinator.cancel() }
    DispatchQueue.global().asyncAfter(
      deadline: .now() + max(limit ?? timeLeft, 0.1), execute: end)
    defer { end.cancel() }
    var failure: NSError?
    var result: Result<T, Error>?
    start(coordinator, &failure) { work in result = Result(catching: work) }
    if let result { return try result.get() }
    throw failure ?? FolderProblem.strange as Error
  }

  static func problem(of error: Error) -> FolderProblem {
    if let known = error as? FolderProblem { return known }
    let error = error as NSError
    let found: FolderProblem?
    switch error.domain {
    case NSCocoaErrorDomain: found = ofCocoa[CocoaError.Code(rawValue: error.code)]
    case NSPOSIXErrorDomain: found = ofPosix[Int32(error.code)]
    // NSFileProviderError, of https://developer.apple.com/documentation/fileprovider
    case "NSFileProviderErrorDomain": found = ofProvider[error.code]
    case NSURLErrorDomain: found = .offline
    default: found = nil
    }
    if let found { return found }
    let below = error.userInfo[NSUnderlyingErrorKey] as? Error
    return below.map(problem) ?? .strange
  }

  private static let ofCocoa: [CocoaError.Code: FolderProblem] = [
    .fileNoSuchFile: .gone,
    .fileReadNoSuchFile: .gone,
    .fileReadNoPermission: .refused,
    .fileWriteNoPermission: .refused,
    .fileWriteOutOfSpace: .full,
    .ubiquitousFileNotUploadedDueToQuota: .full,
    .ubiquitousFileUnavailable: .offline,
    .ubiquitousFileUbiquityServerNotAvailable: .offline,
    // By the time limit, or because the app was asleep.
    .userCancelled: .offline,
  ]

  private static let ofPosix: [Int32: FolderProblem] = [
    ENOENT: .gone, EACCES: .refused, EPERM: .refused, ENOSPC: .full, EDQUOT: .full,
    // A file that could not be downloaded.
    ETIMEDOUT: .offline, EDEADLK: .offline, ECANCELED: .offline, ENETDOWN: .offline,
    ENETUNREACH: .offline,
  ]

  private static let ofProvider: [Int: FolderProblem] = [
    -1000: .refused,  // notAuthenticated
    -1003: .full,  // insufficientQuota
    -1004: .offline,  // serverUnreachable
    -1005: .gone,  // noSuchItem
  ]
}
