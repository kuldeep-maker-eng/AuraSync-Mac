import Cocoa
import UniformTypeIdentifiers // 🔥 NEW: Modern Apple standard for Type checking

class ShareViewController: NSViewController {

    override var nibName: NSNib.Name? {
        return NSNib.Name("ShareViewController")
    }

    override func loadView() {
        super.loadView()
    }
    
    override func viewDidAppear() {
        super.viewDidAppear()
        // Hide the default UI instantly to make it feel like magic
        self.view.window?.isOpaque = false
        self.view.window?.backgroundColor = NSColor.clear
        
        processSharedItems()
    }
    
    private func processSharedItems() {
        guard let extensionItems = extensionContext?.inputItems as? [NSExtensionItem] else {
            cancelExtension()
            return
        }
        
        for item in extensionItems {
            guard let attachments = item.attachments else { continue }
            
            for provider in attachments {
                
                // 📂 1. Check for FILE URLs first (e.g., PDF, Video, Image)
                if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                    provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { (item, error) in
                        if let url = item as? URL {
                            self.handoffToMainApp(type: "FILE", data: url.path)
                        } else if let urlData = item as? Data, let urlString = String(data: urlData, encoding: .utf8), let url = URL(string: urlString) {
                             self.handoffToMainApp(type: "FILE", data: url.path)
                        } else {
                            self.cancelExtension()
                        }
                    }
                    return
                }
                
                // 🔗 2. Check for WEB URLs (e.g., Safari, Chrome, YouTube links)
                if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                    provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { (item, error) in
                        if let url = item as? URL {
                            self.handoffToMainApp(type: "URL", data: url.absoluteString)
                        } else if let urlData = item as? Data, let urlString = String(data: urlData, encoding: .utf8) {
                            self.handoffToMainApp(type: "URL", data: urlString)
                        } else {
                            self.cancelExtension()
                        }
                    }
                    return
                }
                
                // 📝 3. Check for Plain Text Selection
                if provider.hasItemConformingToTypeIdentifier(UTType.text.identifier) {
                    provider.loadItem(forTypeIdentifier: UTType.text.identifier, options: nil) { (item, error) in
                        if let text = item as? String {
                            self.handoffToMainApp(type: "TEXT", data: text)
                        } else {
                            self.cancelExtension()
                        }
                    }
                    return
                }
            }
        }
        cancelExtension()
    }
    
    // 🧠 Sends the intercepted payload to KLabsMacBrain using Zero-Cost IPC
    private func handoffToMainApp(type: String, data: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        
        // Setting our Secret Intent Flag
        let intentType = NSPasteboard.PasteboardType("com.klabs.aurasync.intent")
        pasteboard.setString(type, forType: intentType)
        
        if type == "FILE" {
            let fileURL = URL(fileURLWithPath: data)
            pasteboard.writeObjects([fileURL as NSURL])
        } else {
            // For URLs and Text
            pasteboard.setString(data, forType: .string)
        }
        
        // Silently close the share window
        DispatchQueue.main.async {
            self.extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
        }
    }
    
    private func cancelExtension() {
        DispatchQueue.main.async {
            self.extensionContext?.cancelRequest(withError: NSError(domain: "AuraSync", code: 0, userInfo: nil))
        }
    }
}
