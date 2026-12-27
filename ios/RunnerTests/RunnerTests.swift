import Flutter
import UIKit
import XCTest
@testable import Runner

/// Records what the core sends to mpv, in order, without a player or window.
private final class RecordingPlayerCore: MpvPlayerCore {
  var sent: [String] = []
  var seekable = true
  /// What mpv would answer for `hwdec-current`, one per question.
  var hwdecCurrentAnswers: [String?] = []

  override var isSeekable: Bool { seekable }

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

  override func getPropertyAsync(
    _ name: String, completion: @escaping (Result<String?, Error>) -> Void
  ) {
    sent.append("get \(name)")
    completion(.success(hwdecCurrentAnswers.isEmpty ? nil : hwdecCurrentAnswers.removeFirst()))
  }

  /// A core whose decoder was kept through the background by picture in picture.
  static func keptThroughBackground(hwdec: String = "videotoolbox") -> RecordingPlayerCore {
    let core = RecordingPlayerCore()
    core.requestedHwdec = hwdec
    core.isPipActive = true
    core.enterBackground()
    core.isPipActive = false
    return core
  }
}

class RunnerTests: XCTestCase {

  private let redraw = "seek 0 relative+exact"
  private let renewal = ["set hwdec=no", "set hwdec=videotoolbox"]

  func testRedrawRenewsADecoderKeptThroughTheBackgroundOnce() {
    let core = RecordingPlayerCore.keptThroughBackground()
    XCTAssertEqual(core.sent, [])

    core.forceDraw()
    XCTAssertEqual(core.sent, renewal + [redraw])

    // The second redraw of the same return finds a new decoder.
    core.forceDraw()
    XCTAssertEqual(core.sent, renewal + [redraw, redraw])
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
    let core = RecordingPlayerCore.keptThroughBackground(hwdec: "no")

    core.forceDraw()
    XCTAssertEqual(core.sent, [redraw])
  }

  func testRedrawLeavesASourceThatCannotSeekAlone() {
    let core = RecordingPlayerCore.keptThroughBackground()
    core.seekable = false

    core.forceDraw()
    XCTAssertEqual(core.sent, [redraw])
  }

  func testAReturnThatNeededNoRedrawLeavesTheDecoderAloneLater() {
    let core = RecordingPlayerCore.keptThroughBackground()
    core.returnFromBackgroundDidFinish()

    core.forceDraw()
    XCTAssertEqual(core.sent, [redraw])
  }

  func testARenewalThatKeptHardwareAsksNothingMore() {
    let core = RecordingPlayerCore.keptThroughBackground()
    core.hwdecCurrentAnswers = ["videotoolbox"]
    core.forceDraw()

    core.playbackDidRestart()
    core.playbackDidRestart()
    XCTAssertEqual(core.sent, renewal + [redraw, "get hwdec-current"])
  }

  func testARenewalThatEndedInSoftwareAsksForHardwareOnceMore() {
    let core = RecordingPlayerCore.keptThroughBackground()
    core.hwdecCurrentAnswers = ["no", "no"]
    core.forceDraw()

    core.playbackDidRestart()
    XCTAssertEqual(core.sent, renewal + [redraw, "get hwdec-current"] + renewal)

    // Software again: it stays, with no third attempt.
    core.playbackDidRestart()
    core.playbackDidRestart()
    XCTAssertEqual(
      core.sent,
      renewal + [redraw, "get hwdec-current"] + renewal + ["get hwdec-current"])
  }

  func testARestartFromBeforeTheRenewalMakesTheQuestionWaitOnce() {
    let core = RecordingPlayerCore.keptThroughBackground()
    core.hwdecCurrentAnswers = [nil, nil]
    core.forceDraw()

    core.playbackDidRestart()
    core.playbackDidRestart()
    core.playbackDidRestart()
    XCTAssertEqual(core.sent, renewal + [redraw, "get hwdec-current", "get hwdec-current"])
  }

  func testAFrameWithoutARenewalAsksNothing() {
    let core = RecordingPlayerCore()
    core.requestedHwdec = "videotoolbox"

    core.playbackDidRestart()
    XCTAssertEqual(core.sent, [])
  }

  func testTheCoreRemembersThatTheAppTurnedHardwareDecodingOff() {
    // Without mpv nothing is sent; only the remembered value changes. On a
    // simulator every value becomes "no", so the device path of remembering
    // "videotoolbox" is not covered here.
    let core = MpvPlayerCore()
    core.requestedHwdec = "videotoolbox"

    core.setProperty("hwdec", value: "no")
    XCTAssertEqual(core.requestedHwdec, "no")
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
