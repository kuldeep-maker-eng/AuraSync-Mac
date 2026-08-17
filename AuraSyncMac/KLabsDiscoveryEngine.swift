import Foundation
import Combine

class KLabsDiscoveryEngine: NSObject, ObservableObject, NetServiceBrowserDelegate, NetServiceDelegate {
    static let shared = KLabsDiscoveryEngine()
    
    private var browser = NetServiceBrowser()
    private var discoveredServices = [NetService]()
    private var beacon: NetService?
    
    func startEcosystemDiscovery(brainPort: UInt16, musclePort: UInt16) {
        // 1. Light the Mac Beacon
        beacon = NetService(domain: "local.", type: "_aurasync._tcp.", name: "AuraSync_Mac_\(UUID().uuidString.prefix(4))", port: Int32(brainPort))
        
        // 🔥 THE FIX: Creating the Digital Visiting Card for Mac (TXT Record)
        let deviceName = Host.current().localizedName ?? "MacBook"
        let txtDict: [String: Data] = [
            "device_name": deviceName.data(using: .utf8) ?? Data(),
            "brain_port": String(brainPort).data(using: .utf8) ?? Data(),
            "muscle_port": String(musclePort).data(using: .utf8) ?? Data()
        ]
        
        // Attach TXT Record to beacon before publishing
        beacon?.setTXTRecord(NetService.data(fromTXTRecord: txtDict))
        beacon?.publish()
        
        // 2. Start the Mac Radar
        browser.delegate = self
        browser.searchForServices(ofType: "_aurasync._tcp.", inDomain: "local.")
        print("📡 [RADAR] Searching for dynamic AuraSync nodes...")
    }
    
    func stopDiscovery() {
        browser.stop()
        beacon?.stop()
        discoveredServices.removeAll()
    }
    
    // RADAR HIT: Device Found
    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        if service.name.contains("AuraSync") && !service.name.contains("Mac") {
            print("🎯 [RADAR] Found ecosystem device: \(service.name). Resolving dynamic ports...")
            service.delegate = self
            service.resolve(withTimeout: 5.0)
            discoveredServices.append(service)
        }
    }
    
    // RADAR EXTRACTION: Pulling IP and Dynamic Ports from TXT Records
    func netServiceDidResolveAddress(_ sender: NetService) {
        guard let txtData = sender.txtRecordData() else {
            print("⚠️ [RADAR] Device found, but no TXT records (Ports) attached!")
            return
        }
        
        let dict = NetService.dictionary(fromTXTRecord: txtData)
        
        // Extract dynamically generated ports assigned by Android OS
        let brainPortStr = dict["brain_port"].flatMap { String(data: $0, encoding: .utf8) } ?? "0"
        let musclePortStr = dict["muscle_port"].flatMap { String(data: $0, encoding: .utf8) } ?? "0"
        
        let brainPort = Int(brainPortStr) ?? 0
        let musclePort = Int(musclePortStr) ?? 0
        
        // Extract IP Address automatically
        let targetIP = extractIPAddress(from: sender) ?? ""
        
        if brainPort > 0 && musclePort > 0 {
            UserDefaults.standard.set(brainPort, forKey: "targetAndroidBrainPort")
            UserDefaults.standard.set(musclePort, forKey: "targetAndroidMusclePort")
            
            if !targetIP.isEmpty {
                UserDefaults.standard.set(targetIP, forKey: "targetAndroidIP")
            }
            
            print("✅ [RADAR] LOCKED ON! Brain: \(brainPort) | Muscle: \(musclePort) | IP: \(targetIP)")
        }
    }
    
    // Safe IPv4 Extractor
    private func extractIPAddress(from service: NetService) -> String? {
        guard let addresses = service.addresses else { return nil }
        for address in addresses {
            var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            address.withUnsafeBytes { pointer in
                let sockaddrPtr = pointer.bindMemory(to: sockaddr.self).baseAddress!
                getnameinfo(sockaddrPtr, socklen_t(address.count),
                            &hostname, socklen_t(hostname.count),
                            nil, 0, NI_NUMERICHOST)
            }
            let ip = String(cString: hostname)
            if !ip.contains(":") && ip != "127.0.0.1" {
                return ip
            }
        }
        return nil
    }
}
