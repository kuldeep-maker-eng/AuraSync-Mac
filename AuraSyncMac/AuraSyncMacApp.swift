import SwiftUI

@main
struct AuraSyncMacApp: App {
    
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    // 🔥 THE ARCHITECT UPGRADE: Using the Unified God-Mode Brain
    @StateObject private var macBrain = KLabsMacBrain.shared
    
    var body: some Scene {
        MenuBarExtra("AuraSync", systemImage: "bolt.horizontal.circle.fill") {
            // Injecting the Brain into your UI for live logs and status
            AuraSyncMenuPopup()
                .environmentObject(macBrain)
                // Instantly ignite the engine the moment the Mac app finishes launching
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didFinishLaunchingNotification)) { _ in
                    macBrain.igniteEngine()
                }
        }
        .menuBarExtraStyle(.window)
    }
}

// macOS system event handler to hide the standard dock icon
class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hides the app from the bottom Dock, making it a pure Menu Bar utility
        NSApp.setActivationPolicy(.accessory)
    }
}
