import Foundation
import NetworkExtension

/// iOS NetworkExtension packet tunnel configuring encrypted DoH/DoT system DNS settings.
/// Add this target in Xcode as a "Packet Tunnel Provider" extension with the
/// `com.apple.developer.networking.networkextension` (packet-tunnel-provider) entitlement.
class PacketTunnelProvider: NEPacketTunnelProvider {
  private var currentConfig: [String: Any] = [:]

  override func startTunnel(
    options: [String: NSObject]?,
    completionHandler: @escaping (Error?) -> Void
  ) {
    if let proto = protocolConfiguration as? NETunnelProviderProtocol,
       let config = proto.providerConfiguration {
      currentConfig = config
    }

    let settings = buildNetworkSettings(from: currentConfig)
    setTunnelNetworkSettings(settings) { error in
      completionHandler(error)
    }
  }

  override func stopTunnel(
    with reason: NEProviderStopReason,
    completionHandler: @escaping () -> Void
  ) {
    completionHandler()
  }

  override func handleAppMessage(
    _ messageData: Data,
    completionHandler: ((Data?) -> Void)?
  ) {
    guard let updated = try? JSONSerialization.jsonObject(with: messageData) as? [String: Any] else {
      completionHandler?(nil)
      return
    }
    currentConfig = updated
    let settings = buildNetworkSettings(from: currentConfig)
    setTunnelNetworkSettings(settings) { _ in
      let ack = try? JSONSerialization.data(withJSONObject: ["status": "ok"])
      completionHandler?(ack)
    }
  }

  private func buildNetworkSettings(from config: [String: Any]) -> NEPacketTunnelNetworkSettings {
    let serverIp = config["ipv4"] as? String ?? "1.1.1.1"
    let protocolName = config["protocol"] as? String ?? "doh"
    let dohUrlString = config["dohUrl"] as? String ?? "https://cloudflare-dns.com/dns-query"
    let dotHostname = config["dotHostname"] as? String ?? "one.one.one.one"

    let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: serverIp)
    settings.ipv4Settings = NEIPv4Settings(addresses: ["10.0.0.2"], subnetMasks: ["255.255.255.0"])

    if protocolName == "dot" {
      let dotSettings = NEDNSOverTLSSettings(servers: [serverIp])
      dotSettings.serverName = dotHostname
      settings.dnsSettings = dotSettings
    } else {
      let dohSettings = NEDNSOverHTTPSSettings(servers: [serverIp])
      dohSettings.serverURL = URL(string: dohUrlString)
      settings.dnsSettings = dohSettings
    }

    settings.dnsSettings?.matchDomains = [""]
    return settings
  }
}
