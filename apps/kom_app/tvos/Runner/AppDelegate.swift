import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "TableAnnouncement") {
      announcement = TableAnnouncement(messenger: registrar.messenger())
    }
  }

  private var announcement: TableAnnouncement?
}

/// Macht den Tisch über Bonjour im WLAN sichtbar. Das Plugin „bonsoir“, das
/// iPhone und iPad dafür nutzen, gibt es für tvOS nicht.
final class TableAnnouncement {
  private var service: NetService?

  init(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "kom/announcement", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "start":
        guard let arguments = call.arguments as? [String: Any],
          let name = arguments["name"] as? String,
          let type = arguments["type"] as? String,
          let address = arguments["ip"] as? String,
          let port = arguments["port"] as? Int
        else {
          result(FlutterError(code: "arguments", message: nil, details: nil))
          return
        }
        self?.start(name: name, type: type, address: address, port: port)
        result(nil)
      case "stop":
        self?.stop()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func start(name: String, type: String, address: String, port: Int) {
    stop()
    let service = NetService(domain: "local.", type: "\(type).", name: name, port: Int32(port))
    service.setTXTRecord(NetService.data(fromTXTRecord: ["ip": Data(address.utf8)]))
    service.publish()
    self.service = service
  }

  private func stop() {
    service?.stop()
    service = nil
  }
}
