import SwiftUI

struct AuraSyncMenuPopup: View {
    
    // 🔥 THE FIX: Connecting directly to our true God-Mode Engine
    @EnvironmentObject var macBrain: KLabsMacBrain
    
    // 🚀 FAANG UPGRADE: Upgraded to hold the full Pairing ID (IP:Port)
    @AppStorage("manualPairingID") private var manualPairingID: String = ""
    
    // Easter Egg State
    @State private var versionTapCount = 0
    @State private var showEasterEgg = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            
            // ==========================================
            // 🏷️ HEADER SECTION
            // ==========================================
            HStack {
                Image(systemName: macBrain.isEngineRunning ? "bolt.horizontal.circle.fill" : "xmark.circle.fill")
                    .foregroundColor(macBrain.isEngineRunning ? .green : .red)
                    .font(.title2)
                
                Text("AuraSync Core")
                    .font(.headline)
                
                Spacer()
                
                // The Master Kill Switch for the App
                Button(action: {
                    NSApplication.shared.terminate(nil)
                }) {
                    Image(systemName: "power.circle.fill")
                        .foregroundColor(.secondary)
                        .font(.title3)
                }
                .buttonStyle(PlainButtonStyle())
                .help("Quit AuraSync")
            }
            
            Divider()
            
            // ==========================================
            // 🌐 NETWORK CONFIGURATION (TITANIUM FALLBACK)
            // ==========================================
            VStack(alignment: .leading, spacing: 6) {
                Text("Manual Pairing ID (IP:Port)")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                
                HStack {
                    TextField("e.g. 192.168.1.12:38971", text: $manualPairingID)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .disableAutocorrection(true)
                        .onSubmit {
                            processPairingID()
                        }
                    
                    Button(action: {
                        processPairingID()
                    }) {
                        Text("Lock")
                            .font(.caption)
                            .bold()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)
                }
            }
            
            // ==========================================
            // 🖥️ LIVE CONSOLE (THE GOD-MODE TERMINAL)
            // ==========================================
            VStack(alignment: .leading, spacing: 4) {
                Text("System Logs")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundColor(.secondary)
                
                ScrollView {
                    Text(macBrain.systemLogs)
                        .font(.system(size: 10, weight: .regular, design: .monospaced))
                        .foregroundColor(.green)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .frame(height: 100)
                .padding(6)
                .background(Color.black.opacity(0.8))
                .cornerRadius(6)
            }
            
            Divider()
            
            // ==========================================
            // 🚦 STATUS & CONTROLS
            // ==========================================
            HStack {
                Text(macBrain.isEngineRunning ? "🟢 Engine Active" : "🔴 Engine Offline")
                    .font(.caption)
                    .bold()
                
                Spacer()
                
                Button(action: {
                    if macBrain.isEngineRunning {
                        macBrain.stopEngine()
                    } else {
                        macBrain.igniteEngine()
                    }
                }) {
                    Text(macBrain.isEngineRunning ? "Pause" : "Resume")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(macBrain.isEngineRunning ? Color.orange.opacity(0.2) : Color.green.opacity(0.2))
                        .foregroundColor(macBrain.isEngineRunning ? .orange : .green)
                        .cornerRadius(6)
                }
                .buttonStyle(PlainButtonStyle())
            }
            
            // ==========================================
            // 🏗️ ARCHITECTURE BRANDING & EASTER EGG
            // ==========================================
            HStack {
                Spacer()
                if showEasterEgg {
                    Text("Architected with ❤️ by Kuldeep Saini")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.orange)
                        .transition(.opacity)
                } else {
                    Text("Powered by KLabs Mesh | v5.0")
                        .font(.system(size: 9, weight: .light, design: .monospaced))
                        .foregroundColor(.secondary.opacity(0.5))
                        .onTapGesture {
                            versionTapCount += 1
                            if versionTapCount >= 7 {
                                withAnimation { showEasterEgg = true }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                    withAnimation {
                                        showEasterEgg = false
                                        versionTapCount = 0
                                    }
                                }
                            }
                        }
                }
                Spacer()
            }
        }
        .padding(16)
        .frame(width: 320)
    }
    
    // ==========================================
    // 🚀 DYNAMIC PAIRING LOGIC
    // ==========================================
    private func processPairingID() {
        let trimmed = manualPairingID.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: ":")
        
        if parts.count == 2, let port = Int(parts[1]) {
            let ip = String(parts[0])
            // Store directly to UserDefaults so KLabsMacBrain can read it
            UserDefaults.standard.set(ip, forKey: "targetAndroidIP")
            UserDefaults.standard.set(port, forKey: "targetAndroidBrainPort")
            
            appendLog("🔐 [UI] Pairing ID Locked: \(ip):\(port)")
            appendLog("⏳ [RADAR] Fetching Muscle Port...")
            
            fetchMusclePort(ip: ip, brainPort: port)
            
        } else if parts.count == 1 {
            // Safe fallback if they only type IP
            UserDefaults.standard.set(String(parts[0]), forKey: "targetAndroidIP")
            appendLog("⚠️ [UI] Only IP saved. Port missing for AP bypass!")
        } else {
            appendLog("❌ [UI] Invalid format. Use IP:PORT")
        }
    }
    
    private func fetchMusclePort(ip: String, brainPort: Int) {
        guard let url = URL(string: "http://\(ip):\(brainPort)/get_muscle") else { return }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 4.0
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                appendLog("❌ [PAIRING] Android Unreachable: \(error.localizedDescription)")
                return
            }
            
            if let data = data,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let musclePort = json["musclePort"] as? Int {
                
                UserDefaults.standard.set(musclePort, forKey: "targetAndroidMusclePort")
                appendLog("✅ [PAIRING] SUCCESS! Muscle Port: \(musclePort)")
            } else {
                appendLog("❌ [PAIRING] Bad response. Update Android Server!")
            }
        }.resume()
    }
    
    private func appendLog(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let timeString = formatter.string(from: Date())
        DispatchQueue.main.async {
            macBrain.systemLogs += "[\(timeString)] \(message)\n"
        }
    }
}

// Preview block for Xcode canvas
struct AuraSyncMenuPopup_Previews: PreviewProvider {
    static var previews: some View {
        AuraSyncMenuPopup()
            .environmentObject(KLabsMacBrain.shared)
    }
}
