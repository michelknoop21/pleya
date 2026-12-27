import Flutter
import UIKit
import XCTest
@testable import Runner

/// Records what the core sends to mpv, in order, without a player or window.
private final class RecordingPlayerCore: MpvPlayerCore {
  var sent: [String] = []

  override func setPropertyAsync(
    _ name: String,
    value: String,
    completion: @escaping (Result<Void, Error>) -> Void
  ) {
    sent.append("set \(name)=\(value)")
    completion(.success(()))
  }

  override func commandAsync(
    _ args: [String], completion: @escaping (Result<Void, Error>) -> Void
  ) {
    sent.append(args.joined(separator: " "))
    completion(.success(()))
  }
}

class RunnerTests: XCTestCase {

  private let redraw = "seek 0 relative+exact"

  func testRedrawRenewsADecoderKeptThroughTheBackgroundOnce() {
    let core = RecordingPlayerCore()
    core.requestedHwdec = "videotoolbox"
    core.isPipActive = true
    core.enterBackground()
    core.isPipActive = false
    XCTAssertEqual(core.sent, [])

    core.forceDraw()
    XCTAssertEqual(core.sent, ["set hwdec=no", "set hwdec=videotoolbox", redraw])

    // The second redraw of the same return finds a new decoder.
    core.forceDraw()
    XCTAssertEqual(core.sent, ["set hwdec=no", "set hwdec=videotoolbox", redraw, redraw])
  }

  func testRedrawLeavesADecoderThatWasRebuiltAlone() {
    let core = RecordingPlayerCore()
    core.requestedHwdec = "videotoolbox"
    core.enterBackground()
    XCTAssertEqual(core.sent, ["set vid=no"])

    core.forceDraw()
    XCTAssertEqual(core.sent, ["set vid=no", redraw])
  }

  func testRedrawLeavesSoftwareDecodingAlone() {
    let core = RecordingPlayerCore()
    core.requestedHwdec = "no"
    core.isPipStarting = true
    core.enterBackground()

    core.forceDraw()
    XCTAssertEqual(core.sent, [redraw])
  }

  func testPlaybackFootprintReadsTheCurrentTask() throws {
    let bytes = try XCTUnwrap(applePlaybackFootprintBytes())
    XCTAssertGreaterThan(bytes, 0)
    XCTAssertLessThan(bytes, ProcessInfo.processInfo.physicalMemory)
  }

  func testExample() {
    // If you add code to the Runner application, consider adding tests here.
    // See https://developer.apple.com/documentation/xctest for more information about using XCTest.
  }

  func testMpvTeardownCompletionWaitsForQueuedDestroy() {
    let destroyStarted = expectation(description: "destroy started")
    let destroyMayFinish = DispatchSemaphore(value: 0)
    let completionCalled = expectation(description: "completion called after destroy")
    let queue = DispatchQueue(label: "test.mpv.teardown")
    var destroyed = false
    var completed = false

    MpvTeardownScheduler.run(
      on: queue,
      destroy: {
        destroyStarted.fulfill()
        destroyMayFinish.wait()
        destroyed = true
      },
      completionQueue: .main,
      completion: {
        XCTAssertTrue(destroyed)
        completed = true
        completionCalled.fulfill()
      }
    )

    wait(for: [destroyStarted], timeout: 1)
    XCTAssertFalse(completed)
    destroyMayFinish.signal()
    wait(for: [completionCalled], timeout: 1)
  }

}
