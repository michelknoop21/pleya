import Foundation

/// The part of the Flutter module ICloudKvsPlugin.swift compiles against.

public typealias FlutterResult = (Any?) -> Void
public typealias FlutterEventSink = (Any?) -> Void

public let FlutterMethodNotImplemented = NSObject()

public final class FlutterError: NSObject {
  public init(code: String, message: String?, details: Any?) {}
}

public final class FlutterMethodCall: NSObject {
  public let method: String
  public let arguments: Any?

  public init(methodName: String, arguments: Any?) {
    method = methodName
    self.arguments = arguments
  }
}

public protocol FlutterBinaryMessenger {}

public protocol FlutterStreamHandler {
  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError?
  func onCancel(withArguments arguments: Any?) -> FlutterError?
}

public final class FlutterMethodChannel {
  public init(name: String, binaryMessenger: FlutterBinaryMessenger) {}
}

public final class FlutterEventChannel {
  public init(name: String, binaryMessenger: FlutterBinaryMessenger) {}
  public func setStreamHandler(_ handler: FlutterStreamHandler?) {}
}

public protocol FlutterPlugin: NSObjectProtocol {
  static func register(with registrar: FlutterPluginRegistrar)
  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult)
}

public protocol FlutterPluginRegistrar {
  #if MESSENGER_PROPERTY
    var messenger: FlutterBinaryMessenger { get }
  #else
    func messenger() -> FlutterBinaryMessenger
  #endif
  func addMethodCallDelegate(_ delegate: FlutterPlugin, channel: FlutterMethodChannel)
}
