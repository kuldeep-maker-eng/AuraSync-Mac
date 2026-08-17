import SwiftUI

struct ContentView: View {
    
    // 🔥 THE FIX: Linked to our active KLabsMacBrain engine
    @EnvironmentObject var engine: KLabsMacBrain
    
    var body: some View {
        VStack(spacing: 15) {
            // Header
            HStack {
                Image(systemName: "bolt.horizontal.circle.fill")
                    .foregroundColor(.blue)
                    .font(.title2)
                
                Text("AuraSync Core Dashboard")
                    .font(.system(size: 18, weight: .bold))
                
                Spacer()
                
                // Status Indicator
                Circle()
                    .fill(engine.isEngineRunning ? Color.green : Color.red)
                    .frame(width: 10, height: 10)
            }
            
            Divider()
            
            // Live Terminal (Logs)
            ScrollView {
                Text(engine.systemLogs)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(engine.isEngineRunning ? .primary : .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 120)
            .padding(8)
            .background(Color.black.opacity(0.05))
            .cornerRadius(6)
            
            // The Start/Stop Engine Button
            Button(action: {
                if engine.isEngineRunning {
                    engine.stopEngine()
                } else {
                    engine.igniteEngine()
                }
            }) {
                Text(engine.isEngineRunning ? "Stop Engine" : "Start Engine")
                    .font(.system(size: 13, weight: .medium))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(engine.isEngineRunning ? .red : .blue)
            
            Divider()
            
            // Quit Button
            Button("Quit AuraSync") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .foregroundColor(.red)
            .font(.system(size: 11))
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(16)
        .frame(width: 320)
    }
}

// Preview block for Xcode canvas
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        // Injecting KLabsMacBrain singleton to prevent canvas crashes
        ContentView()
            .environmentObject(KLabsMacBrain.shared)
    }
}
