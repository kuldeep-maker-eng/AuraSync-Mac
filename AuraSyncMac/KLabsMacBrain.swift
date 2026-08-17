import Foundation
import AppKit
import Network
import Combine
import UserNotifications
import Intents

class KLabsMacBrain: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = KLabsMacBrain()
    
    // ==========================================
    // MULTI-DEVICE DYNAMIC ROUTING & UI STATE
    // ==========================================
    @Published var localBrainPort: UInt16 = 0
    @Published var localMusclePort: UInt16 = 0
    @Published var systemLogs: String = "KLabs Brain Ready...\n"
    @Published var isEngineRunning = false
    
    // 🔥 ZERO-CACHE POLICY: Fetching true live targets
    var targetAndroidIP: String {
        return UserDefaults.standard.string(forKey: "targetAndroidIP") ?? ""
    }
    private var targetBrainPort: Int {
        return UserDefaults.standard.integer(forKey: "targetAndroidBrainPort")
    }
    private var targetMusclePort: Int {
        return UserDefaults.standard.integer(forKey: "targetAndroidMusclePort")
    }
    
    private var lastClipboardCount = NSPasteboard.general.changeCount
    private var clipboardTimer: Timer?
    private var activityToken: NSObjectProtocol?
    
    // THE CATCHERS
    private var muscleListener: NWListener?
    private var brainListener: NWListener?
    
    private override init() {
        super.init()
        setupNotifications()
    }
    
    // ==========================================
    // NOTIFICATION ENGINE (AURA-NOTIFY)
    // ==========================================
    private func setupNotifications() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                print("Notification auth error: \(error)")
            }
        }
    }
    
    // 🚀 FAANG UPGRADE: The Reverse Trigger Catcher (Handles Native Button Clicks & Replies)
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        let actionIdentifier = response.actionIdentifier
        
        // 1. IS THIS A CUSTOM INTERACTIVE BUTTON CLICK? (Decline / Reply)
        if actionIdentifier != UNNotificationDefaultActionIdentifier && actionIdentifier != UNNotificationDismissActionIdentifier {
            var replyText = ""
            // Did the user type a reply in the native macOS text box?
            if let textResponse = response as? UNTextInputNotificationResponse {
                replyText = textResponse.userText
            }
            
            self.log("⚡ [REVERSE TRIGGER] Executing Action ID: \(actionIdentifier)")
            // Fire the command back to Android!
            self.fireActionBackToAndroid(actionId: actionIdentifier, replyText: replyText)
            
            completionHandler()
            return
        }
        
        // 2. FILE HANDOFF LOGIC
        if let filePath = userInfo["fileURL"] as? String {
            let url = URL(fileURLWithPath: filePath)
            NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration()) { runningApp, error in
                if let error = error { self.log("❌ Failed to open file: \(error.localizedDescription)") }
            }
        }
        
        // 3. 🔗 TRUE CONTINUITY LOGIC (User clicked the banner body)
        if let actionUrlString = userInfo["actionUrl"] as? String, !actionUrlString.isEmpty {
            if let url = URL(string: actionUrlString) {
                self.log("🚀 [CONTINUITY] Launching Native App / Web for: \(actionUrlString)")
                NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration()) { runningApp, error in
                    if let error = error { self.log("⚠️ [CONTINUITY] Failed to open URL. Error: \(error.localizedDescription)") }
                }
            }
        }
        
        completionHandler()
    }
    
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        if #available(macOS 11.0, *) {
            completionHandler([.banner, .sound, .badge])
        } else {
            completionHandler([.alert, .sound, .badge])
        }
    }
    
    private func pushNativeNotification(for url: URL) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            if settings.authorizationStatus != .authorized {
                self.log("⚠️ [NOTIF] MacOS blocked the notification. Check System Settings.")
            }
            
            let content = UNMutableNotificationContent()
            content.title = "AuraSync Transfer 📥"
            content.body = "Received: \(url.lastPathComponent). Click to open."
            content.sound = .default
            content.userInfo = ["fileURL": url.path]
            
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request) { error in
                if let error = error {
                    self.log("❌ [NOTIF] Delivery failed: \(error.localizedDescription)")
                }
            }
        }
    }
    
    // 🚀 FAANG UPGRADE: Dynamic Interactive Action Generator & Banner Simulator
    private func pushAndroidNotification(appName: String, title: String, body: String, base64Image: String, actionUrl: String, interactiveActions: [[String: String]], isCall: Bool) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized else { return }
            
            let content = UNMutableNotificationContent()
            let notificationId = UUID().uuidString // 🧠 Tracking ID for Auto-Dismiss Simulator
            
            if appName.lowercased() == title.lowercased() {
                content.title = appName
                content.body = body
            } else {
                content.title = appName
                content.subtitle = title
                content.body = body
            }
            content.sound = .default
            content.userInfo = ["actionUrl": actionUrl]
            
            // 🧠 DYNAMIC CATEGORY INJECTION (Creates the Decline/Reply Buttons)
            if !interactiveActions.isEmpty {
                let categoryId = UUID().uuidString // Unique category per notification
                var nativeActions: [UNNotificationAction] = []
                
                for actionData in interactiveActions {
                    guard let id = actionData["id"], let btnTitle = actionData["title"] else { continue }
                    
                    let lowerTitle = btnTitle.lowercased()
                    // Smart detection: If it's a "Reply" action, create a Native Text Input field!
                    if lowerTitle.contains("reply") || lowerTitle.contains("answer") || lowerTitle.contains("message") {
                        let textAction = UNTextInputNotificationAction(identifier: id, title: btnTitle, options: [], textInputButtonTitle: "Send", textInputPlaceholder: "Type here...")
                        nativeActions.append(textAction)
                    } else {
                        // Standard button (Decline, Mark Read, etc.)
                        let options: UNNotificationActionOptions = (lowerTitle.contains("decline") || lowerTitle.contains("reject") || lowerTitle.contains("clear")) ? [.destructive] : []
                        let btnAction = UNNotificationAction(identifier: id, title: btnTitle, options: options)
                        nativeActions.append(btnAction)
                    }
                }
                
                // Register this dynamic category with macOS
                let dynamicCategory = UNNotificationCategory(identifier: categoryId, actions: nativeActions, intentIdentifiers: [], options: [])
                UNUserNotificationCenter.current().getNotificationCategories { existingCategories in
                    var newCategories = existingCategories
                    newCategories.insert(dynamicCategory)
                    UNUserNotificationCenter.current().setNotificationCategories(newCategories)
                }
                
                // Bind the category to this specific notification
                content.categoryIdentifier = categoryId
            }
            
            if !base64Image.isEmpty, let imageData = Data(base64Encoded: base64Image) {
                if #available(macOS 12.0, *) {
                    let senderAvatar = INImage(imageData: imageData)
                    let senderName = (appName.lowercased() != title.lowercased()) ? title : appName
                    let sender = INPerson(personHandle: INPersonHandle(value: appName, type: .unknown), nameComponents: nil, displayName: senderName, image: senderAvatar, contactIdentifier: nil, customIdentifier: nil)
                    let intent = INSendMessageIntent(recipients: nil, outgoingMessageType: .outgoingMessageText, content: body, speakableGroupName: nil, conversationIdentifier: appName, serviceName: nil, sender: sender, attachments: nil)
                    
                    let interaction = INInteraction(intent: intent, response: nil)
                    interaction.direction = .incoming
                    interaction.donate(completion: nil)
                    
                    do {
                        let updatedContent = try content.updating(from: intent) as! UNMutableNotificationContent
                        updatedContent.userInfo = ["actionUrl": actionUrl] // Restore DeepLink
                        // Ensure category is preserved after SiriKit manipulation
                        if content.categoryIdentifier.isEmpty == false {
                            updatedContent.categoryIdentifier = content.categoryIdentifier
                        }
                        
                        let request = UNNotificationRequest(identifier: notificationId, content: updatedContent, trigger: nil)
                        UNUserNotificationCenter.current().add(request) { error in
                            if let error = error { self.log("❌ [NOTIF] Delivery failed: \(error.localizedDescription)") }
                        }
                        
                        // 🧹 BANNER SIMULATOR: Auto-Dismiss non-call notifications after 7 seconds
                        if !isCall {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 7.0) {
                                UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [notificationId])
                            }
                        }
                        return
                    } catch {
                        self.log("⚠️ [NOTIF] Intent upgrade failed. Error: \(error.localizedDescription)")
                    }
                }
                
                // Fallback Right-Side Image
                let tempDir = FileManager.default.temporaryDirectory
                let tempFileUrl = tempDir.appendingPathComponent(UUID().uuidString).appendingPathExtension("png")
                do {
                    try imageData.write(to: tempFileUrl)
                    let attachment = try UNNotificationAttachment(identifier: "icon", url: tempFileUrl, options: nil)
                    content.attachments = [attachment]
                } catch { self.log("❌ [NOTIF] Image parsing failed: \(error.localizedDescription)") }
            }
            
            let request = UNNotificationRequest(identifier: notificationId, content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request) { error in
                if let error = error { self.log("❌ [NOTIF] Mirroring failed: \(error.localizedDescription)") }
            }
            
            // 🧹 BANNER SIMULATOR (For fallback path too)
            if !isCall {
                DispatchQueue.main.asyncAfter(deadline: .now() + 7.0) {
                    UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [notificationId])
                }
            }
        }
    }
    
    // ==========================================
    // ENGINE LIFECYCLE
    // ==========================================
    func igniteEngine() {
        activityToken = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .latencyCritical],
            reason: "AuraSync Background Mesh Engine"
        )
        
        UserDefaults.standard.removeObject(forKey: "targetAndroidIP")
        UserDefaults.standard.removeObject(forKey: "targetAndroidBrainPort")
        UserDefaults.standard.removeObject(forKey: "targetAndroidMusclePort")
        
        localBrainPort = 0
        localMusclePort = 0
        
        startClipboardWatcher()
        startBrainListener()
        startMuscleListener()
        
        DispatchQueue.main.async {
            self.isEngineRunning = true
            self.log("🚀 [MAC BRAIN] Ignited! Ecosystem Ready.")
            self.log("🔗 [MAC BRAIN] Zero-Cost Pasteboard IPC Active.")
            self.log("🧹 [NETWORK] Cache Flushed. Waiting for Radar Lock...")
        }
    }
    
    func stopEngine() {
        brainListener?.cancel()
        brainListener = nil
        muscleListener?.cancel()
        muscleListener = nil
        clipboardTimer?.invalidate()
        clipboardTimer = nil
        
        KLabsDiscoveryEngine.shared.stopDiscovery()
        
        UserDefaults.standard.removeObject(forKey: "targetAndroidIP")
        UserDefaults.standard.removeObject(forKey: "targetAndroidBrainPort")
        UserDefaults.standard.removeObject(forKey: "targetAndroidMusclePort")
        
        if let token = activityToken {
            ProcessInfo.processInfo.endActivity(token)
            activityToken = nil
        }
        
        DispatchQueue.main.async {
            self.isEngineRunning = false
            self.log("🛑 [MAC BRAIN] Engine Stopped.")
        }
    }
    
    private func checkAndStartRadar() {
        if localBrainPort > 0 && localMusclePort > 0 {
            DispatchQueue.main.async {
                self.log("📡 Triggering KLabs Radar on Ports (B:\(self.localBrainPort) M:\(self.localMusclePort))")
                KLabsDiscoveryEngine.shared.startEcosystemDiscovery(brainPort: self.localBrainPort, musclePort: self.localMusclePort)
            }
        }
    }
    
    // ==========================================
    // 1. MAC BRAIN SERVER (HTTP CATCHER WITH TCP BUFFERING)
    // ==========================================
    private func startBrainListener() {
        do {
            brainListener = try NWListener(using: .tcp, on: .any)
            brainListener?.stateUpdateHandler = { [weak self] state in
                if case .ready = state, let port = self?.brainListener?.port?.rawValue {
                    DispatchQueue.main.async {
                        self?.localBrainPort = port
                        self?.log("🧠 [MAC BRAIN] HTTP Catcher Active (Port: \(port))")
                        self?.checkAndStartRadar()
                    }
                }
            }
            brainListener?.newConnectionHandler = { [weak self] connection in
                self?.handleIncomingBrainConnection(connection: connection)
            }
            brainListener?.start(queue: .global(qos: .userInitiated))
        } catch { log("❌ [MAC BRAIN] Failed to start HTTP listener: \(error)") }
    }
    
    private func handleIncomingBrainConnection(connection: NWConnection) {
        connection.start(queue: .global(qos: .background))
        
        var requestBuffer = Data()
        var expectedBodyLength: Int? = nil
        var headerLength: Int = 0
        
        func readChunk() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
                guard let self = self else { return }
                
                if let data = data, !data.isEmpty { requestBuffer.append(data) }
                
                if expectedBodyLength == nil, let requestStr = String(data: requestBuffer, encoding: .utf8) {
                    if let separatorRange = requestStr.range(of: "\r\n\r\n") {
                        let headers = String(requestStr[..<separatorRange.lowerBound])
                        headerLength = requestBuffer.count - String(requestStr[separatorRange.upperBound...]).utf8.count
                        
                        let lines = headers.components(separatedBy: "\r\n")
                        for line in lines {
                            if line.lowercased().hasPrefix("content-length:") {
                                let val = line.dropFirst(15).trimmingCharacters(in: .whitespaces)
                                expectedBodyLength = Int(val)
                                break
                            }
                        }
                        if expectedBodyLength == nil { expectedBodyLength = 0 }
                    }
                }
                
                let isFullyReceived: Bool
                if let bodyLen = expectedBodyLength {
                    isFullyReceived = requestBuffer.count >= (headerLength + bodyLen)
                } else {
                    isFullyReceived = false
                }
                
                if isFullyReceived || isComplete || (error != nil) {
                    if let fullRequestStr = String(data: requestBuffer, encoding: .utf8) {
                        self.processFullBrainRequest(requestStr: fullRequestStr, connection: connection)
                    } else { connection.cancel() }
                } else { readChunk() }
            }
        }
        readChunk()
    }
    
    private func processFullBrainRequest(requestStr: String, connection: NWConnection) {
        if requestStr.contains("POST /clipboard") {
            self.processIncomingClipboard(request: requestStr)
            self.sendHTTPResponse(to: connection, status: "200 OK", body: "Clipboard Synced!")
        } else if requestStr.contains("POST /handoff_url") {
            self.processIncomingURL(request: requestStr)
            self.sendHTTPResponse(to: connection, status: "200 OK", body: "Handoff Complete!")
        } else if requestStr.contains("POST /notification") {
            self.processIncomingNotification(request: requestStr)
            self.sendHTTPResponse(to: connection, status: "200 OK", body: "Rich Notification Mirrored!")
        } else if requestStr.contains("POST /prepare") {
            self.log("🧠 Brain ignored legacy /prepare intent.")
            self.sendHTTPResponse(to: connection, status: "200 OK", body: "Brain Ready!")
        } else {
            self.sendHTTPResponse(to: connection, status: "404 Not Found", body: "AuraSync Mesh")
        }
    }
    
    private func sendHTTPResponse(to connection: NWConnection, status: String, body: String) {
        let response = "HTTP/1.1 \(status)\r\nContent-Type: text/plain\r\nContent-Length: \(body.count)\r\n\r\n\(body)"
        connection.send(content: response.data(using: .utf8)!, completion: .contentProcessed { _ in connection.cancel() })
    }
    
    private func processIncomingClipboard(request: String) {
        let components = request.components(separatedBy: "\r\n\r\n")
        if components.count > 1 {
            let payload = components[1].trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async {
                guard !payload.isEmpty else { return }
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(payload, forType: .string)
                self.lastClipboardCount = NSPasteboard.general.changeCount
                self.log("📥 [MAC BRAIN] Text pasted to Mac Clipboard! Bomb Set.")
                self.startTimeBomb(for: self.lastClipboardCount)
            }
        }
    }
    
    private func processIncomingURL(request: String) {
        let components = request.components(separatedBy: "\r\n\r\n")
        if components.count > 1 {
            let urlString = components[1].trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async {
                if let url = URL(string: urlString) {
                    self.log("🔗 [MAC BRAIN] Handoff URL Received: \(url.host ?? "Link")")
                    NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration())
                }
            }
        }
    }
    
    private func processIncomingNotification(request: String) {
        let components = request.components(separatedBy: "\r\n\r\n")
        if components.count > 1 {
            let payloadStr = components[1].trimmingCharacters(in: .whitespacesAndNewlines)
            guard let data = payloadStr.data(using: .utf8) else { return }
            
            do {
                if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
                    let appName = json["appName"] as? String ?? "AuraSync"
                    let title = json["title"] as? String ?? "New Alert"
                    let body = json["body"] as? String ?? ""
                    let base64Image = json["base64Image"] as? String ?? ""
                    let actionUrl = json["actionUrl"] as? String ?? ""
                    let isCall = json["isCall"] as? Bool ?? false // 🚀 FAANG UPGRADE: Parsing the isCall flag
                    
                    var interactiveActions: [[String: String]] = []
                    if let actionsArray = json["interactiveActions"] as? [[String: Any]] {
                        for action in actionsArray {
                            if let id = action["id"] as? String, let title = action["title"] as? String {
                                interactiveActions.append(["id": id, "title": title])
                            }
                        }
                    }
                    
                    DispatchQueue.main.async {
                        self.log("🔔 [MAC BRAIN] Mirroring Alert: \(appName) | isCall: \(isCall) | Actions: \(interactiveActions.count)")
                        self.pushAndroidNotification(appName: appName, title: title, body: body, base64Image: base64Image, actionUrl: actionUrl, interactiveActions: interactiveActions, isCall: isCall)
                    }
                }
            } catch {
                self.log("❌ [MAC BRAIN] JSON Parsing Error: \(error.localizedDescription)")
            }
        }
    }
    
    // ==========================================
    // 2. 💪 THE FAANG UPGRADE: UNIFIED TCP STREAM MUSCLE (PIPELINE)
    // ==========================================
    private func startMuscleListener() {
        do {
            muscleListener = try NWListener(using: .tcp, on: .any)
            muscleListener?.stateUpdateHandler = { [weak self] state in
                if case .ready = state, let port = self?.muscleListener?.port?.rawValue {
                    DispatchQueue.main.async {
                        self?.localMusclePort = port
                        self?.log("💪 [MAC MUSCLE] Unified Stream Catcher Active (Port: \(port))")
                        self?.checkAndStartRadar()
                    }
                }
            }
            muscleListener?.newConnectionHandler = { [weak self] connection in
                self?.handleIncomingMuscleConnection(connection: connection)
            }
            muscleListener?.start(queue: .global(qos: .utility))
        } catch { log("❌ [MAC MUSCLE] Failed to start listener: \(error)") }
    }
    
    private func handleIncomingMuscleConnection(connection: NWConnection) {
        connection.start(queue: .global(qos: .utility))
        
        var headerParsed = false
        var fileHandle: FileHandle?
        var fileURL: URL?
        var intentTag: String = "SAVE"
        var expectedFileSize: Int64 = 0
        var bytesReceived: Int64 = 0
        var lastReportedPercentage: Int = 0
        let diskWriteQueue = DispatchQueue(label: "com.klabs.aurasync.diskWriter", qos: .utility)
        
        func readNextChunk() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 4 * 1024 * 1024) { [weak self] content, _, isComplete, error in
                guard let self = self else { return }
                
                if let data = content, !data.isEmpty {
                    if !headerParsed {
                        if let newlineIndex = data.firstIndex(of: 10) {
                            let headerData = data[..<newlineIndex]
                            let rawData = data[(newlineIndex + 1)...]
                            
                            if let headerStr = String(data: headerData, encoding: .utf8) {
                                let parts = headerStr.components(separatedBy: "|||")
                                let rawFilename = parts.first ?? "unknown.data"
                                let sizeStr = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespacesAndNewlines) : "0"
                                expectedFileSize = Int64(sizeStr) ?? 0
                                
                                var finalFileName = rawFilename
                                if rawFilename.hasPrefix("AUTO_") { intentTag = "AUTO"; finalFileName = String(rawFilename.dropFirst(5)) }
                                else if rawFilename.hasPrefix("SAVE_") { intentTag = "SAVE"; finalFileName = String(rawFilename.dropFirst(5)) }
                                else if rawFilename == "AURASYNC_CLIPBOARD_IMAGE" { intentTag = "CLIPBOARD"; finalFileName = "aurasync_mac_clipboard.png" }
                                
                                do {
                                    let downloadsURL = try FileManager.default.url(for: .downloadsDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                                    var safeURL = downloadsURL.appendingPathComponent(finalFileName)
                                    var counter = 1
                                    while FileManager.default.fileExists(atPath: safeURL.path) {
                                        let nameWithoutExt = safeURL.deletingPathExtension().lastPathComponent
                                        let ext = safeURL.pathExtension
                                        let cleanName = nameWithoutExt.replacingOccurrences(of: "\\([0-9]+\\)$", with: "", options: .regularExpression)
                                        safeURL = downloadsURL.appendingPathComponent("\(cleanName)(\(counter)).\(ext)")
                                        counter += 1
                                    }
                                    FileManager.default.createFile(atPath: safeURL.path, contents: nil, attributes: nil)
                                    fileHandle = try FileHandle(forWritingTo: safeURL)
                                    fileURL = safeURL
                                    headerParsed = true
                                    self.log("🚀 [MUSCLE] Catching: \(finalFileName) (\(expectedFileSize) bytes)")
                                    
                                    if !rawData.isEmpty {
                                        let payload = rawData
                                        diskWriteQueue.async { try? fileHandle?.write(contentsOf: payload) }
                                        bytesReceived += Int64(payload.count)
                                    }
                                } catch {
                                    self.log("❌ File System Error: \(error.localizedDescription)")
                                    connection.cancel()
                                    return
                                }
                            }
                        } else {
                            self.log("❌ [MUSCLE] Stream Corrupted! No Header Found.")
                            connection.cancel()
                            return
                        }
                    } else {
                        let payload = data
                        diskWriteQueue.async { try? fileHandle?.write(contentsOf: payload) }
                        bytesReceived += Int64(payload.count)
                        if expectedFileSize > (10 * 1024 * 1024) {
                            let percentage = Int((Double(bytesReceived) / Double(expectedFileSize)) * 100)
                            if percentage >= lastReportedPercentage + 2 {
                                lastReportedPercentage = percentage
                                self.log("📥 [RECEIVING] \(percentage)% Downloaded...")
                            }
                        }
                    }
                }
                
                if isComplete || error != nil {
                    if let err = error { self.log("❌ [MUSCLE] Stream Broken: \(err.localizedDescription)") }
                    diskWriteQueue.async {
                        try? fileHandle?.close()
                        if error == nil, let url = fileURL {
                            DispatchQueue.main.async {
                                if intentTag == "CLIPBOARD" {
                                    if let imgData = try? Data(contentsOf: url), let image = NSImage(data: imgData) {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setData(imgData, forType: .png)
                                        if let tiffData = image.tiffRepresentation { NSPasteboard.general.setData(tiffData, forType: .tiff) }
                                        self.log("📋 Image pasted to Mac Clipboard! Bomb set.")
                                        self.startTimeBomb(for: NSPasteboard.general.changeCount)
                                    }
                                    try? FileManager.default.removeItem(at: url)
                                } else if intentTag == "AUTO" {
                                    self.log("🚀 [AUTO-OPEN] File saved & opened: \(url.lastPathComponent)")
                                    NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration())
                                } else {
                                    self.log("✅ [JUST SAVE] File saved to Downloads: \(url.lastPathComponent)")
                                    self.pushNativeNotification(for: url)
                                }
                            }
                        }
                    }
                    connection.cancel()
                } else { readNextChunk() }
            }
        }
        readNextChunk()
    }
    
    // ==========================================
    // 3. SMART CLIPBOARD WATCHER & IPC
    // ==========================================
    private func startClipboardWatcher() {
        lastClipboardCount = NSPasteboard.general.changeCount
        clipboardTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let currentCount = NSPasteboard.general.changeCount
            if currentCount != self.lastClipboardCount {
                self.lastClipboardCount = currentCount
                self.processClipboardChange()
            }
        }
        RunLoop.current.add(clipboardTimer!, forMode: .common)
    }
    
    private func processClipboardChange() {
        let pasteboard = NSPasteboard.general
        let intentType = NSPasteboard.PasteboardType("com.klabs.aurasync.intent")
        
        if let secretIntent = pasteboard.string(forType: intentType) {
            if secretIntent == "FILE", let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL], let sharedURL = urls.first {
                self.log("🔗 [IPC] Intercepted FILE from Share Extension!")
                DispatchQueue.main.async { self.askUserForFileAction(filePath: sharedURL.path) }
            } else if secretIntent == "URL", let urlString = pasteboard.string(forType: .string) {
                self.log("🔗 [IPC] Intercepted URL from Share Extension!")
                self.sendTextOrUrlToAndroidBrain(endpoint: "/handoff_url", payload: urlString)
            }
            return
        }
        
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL], let firstURL = urls.first {
            let ext = firstURL.pathExtension.lowercased()
            if ["png", "jpg", "jpeg", "heic", "tiff", "gif", "webp"].contains(ext) {
                self.log("📸 [CLIPBOARD] Image File copied! Forcing into remote Clipboard...")
                self.sendFileToAndroid(filePath: firstURL.path, mode: "CLIPBOARD")
            }
            return
        }
        
        if pasteboard.types?.contains(.tiff) == true || pasteboard.types?.contains(.png) == true {
            if let imgData = pasteboard.data(forType: .tiff) ?? pasteboard.data(forType: .png),
               let bitmap = NSBitmapImageRep(data: imgData),
               let pngData = bitmap.representation(using: .png, properties: [:]) {
                self.log("📸 [RAW CLIPBOARD] Pixels copied! Sending to Android...")
                self.sendImageClipboardToAndroid(pngData: pngData)
                return
            }
        }
        
        if let text = pasteboard.string(forType: .string) {
            self.log("📤 Copied Text: \(text)")
            sendTextOrUrlToAndroidBrain(endpoint: "/clipboard", payload: text)
        }
    }
    
    // ==========================================
    // 4. GIGABIT TRANSFER PROTOCOLS (SENDER)
    // ==========================================
    private func sendTextOrUrlToAndroidBrain(endpoint: String, payload: String) {
        let ip = targetAndroidIP
        let port = targetBrainPort
        guard !ip.isEmpty, port > 0 else { return }
        
        let formattedIP = ip.contains(":") ? "[\(ip)]" : ip
        guard let url = URL(string: "http://\(formattedIP):\(port)\(endpoint)") else { return }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = payload.data(using: .utf8)
        URLSession.shared.dataTask(with: request).resume()
    }
    
    // 🚀 FAANG UPGRADE: The Reverse Trigger Request Builder
    private func fireActionBackToAndroid(actionId: String, replyText: String) {
        let ip = targetAndroidIP
        let port = targetBrainPort
        guard !ip.isEmpty, port > 0 else {
            self.log("❌ [REVERSE TRIGGER] Failed: No active Android connection.")
            return
        }
        
        let formattedIP = ip.contains(":") ? "[\(ip)]" : ip
        guard let url = URL(string: "http://\(formattedIP):\(port)/trigger_action") else { return }
        
        let payloadDict: [String: String] = [
            "actionId": actionId,
            "replyText": replyText
        ]
        
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: payloadDict, options: [])
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.httpBody = jsonData
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            URLSession.shared.dataTask(with: request) { _, response, error in
                if let error = error {
                    self.log("❌ [REVERSE TRIGGER] Network Error: \(error.localizedDescription)")
                } else if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                    self.log("✅ [REVERSE TRIGGER] Action successfully executed on Android!")
                } else {
                    self.log("⚠️ [REVERSE TRIGGER] Action sent, but Android returned an error.")
                }
            }.resume()
        } catch {
            self.log("❌ [REVERSE TRIGGER] JSON Encoding Error.")
        }
    }
    
    private func sendImageClipboardToAndroid(pngData: Data) {
        let tempFileURL = FileManager.default.temporaryDirectory.appendingPathComponent("aurasync_clipboard_temp.png")
        do {
            try pngData.write(to: tempFileURL)
            self.sendFileToAndroid(filePath: tempFileURL.path, mode: "CLIPBOARD")
        } catch { self.log("❌ [CLIPBOARD] Temp image write error: \(error)") }
    }
    
    private func sendFileToAndroid(filePath: String, mode: String) {
        let fileURL = URL(fileURLWithPath: filePath)
        let originalFileName = fileURL.lastPathComponent.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r", with: "")
        let commandFileName = (mode == "CLIPBOARD") ? "AURASYNC_CLIPBOARD_IMAGE" : "\(mode)_\(originalFileName)"
        
        do {
            let fileSize = try FileManager.default.attributesOfItem(atPath: filePath)[.size] as? Int64 ?? 0
            self.log("🚀 [MUSCLE] Initializing Stream: \(commandFileName)")
            self.blastFileInChunksToMuscle(fileURL: fileURL, totalSize: fileSize, commandFileName: commandFileName)
        } catch { self.log("❌ [MUSCLE] File read error: \(error.localizedDescription)") }
    }
    
    private func blastFileInChunksToMuscle(fileURL: URL, totalSize: Int64, commandFileName: String) {
        let ip = targetAndroidIP
        let port = targetMusclePort
        guard !ip.isEmpty, port > 0 else { return }
        
        let connection = NWConnection(host: NWEndpoint.Host(ip), port: NWEndpoint.Port(rawValue: UInt16(port))!, using: .tcp)
        connection.stateUpdateHandler = { [weak self] state in
            if case .ready = state {
                let headerString = "\(commandFileName)|||\(totalSize)\n"
                guard let headerData = headerString.data(using: .utf8) else {
                    connection.cancel()
                    return
                }
                
                connection.send(content: headerData, completion: .contentProcessed { [weak self] error in
                    if error != nil {
                        connection.cancel()
                        return
                    }
                    
                    do {
                        let fileHandle = try FileHandle(forReadingFrom: fileURL)
                        self?.sendNextChunk(fileHandle: fileHandle, connection: connection, totalSent: 0, totalSize: totalSize, lastReportedPercentage: 0)
                    } catch { connection.cancel() }
                })
            }
        }
        connection.start(queue: .global(qos: .utility))
    }
    
    private func sendNextChunk(fileHandle: FileHandle, connection: NWConnection, totalSent: Int64, totalSize: Int64, lastReportedPercentage: Int) {
        let chunkSize = 256 * 1024
        do {
            if let chunkData = try fileHandle.read(upToCount: chunkSize) {
                connection.send(content: chunkData, completion: .contentProcessed { [weak self] error in
                    if error != nil {
                        try? fileHandle.close()
                        connection.cancel()
                        return
                    }
                    let newTotal = totalSent + Int64(chunkData.count)
                    var currentReported = lastReportedPercentage
                    
                    if totalSize > (10 * 1024 * 1024) {
                        let percentage = Int((Double(newTotal) / Double(totalSize)) * 100)
                        if percentage >= lastReportedPercentage + 2 {
                            currentReported = percentage
                            self?.log("⏳ [MUSCLE PROGRESS] \(percentage)% Sent...")
                        }
                    }
                    
                    self?.sendNextChunk(fileHandle: fileHandle, connection: connection, totalSent: newTotal, totalSize: totalSize, lastReportedPercentage: currentReported)
                })
            } else {
                self.log("✅ [MUSCLE] Gigabit File Stream Complete!")
                try? fileHandle.close()
                connection.cancel()
            }
        } catch {
            try? fileHandle.close()
            connection.cancel()
        }
    }
    
    // ==========================================
    // 5. NATIVE MAC POPUP (SHARE EXTENSION)
    // ==========================================
    private func askUserForFileAction(filePath: String) {
        let alert = NSAlert()
        alert.messageText = "AuraSync Transfer"
        alert.informativeText = "What do you want the target device to do with this file?"
        alert.addButton(withTitle: "Auto-Open 🚀")
        alert.addButton(withTitle: "Just Save 📥")
        alert.addButton(withTitle: "Cancel")
        
        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            self.sendFileToAndroid(filePath: filePath, mode: "AUTO")
        } else if response == .alertSecondButtonReturn {
            self.sendFileToAndroid(filePath: filePath, mode: "SAVE")
        }
    }
    
    // ==========================================
    // 6. THE TIME BOMB (PRIVACY GUARD)
    // ==========================================
    private func startTimeBomb(for targetChangeCount: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 600) { [weak self] in
            guard let self = self else { return }
            if NSPasteboard.general.changeCount == targetChangeCount {
                NSPasteboard.general.clearContents()
                self.log("💣 Time Bomb: Cleared Clipboard Data for Privacy!")
            }
        }
    }
    
    // ==========================================
    // LOGGING UTILITY (Memory Leak Proof)
    // ==========================================
    private func log(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let timeString = formatter.string(from: Date())
        let logLine = "[\(timeString)] \(message)\n"
        
        DispatchQueue.main.async {
            self.systemLogs += logLine
            
            if self.systemLogs.count > 3000 {
                self.systemLogs = String(self.systemLogs.suffix(1500))
            }
        }
    }
}
