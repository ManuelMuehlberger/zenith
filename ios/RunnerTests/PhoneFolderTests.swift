import XCTest

@testable import Runner

/// What of a picked folder does not need the cloud behind it.
final class PhoneFolderTests: XCTestCase {
  private var url: URL!
  private var beside: URL!

  override func setUpWithError() throws {
    let temporary = FileManager.default.temporaryDirectory
    url = temporary.appendingPathComponent(UUID().uuidString, isDirectory: true)
    beside = temporary.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    try Data([1, 2, 3]).write(to: beside)
  }

  override func tearDown() {
    try? FileManager.default.removeItem(at: url)
    try? FileManager.default.removeItem(at: beside)
  }

  private func expect(
    _ problem: FolderProblem, line: UInt = #line, _ action: () throws -> Void
  ) {
    XCTAssertThrowsError(try action(), line: line) {
      XCTAssertEqual(PhoneFolder.problem(of: $0), problem, line: line)
    }
  }

  func testKeepsFiles() throws {
    let folder = try PhoneFolder(url)
    XCTAssertFalse(folder.isCloud)
    XCTAssertEqual(try folder.list(), [:])
    try folder.write("a.zen", from: beside.path)
    try FileManager.default.createDirectory(
      at: url.appendingPathComponent("below"), withIntermediateDirectories: true)
    XCTAssertEqual(try folder.list(), ["a.zen": 3])
    try FileManager.default.removeItem(at: beside)
    try folder.read("a.zen", to: beside.path)
    XCTAssertEqual(try Data(contentsOf: beside), Data([1, 2, 3]))
    try folder.delete("a.zen")
    XCTAssertEqual(try folder.list(), [:])
    expect(.gone) { try folder.read("a.zen", to: self.beside.path) }
    expect(.gone) { try folder.delete("a.zen") }
  }

  func testAFolderThatIsGoneIsNotEmpty() throws {
    let folder = try PhoneFolder(url)
    try FileManager.default.removeItem(at: url)
    expect(.gone) { _ = try folder.list() }
    expect(.gone) { _ = try PhoneFolder(self.url) }
    expect(.gone) { _ = try PhoneFolder(self.beside) }
  }

  func testAPlaceholderIsAFile() throws {
    XCTAssertTrue(PhoneFolder.nameOf(".a.zen.icloud") == ("a.zen", true))
    XCTAssertTrue(PhoneFolder.nameOf("a.zen") == ("a.zen", false))
    XCTAssertTrue(PhoneFolder.nameOf(".icloud") == (".icloud", false))
    try Data([1]).write(to: url.appendingPathComponent(".a.zen.icloud"))
    let files = try PhoneFolder(url).list()
    XCTAssertEqual(files.count, 1)
    XCTAssertEqual(files["a.zen"], .some(nil))
  }

  func testWithoutANetworkACloudSaysNothing() throws {
    var folder = try PhoneFolder(url)
    folder.isCloud = true
    folder.isOnline = { false }
    expect(.offline) { _ = try folder.list() }
    expect(.offline) { try folder.write("a.zen", from: self.beside.path) }
    XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: url.path), [])
    // Not to be had is not gone.
    expect(.offline) { try folder.read("a.zen", to: self.beside.path) }
  }

  func testAFileThatDoesNotArriveIsTakenAway() throws {
    var folder = try PhoneFolder(url)
    folder.isCloud = true
    folder.isOnline = { true }
    folder.patience = 0.1
    expect(.offline) { try folder.write("a.zen", from: self.beside.path) }
    XCTAssertEqual(try folder.list(), [:])
    // An app of Files that says nothing about it.
    folder.silence = 0
    try folder.write("a.zen", from: beside.path)
    XCTAssertEqual(try folder.list(), ["a.zen": 3])
  }

  func testEndsBeforeTheOtherSideGivesUp() throws {
    var folder = try PhoneFolder(url)
    // The patience of PhoneFolderPlace in Dart, and 3 seconds for the network.
    XCTAssertLessThan(folder.patience + folder.tidying + 3, 240)
    folder.isCloud = true
    folder.isOnline = { true }
    folder.patience = 0
    let begin = Date()
    expect(.offline) { try folder.write("a.zen", from: self.beside.path) }
    XCTAssertLessThan(Date().timeIntervalSince(begin), 1)
    XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: url.path), [])
  }

  func testAFileThatIsListedAndCannotBeReadIsNotGone() throws {
    var folder = try PhoneFolder(url)
    folder.isCloud = true
    folder.isOnline = { true }
    try Data([1]).write(to: url.appendingPathComponent(".a.zen.icloud"))
    expect(.offline) { try folder.read("a.zen", to: self.beside.path) }
    expect(.gone) { try folder.read("b.zen", to: self.beside.path) }
  }

  func testErrorsOfTheSystem() {
    func problem(_ domain: String, _ code: Int, below: NSError? = nil) -> FolderProblem {
      let info: [String: Any] = below.map { [NSUnderlyingErrorKey: $0] } ?? [:]
      return PhoneFolder.problem(of: NSError(domain: domain, code: code, userInfo: info))
    }
    XCTAssertEqual(problem(NSCocoaErrorDomain, NSUbiquitousFileNotUploadedDueToQuotaError), .full)
    XCTAssertEqual(problem(NSCocoaErrorDomain, NSUbiquitousFileUnavailableError), .offline)
    XCTAssertEqual(problem(NSCocoaErrorDomain, NSFileReadNoPermissionError), .refused)
    XCTAssertEqual(problem("NSFileProviderErrorDomain", -1000), .refused)
    XCTAssertEqual(problem("NSFileProviderErrorDomain", -1004), .offline)
    XCTAssertEqual(problem(NSURLErrorDomain, NSURLErrorTimedOut), .offline)
    XCTAssertEqual(problem("else", 1), .strange)
    let below = NSError(domain: NSPOSIXErrorDomain, code: Int(ETIMEDOUT))
    XCTAssertEqual(problem(NSCocoaErrorDomain, NSFileReadUnknownError, below: below), .offline)
  }

  func testABookmarkLeadsBack() throws {
    let bookmark = try PhoneFolder.bookmarkOf(url)
    try FileManager.default.removeItem(at: url)
    expect(.gone) { try PhoneFolder.open(bookmark) { _, _ in } }
  }
}
