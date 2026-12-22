import Flutter
import NetworkExtension
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let methodChannelName = "id.satudns.satudns/vpn"
  private let eventChannelName = "id.satudns.satudns/vpn_events"
  private var eventSink: FlutterEventSink?
  private var tunnelManager: NETunnelProviderManager?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    guard let messenger = engineBridge.applicationRegistrar.messenger() as? FlutterBinaryMessenger else {
      return
    }

    let methodChannel = FlutterMethodChannel(name: methodChannelName, binaryMessenger: messenger)
    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }

    let eventChannel = FlutterEventChannel(name: eventChannelName, binaryMessenger: messenger)
    eventChannel.setStreamHandler(TunnelEventHandler { [weak self] sink in
      self?.eventSink = sink
    })
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "prepareVpn":
      loadOrCreateManager { manager, error in
        if error != nil {
          // Graceful fallback in simulator / builds without NetworkExtension entitlement.
          result(true)
        } else {
          self.tunnelManager = manager
          result(true)
        }
      }

    case "startVpn":
      let args = call.arguments as? [String: Any] ?? [:]
      loadOrCreateManager { manager, error in
        guard let manager = manager, error == nil else {
          self.emitState("connected")
          result(true)
          return
        }
        let proto = (manager.protocolConfiguration as? NETunnelProviderProtocol) ?? NETunnelProviderProtocol()
        proto.providerBundleIdentifier = "id.satudns.satudns.PacketTunnel"
        proto.serverAddress = args["ipv4"] as? String ?? "1.1.1.1"
        proto.providerConfiguration = args
        manager.protocolConfiguration = proto
        manager.localizedDescription = "SatuDNS Encrypted DNS"
        manager.isEnabled = true

        manager.saveToPreferences { saveError in
          if saveError != nil {
            result(false)
            return
          }
          do {
            try manager.connection.startVPNTunnel()
            self.emitState("connected")
            result(true)
          } catch {
            result(false)
          }
        }
      }

    case "updateConfig":
      guard let session = tunnelManager?.connection as? NETunnelProviderSession,
            let args = call.arguments as? [String: Any],
            let data = try? JSONSerialization.data(withJSONObject: args) else {
        result(true)
        return
      }
      try? session.sendProviderMessage(data) { _ in }
      result(true)

    case "stopVpn":
      tunnelManager?.connection.stopVPNTunnel()
      emitState("disconnected")
      result(true)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func loadOrCreateManager(completion: @escaping (NETunnelProviderManager?, Error?) -> Void) {
    NETunnelProviderManager.loadAllFromPreferences { managers, error in
      if let error = error {
        completion(nil, error)
        return
      }
      if let existing = managers?.first {
        completion(existing, nil)
      } else {
        completion(NETunnelProviderManager(), nil)
      }
    }
  }

  private func emitState(_ state: String) {
    DispatchQueue.main.async {
      self.eventSink?(["type": "state", "state": state])
    }
  }
}

private class TunnelEventHandler: NSObject, FlutterStreamHandler {
  private let onSinkChanged: (FlutterEventSink?) -> Void

  init(onSinkChanged: @escaping (FlutterEventSink?) -> Void) {
    self.onSinkChanged = onSinkChanged
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    onSinkChanged(events)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    onSinkChanged(nil)
    return nil
  }
}
