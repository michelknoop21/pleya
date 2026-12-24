import Foundation

#if canImport(FlutterMacOS)
  import FlutterMacOS
#else
  import Flutter
#endif

/// Holds every iCloud account lookup until released, and records its thread.
private enum Lookup {
  static let mayAnswer = DispatchSemaphore(value: 0)
  static let lock = NSLock()
  private static var onMain: [Bool] = []

  static var threads: [Bool] {
    lock.lock()
    defer { lock.unlock() }
    return onMain
  }

  /// Replaces the getter on the class FileManager.default really has, so the
  /// plugin itself needs no test seam and no iCloud account is touched.
  static func install() {
    let selector = NSSelectorFromString("ubiquityIdentityToken")
    guard let method = class_getInstanceMethod(type(of: FileManager.default), selector) else {
      fail("ubiquityIdentityToken getter not found")
    }
    let replacement: @convention(block) (AnyObject) -> AnyObject? = { _ in
      lock.lock()
      onMain.append(Thread.isMainThread)
      let count = onMain.count
      lock.unlock()
      // On the main thread nobody could release it: report instead of hanging.
      if Thread.isMainThread { fail("the iCloud account was looked up on the main thread") }
      mayAnswer.wait()
      // Signed in for the first question, signed out for the second.
      return count == 1 ? NSString(string: "token") : nil
    }
    method_setImplementation(method, imp_implementationWithBlock(replacement))
  }
}

private func fail(_ reason: String) -> Never {
  print("FAIL: \(reason)")
  exit(1)
}

private func check(_ condition: Bool, _ reason: String) {
  if !condition { fail(reason) }
}

private func pumpMain(until done: () -> Bool) {
  let deadline = Date().addingTimeInterval(10)
  while !done() && Date() < deadline {
    RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
  }
}

@main
enum ThreadCheck {
  static func main() {
    Lookup.install()
    let plugin = ICloudKvsPlugin()
    var answers: [Bool?] = []
    var mainWasFree = false

    for _ in 0..<2 {
      plugin.handle(FlutterMethodCall(methodName: "isAvailable", arguments: nil)) { value in
        check(Thread.isMainThread, "answered Flutter off the main thread")
        answers.append(value as? Bool)
      }
    }

    // The first lookup is held here, so anything main still does proves it is free.
    DispatchQueue.main.async { mainWasFree = true }
    pumpMain { mainWasFree && Lookup.threads.count == 1 }
    check(mainWasFree, "the main thread did not run while the lookup was waiting")
    check(answers.isEmpty, "answered before the lookup finished")
    check(Lookup.threads == [false], "expected one lookup at a time, off the main thread")

    Lookup.mayAnswer.signal()
    Lookup.mayAnswer.signal()
    pumpMain { answers.count == 2 }
    // Flutter allows one reply per call, so keep listening for a late second one.
    let quiet = Date().addingTimeInterval(1)
    pumpMain { answers.count > 2 || Date() > quiet }
    check(answers.count <= 2, "a question was answered twice")
    check(answers == [true, false], "answers lost or out of order: \(answers)")
    check(Lookup.threads == [false, false], "a lookup ran on the main thread")
    print("OK: looked up off the main thread, answered on it, in order, once")
  }
}
