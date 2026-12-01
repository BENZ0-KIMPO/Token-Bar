import AppKit
import Foundation
import ApplicationServices

class TokenService: NSObject {
    var totalChats: Int = 0
    var totalTokens: Int = 0
    var isBionicRunning: Bool = false
    var isOllamaRunning: Bool = false
    var bionicLogsAccessible: Bool = false
    var ollamaDbAccessible: Bool = false
    var lastUpdated: Date?
    
    var bionicChats: Int = 0
    var bionicTokens: Int = 0
    var ollamaChats: Int = 0
    var ollamaTokens: Int = 0
    
    private var timer: Timer?
    private let pollingInterval: TimeInterval = 5.0
    
    override init() {
        super.init()
        print("🔵 TokenService initialized")
        startPolling()
    }
    
    deinit { stopTimer() }
    
    func startPolling() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: pollingInterval, repeats: true) { [weak self] _ in
            self?.updateTokenCount()
        }
        print("🔵 Starting polling timer")
        self.updateTokenCount()
    }
    
    func stopTimer() { timer?.invalidate(); timer = nil }
    
    func restartTimer() {
        print("🔄 Restarting widget timer...")
        stopTimer(); startPolling()
        print("✅ Widget timer restarted")
    }
    
    func fetchTokenCount() {
        print("🔄 Manual reload requested")
        updateTokenCount()
    }
    
    private func updateTokenCount() {
        isBionicRunning = NSRunningApplication.runningApplications(withBundleIdentifier: "ai.elementlabs.bionic").isEmpty == false
        // Check for Ollama main app (not just background service)
        let ollamaApps = NSRunningApplication.runningApplications(withBundleIdentifier: "com.electron.ollama")
        isOllamaRunning = ollamaApps.contains { $0.activationPolicy == .regular }
        
        bionicLogsAccessible = FileManager.default.fileExists(atPath: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".lmstudio/apps/bionic/server-logs").path)
        ollamaDbAccessible = FileManager.default.fileExists(atPath: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Ollama/db.sqlite").path)
        
        let bionicResult = parseBionicLogs()
        bionicChats = bionicResult.chats
        bionicTokens = bionicResult.tokens
        
        let ollamaResult = parseOllamaDatabase()
        ollamaChats = ollamaResult.chats
        ollamaTokens = ollamaResult.tokens
        
        totalChats = bionicChats + ollamaChats
        totalTokens = bionicTokens + ollamaTokens
        lastUpdated = Date()
    }
    
    struct ParseResult { var chats: Int; var tokens: Int }
    
    private func parseBionicLogs() -> ParseResult {
        var totalChats = 0
        var totalTokens = 0
        
        let logBaseDir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".lmstudio/apps/bionic/server-logs")
        guard FileManager.default.fileExists(atPath: logBaseDir.path) else { return ParseResult(chats: 0, tokens: 0) }
        
        var allLogFiles: [URL] = []
        let enumerator = FileManager.default.enumerator(at: logBaseDir, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles)
        while let url = enumerator?.nextObject() as? URL { if url.pathExtension == "log" { allLogFiles.append(url) } }
        
        guard !allLogFiles.isEmpty else { return ParseResult(chats: 0, tokens: 0) }
        guard let latestLogFile = allLogFiles.max(by: { (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast < (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast }) else { return ParseResult(chats: 0, tokens: 0) }
        
        guard let data = try? Data(contentsOf: latestLogFile), let content = String(data: data, encoding: .utf8) else { return ParseResult(chats: 0, tokens: 0) }
        
        let pattern = #"Chat completion:\s*model=[^,]+,\s*(\d+)\s*tokens\s*in\s*[\d.]+\s*s\s*\([^)]+tok/s\),\s*prompt:\s*(\d+)"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: []) {
            let matches = regex.matches(in: content, options: [], range: NSRange(content.startIndex..., in: content))
            for match in matches {
                totalChats += 1
                if let outputRange = Range(match.range(at: 1), in: content), let promptRange = Range(match.range(at: 2), in: content) {
                    let outputTokens = Int(String(content[outputRange])) ?? 0
                    let promptTokens = Int(String(content[promptRange])) ?? 0
                    totalTokens += promptTokens + outputTokens
                }
            }
        }
        return ParseResult(chats: totalChats, tokens: totalTokens)
    }
    
    private func parseOllamaDatabase() -> ParseResult {
        let dbPath = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Ollama/db.sqlite")
        guard FileManager.default.fileExists(atPath: dbPath.path) else { return ParseResult(chats: 0, tokens: 0) }
        
        guard let chatsResult = executeSQLiteQuery(dbPath.path, "SELECT COUNT(*) FROM chats"), let chats = Int(chatsResult) else { return ParseResult(chats: 0, tokens: 0) }
        guard let charResult = executeSQLiteQuery(dbPath.path, "SELECT SUM(length(content)) FROM messages"), let totalChars = Int(charResult) else { return ParseResult(chats: chats, tokens: 0) }
        
        return ParseResult(chats: chats, tokens: totalChars / 4)
    }
    
    private func executeSQLiteQuery(_ dbPath: String, _ query: String) -> String? {
        let task = Process()
        let pipe = Pipe()
        task.executableURL = URL(fileURLWithPath: "/bin/bash")
        task.arguments = ["-c", "sqlite3 \"\(dbPath)\" \"\(query)\" 2>/dev/null"]
        task.standardOutput = pipe
        task.standardError = pipe
        do {
            try task.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch { return nil }
    }
    
    func formatNumberWithCommas(_ number: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: number)) ?? "\(number)"
    }
    
    func formatNumberAbbreviated(_ number: Int) -> String {
        if number >= 1_000_000_000_000 { return String(format: "%.1fT", Double(number) / 1_000_000_000_000.0) }
        else if number >= 1_000_000_000 { return String(format: "%.1fB", Double(number) / 1_000_000_000.0) }
        else if number >= 1_000_000 { return String(format: "%.1fM", Double(number) / 1_000_000.0) }
        else if number >= 1_000 { return String(format: "%.1fK", Double(number) / 1_000.0) }
        else { return "\(number)" }
    }
    
    // Cost calculation: HK$3.00 per 1M tokens
    func calculateEstimatedCost() -> Double {
        return Double(totalTokens) / 1_000_000.0 * 3.00
    }
    
    func formatCost(_ cost: Double) -> String {
        return String(format: "HK$%.2f", cost)
    }
    
    func getWidgetDisplay() -> String {
        let tokenDisplay = formatNumberAbbreviated(totalTokens)
        let cost = calculateEstimatedCost()
        return "Ⓣ \(tokenDisplay)  |  ~\(formatCost(cost))"
    }
}

class MenuBarController {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var tokenService: TokenService
    
    init() {
        self.tokenService = TokenService()
        setupStatusItem()
        setupPopover()
        updateButtonTitle()
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in self?.updateButtonTitle() }
    }
    
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button { button.action = #selector(togglePopover); button.target = self }
    }
    
    private func setupPopover() {
        popover = NSPopover()
        popover?.contentSize = NSSize(width: 450, height: 520)
        popover?.behavior = .transient
        popover?.contentViewController = createPopoverContent()
    }
    
    private func createPopoverContent() -> NSViewController {
        let viewController = NSViewController()
        let contentView = PopoverContentView(tokenService: tokenService)
        viewController.view = contentView
        return viewController
    }
    
    private func updateButtonTitle() {
        guard let button = statusItem?.button else { return }
        button.title = tokenService.getWidgetDisplay()
    }
    
    @objc private func togglePopover() {
        if let popover = popover {
            if popover.isShown { popover.close() }
            else { guard let statusItem = statusItem, let button = statusItem.button else { return }; popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY) }
        }
    }
}

class PopoverContentView: NSView {
    private var tokenService: TokenService
    private var reloadButton: NSButton!
    private var restartButton: NSButton!
    private var closeButton: NSButton!
    private var totalChatsLabel: NSTextField!
    private var totalTokensLabel: NSTextField!
    private var bionicChatsLabel: NSTextField!
    private var bionicTokensLabel: NSTextField!
    private var bionicRunningLabel: NSTextField!
    private var bionicAccessLabel: NSTextField!
    private var ollamaChatsLabel: NSTextField!
    private var ollamaTokensLabel: NSTextField!
    private var ollamaRunningLabel: NSTextField!
    private var ollamaAccessLabel: NSTextField!
    private var visualEffectView: NSVisualEffectView!
    
    init(tokenService: TokenService) {
        self.tokenService = tokenService
        super.init(frame: NSRect(x: 0, y: 0, width: 450, height: 520))
        setupView()
    }
    
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    
    private func setupView() {
        // Add Liquid Glass material effect (macOS 27)
        visualEffectView = NSVisualEffectView()
        visualEffectView.material = .popover
        visualEffectView.blendingMode = .behindWindow
        visualEffectView.state = .active
        visualEffectView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(visualEffectView)
        
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.cornerRadius = 14
        layer?.cornerCurve = .continuous
        
        // Title
        let titleLabel = NSTextField(labelWithString: "Token Bar - More Info")
        titleLabel.font = NSFont.boldSystemFont(ofSize: 16)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)
        
        // Divider
        let divider1 = NSBox()
        divider1.boxType = .separator
        divider1.translatesAutoresizingMaskIntoConstraints = false
        addSubview(divider1)
        
        // Total section
        totalChatsLabel = NSTextField(labelWithString: "Total Chats / Sections: 0")
        totalChatsLabel.font = NSFont.systemFont(ofSize: 13)
        totalChatsLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(totalChatsLabel)
        
        totalTokensLabel = NSTextField(labelWithString: "Total Tokens: 0")
        totalTokensLabel.font = NSFont.systemFont(ofSize: 13)
        totalTokensLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(totalTokensLabel)
        
        // Divider
        let divider2 = NSBox()
        divider2.boxType = .separator
        divider2.translatesAutoresizingMaskIntoConstraints = false
        addSubview(divider2)
        
        // Bionic section
        let bionicTitle = NSTextField(labelWithString: "Bionic.app (LM Studio Bionic)")
        bionicTitle.font = NSFont.boldSystemFont(ofSize: 13)
        bionicTitle.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bionicTitle)
        
        bionicChatsLabel = NSTextField(labelWithString: "   Chats/Sections: 0")
        bionicChatsLabel.font = NSFont.systemFont(ofSize: 13)
        bionicChatsLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bionicChatsLabel)
        
        bionicTokensLabel = NSTextField(labelWithString: "   Tokens: 0")
        bionicTokensLabel.font = NSFont.systemFont(ofSize: 13)
        bionicTokensLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bionicTokensLabel)
        
        bionicRunningLabel = NSTextField(labelWithString: "   App Running: False")
        bionicRunningLabel.font = NSFont.systemFont(ofSize: 13)
        bionicRunningLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bionicRunningLabel)
        
        bionicAccessLabel = NSTextField(labelWithString: "   Log Access: Unavailable")
        bionicAccessLabel.font = NSFont.systemFont(ofSize: 13)
        bionicAccessLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bionicAccessLabel)
        
        // Divider
        let divider3 = NSBox()
        divider3.boxType = .separator
        divider3.translatesAutoresizingMaskIntoConstraints = false
        addSubview(divider3)
        
        // Ollama section
        let ollamaTitle = NSTextField(labelWithString: "Ollama.app (Ollama)")
        ollamaTitle.font = NSFont.boldSystemFont(ofSize: 13)
        ollamaTitle.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ollamaTitle)
        
        ollamaChatsLabel = NSTextField(labelWithString: "   Chats: 0")
        ollamaChatsLabel.font = NSFont.systemFont(ofSize: 13)
        ollamaChatsLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ollamaChatsLabel)
        
        ollamaTokensLabel = NSTextField(labelWithString: "   Tokens: 0")
        ollamaTokensLabel.font = NSFont.systemFont(ofSize: 13)
        ollamaTokensLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ollamaTokensLabel)
        
        ollamaRunningLabel = NSTextField(labelWithString: "   App Running: False")
        ollamaRunningLabel.font = NSFont.systemFont(ofSize: 13)
        ollamaRunningLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ollamaRunningLabel)
        
        ollamaAccessLabel = NSTextField(labelWithString: "   SQLite Access: Unavailable")
        ollamaAccessLabel.font = NSFont.systemFont(ofSize: 13)
        ollamaAccessLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(ollamaAccessLabel)
        
        // Final divider
        let divider4 = NSBox()
        divider4.boxType = .separator
        divider4.translatesAutoresizingMaskIntoConstraints = false
        addSubview(divider4)
        
        // Buttons
        reloadButton = NSButton(title: "Manual Reload", target: self, action: #selector(reloadClicked))
        reloadButton.bezelStyle = .rounded
        reloadButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(reloadButton)
        
        restartButton = NSButton(title: "Force Restart", target: self, action: #selector(restartClicked))
        restartButton.bezelStyle = .rounded
        restartButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(restartButton)
        
        closeButton = NSButton(title: "Force Quit", target: self, action: #selector(closeClicked))
        closeButton.bezelStyle = .rounded
        closeButton.contentTintColor = NSColor.systemRed
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(closeButton)
        
        // Add visual effect view constraints to fill entire view
        NSLayoutConstraint.activate([
            visualEffectView.topAnchor.constraint(equalTo: topAnchor),
            visualEffectView.leadingAnchor.constraint(equalTo: leadingAnchor),
            visualEffectView.trailingAnchor.constraint(equalTo: trailingAnchor),
            visualEffectView.bottomAnchor.constraint(equalTo: bottomAnchor),
            
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            titleLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            
            divider1.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 16),
            divider1.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            divider1.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            
            totalChatsLabel.topAnchor.constraint(equalTo: divider1.bottomAnchor, constant: 16),
            totalChatsLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            totalTokensLabel.topAnchor.constraint(equalTo: totalChatsLabel.bottomAnchor, constant: 4),
            totalTokensLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            divider2.topAnchor.constraint(equalTo: totalTokensLabel.bottomAnchor, constant: 16),
            divider2.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            divider2.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            
            bionicTitle.topAnchor.constraint(equalTo: divider2.bottomAnchor, constant: 16),
            bionicTitle.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            bionicChatsLabel.topAnchor.constraint(equalTo: bionicTitle.bottomAnchor, constant: 4),
            bionicChatsLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            bionicTokensLabel.topAnchor.constraint(equalTo: bionicChatsLabel.bottomAnchor, constant: 2),
            bionicTokensLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            bionicRunningLabel.topAnchor.constraint(equalTo: bionicTokensLabel.bottomAnchor, constant: 2),
            bionicRunningLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            bionicAccessLabel.topAnchor.constraint(equalTo: bionicRunningLabel.bottomAnchor, constant: 2),
            bionicAccessLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            divider3.topAnchor.constraint(equalTo: bionicAccessLabel.bottomAnchor, constant: 16),
            divider3.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            divider3.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            
            ollamaTitle.topAnchor.constraint(equalTo: divider3.bottomAnchor, constant: 16),
            ollamaTitle.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            ollamaChatsLabel.topAnchor.constraint(equalTo: ollamaTitle.bottomAnchor, constant: 4),
            ollamaChatsLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            ollamaTokensLabel.topAnchor.constraint(equalTo: ollamaChatsLabel.bottomAnchor, constant: 2),
            ollamaTokensLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            ollamaRunningLabel.topAnchor.constraint(equalTo: ollamaTokensLabel.bottomAnchor, constant: 2),
            ollamaRunningLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            ollamaAccessLabel.topAnchor.constraint(equalTo: ollamaRunningLabel.bottomAnchor, constant: 2),
            ollamaAccessLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            
            divider4.topAnchor.constraint(equalTo: ollamaAccessLabel.bottomAnchor, constant: 16),
            divider4.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            divider4.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            
            reloadButton.topAnchor.constraint(equalTo: divider4.bottomAnchor, constant: 20),
            reloadButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            reloadButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            reloadButton.heightAnchor.constraint(equalToConstant: 36),
            
            restartButton.topAnchor.constraint(equalTo: reloadButton.bottomAnchor, constant: 8),
            restartButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            restartButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            restartButton.heightAnchor.constraint(equalToConstant: 36),
            
            closeButton.topAnchor.constraint(equalTo: restartButton.bottomAnchor, constant: 8),
            closeButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            closeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            closeButton.heightAnchor.constraint(equalToConstant: 36),
            
            closeButton.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -20),
        ])
        
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in self?.updateUI() }
    }
    
    private func updateUI() {
        totalChatsLabel.stringValue = "Total Chats / Sections: \(tokenService.totalChats)"
        totalTokensLabel.stringValue = "Total Tokens: \(tokenService.formatNumberWithCommas(tokenService.totalTokens))"
        
        bionicChatsLabel.stringValue = "   Chats/Sections: \(tokenService.formatNumberWithCommas(tokenService.bionicChats))"
        bionicTokensLabel.stringValue = "   Tokens: \(tokenService.formatNumberWithCommas(tokenService.bionicTokens))"
        bionicRunningLabel.stringValue = "   App Running: \(tokenService.isBionicRunning ? "True" : "False")"
        bionicAccessLabel.stringValue = "   Log Access: \(tokenService.bionicLogsAccessible ? "Available" : "Unavailable")"
        
        ollamaChatsLabel.stringValue = "   Chats: \(tokenService.formatNumberWithCommas(tokenService.ollamaChats))"
        ollamaTokensLabel.stringValue = "   Tokens: \(tokenService.formatNumberWithCommas(tokenService.ollamaTokens))"
        ollamaRunningLabel.stringValue = "   App Running: \(tokenService.isOllamaRunning ? "True" : "False")"
        ollamaAccessLabel.stringValue = "   SQLite Access: \(tokenService.ollamaDbAccessible ? "Available" : "Unavailable")"
    }
    
    @objc private func reloadClicked() { tokenService.fetchTokenCount(); updateUI() }
    @objc private func restartClicked() { tokenService.restartTimer() }
    @objc private func closeClicked() { NSApp.terminate(nil) }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        menuBarController = MenuBarController()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { return false }
}

func main() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}

main()
