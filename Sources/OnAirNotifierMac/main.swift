import AppKit
import CoreAudio
import CoreMediaIO
import Foundation
import ServiceManagement
import UserNotifications



final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var notificationsMenuItem: NSMenuItem!
    private var launchAtLoginMenuItem: NSMenuItem!
    private var showMenuBarTextMenuItem: NSMenuItem!
    private var monitor: MediaMonitor!
    private var settingsWindowController: SettingsWindowController?
    private var lastRenderedState: MediaState?
    private var blinkTimer: Timer?
    private var blinkPhase = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)
        print("bundlePath:", Bundle.main.bundlePath)
        print("bundleID:", Bundle.main.bundleIdentifier ?? "nil")
        print("executable:", Bundle.main.executablePath ?? "nil")
        print("icon:", Bundle.main.object(forInfoDictionaryKey: "CFBundleIconFile") ?? "nil")

        NSApp.setActivationPolicy(.accessory)
        _ = DeviceNotificationCenter.shared
        NSApp.applicationIconImage = Bundle.main.appIconImage

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.font = .systemFont(ofSize: 15, weight: .semibold)
        statusItem.button?.imagePosition = .imageLeading
        statusItem.menu = makeMenu()

        monitor = MediaMonitor(
            settings: AppSettings.shared,
            deviceClient: OnAirDeviceClient(settings: AppSettings.shared),
            onUpdate: { [weak self] state in
                DispatchQueue.main.async {
                    self?.render(state)
                }
            }
        )
        monitor.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        blinkTimer?.invalidate()
        monitor.stop(sendMediaOff: true)
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Status wird ermittelt ...", action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Jetzt aktualisieren", action: #selector(refreshNow), keyEquivalent: "r"))
        menu.addItem(NSMenuItem(title: "OnAir-Light im Browser öffnen", action: #selector(openDevice), keyEquivalent: "o"))
        notificationsMenuItem = NSMenuItem(title: "Nachrichten aktivieren", action: #selector(toggleNotifications), keyEquivalent: "n")
        menu.addItem(notificationsMenuItem)
        launchAtLoginMenuItem = NSMenuItem(title: "Beim Systemstart mitstarten", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        menu.addItem(launchAtLoginMenuItem)
        showMenuBarTextMenuItem = NSMenuItem(title: "Text in der Menüleiste anzeigen", action: #selector(toggleMenuBarText), keyEquivalent: "")
        menu.addItem(showMenuBarTextMenuItem)
        menu.addItem(NSMenuItem(title: "Einstellungen ...", action: #selector(showSettings), keyEquivalent: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Beenden", action: #selector(quit), keyEquivalent: "q"))
        updateMenuItems()
        return menu
    }

    private func render(_ state: MediaState) {
        lastRenderedState = state
        updateBlinkTimer(for: state)
        renderStatusItem(state)
        statusItem.menu?.item(at: 0)?.title = state.menuTitle
        updateMenuItems()
    }

    private func renderStatusItem(_ state: MediaState) {
        let symbolName: String
        let statusText = AppSettings.shared.showMenuBarText ? " OnAir" : ""

        switch (state.cameraActive, state.microphoneActive, blinkPhase) {
        case (true, _, true), (_, true, true):
            symbolName = "circle.fill"
        case (true, true, false):
            symbolName = "web.camera.fill"
        case (true, false, false):
            symbolName = "video.fill"
        case (false, true, false):
            symbolName = "mic.fill"
        case (false, false, _):
            symbolName = "circle"
        }

        statusItem.button?.image = NSImage.whiteSymbol(named: symbolName, accessibilityDescription: "OnAir status")
        statusItem.button?.contentTintColor = nil
        statusItem.button?.attributedTitle = NSAttributedString(
            string: statusText,
            attributes: [
                .foregroundColor: NSColor.white,
                .font: NSFont.systemFont(ofSize: 15, weight: .semibold)
            ]
        )
    }

    private func updateBlinkTimer(for state: MediaState) {
        if state.isAnyActive {
            if blinkTimer == nil {
                blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.55, repeats: true) { [weak self] _ in
                    guard let self, let state = self.lastRenderedState else { return }
                    self.blinkPhase.toggle()
                    self.renderStatusItem(state)
                }
            }
        } else {
            blinkTimer?.invalidate()
            blinkTimer = nil
            blinkPhase = false
        }
    }

    @objc private func refreshNow() {
        monitor.refreshNow()
    }

    @objc private func openDevice() {
        guard let url = URL(string: AppSettings.shared.baseURL) else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func toggleNotifications() {
        let enabled = !AppSettings.shared.notificationsEnabled

        if enabled {
            DeviceNotificationCenter.shared.enableNotifications { [weak self] _ in
                self?.updateMenuItems()
            }
        } else {
            AppSettings.shared.notificationsEnabled = false
            updateMenuItems()
        }
    }

    @objc private func toggleLaunchAtLogin() {
        AppSettings.shared.launchAtLogin.toggle()
        updateMenuItems()
    }

    @objc private func toggleMenuBarText() {
        AppSettings.shared.showMenuBarText.toggle()
        if let lastRenderedState {
            renderStatusItem(lastRenderedState)
        }
        updateMenuItems()
    }

    private func updateMenuItems() {
        guard let notificationsMenuItem else { return }
        notificationsMenuItem.title = "Nachrichten aktivieren"
        notificationsMenuItem.state = AppSettings.shared.notificationsEnabled ? .on : .off
        launchAtLoginMenuItem?.state = AppSettings.shared.launchAtLogin ? .on : .off
        showMenuBarTextMenuItem?.state = AppSettings.shared.showMenuBarText ? .on : .off
    }

    @objc private func showSettings() {
        let controller = settingsWindowController ?? SettingsWindowController(settings: AppSettings.shared) { [weak self] in
            self?.monitor.refreshNow(forceNotifyDevice: true)
            self?.updateMenuItems()
        }
        settingsWindowController = controller
        NSApp.activate(ignoringOtherApps: true)
        controller.showWindow(nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

struct MediaState: Equatable {
    var cameraActive: Bool
    var microphoneActive: Bool
    var lastDeviceError: String?

    var isAnyActive: Bool {
        cameraActive || microphoneActive
    }

    var menuTitle: String {
        let camera = cameraActive ? "Kamera: aktiv" : "Kamera: aus"
        let microphone = microphoneActive ? "Mikrofon: aktiv" : "Mikrofon: aus"
        if let lastDeviceError {
            return "\(camera), \(microphone) - \(lastDeviceError)"
        }
        return "\(camera), \(microphone)"
    }
}

final class MediaMonitor {
    private let settings: AppSettings
    private let deviceClient: OnAirDeviceClient
    private let detector = MediaActivityDetector()
    private let notificationCenter = DeviceNotificationCenter.shared
    private let onUpdate: (MediaState) -> Void
    private var timer: Timer?
    private var lastState = MediaState(cameraActive: false, microphoneActive: false)
    private var lastObservedState: MediaState?
    private var lastSentCamera: Bool?
    private var lastSentMicrophone: Bool?
    private var stableMicrophoneActive: Bool?
    private var pendingMicrophoneActive: Bool?
    private var pendingMicrophoneCount = 0

    init(settings: AppSettings, deviceClient: OnAirDeviceClient, onUpdate: @escaping (MediaState) -> Void) {
        self.settings = settings
        self.deviceClient = deviceClient
        self.onUpdate = onUpdate
    }

    func start() {
        refreshNow(forceNotifyDevice: true)
        timer = Timer.scheduledTimer(withTimeInterval: settings.pollInterval, repeats: true) { [weak self] _ in
            self?.refreshNow()
        }
    }

    func stop(sendMediaOff: Bool) {
        timer?.invalidate()
        timer = nil
        if sendMediaOff {
            Task {
                _ = await deviceClient.send(.mediaOff)
            }
        }
    }

    func refreshNow(forceNotifyDevice: Bool = false) {
        let camera = detector.isCameraActive()
        let microphone = stabilizedMicrophoneState(from: detector.isMicrophoneActive())
        var state = MediaState(cameraActive: camera, microphoneActive: microphone)
        sendDeviceNotificationsIfNeeded(for: state)
        onUpdate(state)

        Task {
            if forceNotifyDevice || lastSentMicrophone != microphone {
                let result = await deviceClient.send(microphone ? .microphoneOn : .microphoneOff)
                if case let .failure(error) = result {
                    state.lastDeviceError = "REST-Fehler: \(error.localizedDescription)"
                } else {
                    lastSentMicrophone = microphone
                }
            }

            if forceNotifyDevice || lastSentCamera != camera {
                let result = await deviceClient.send(camera ? .cameraOn : .cameraOff)
                if case let .failure(error) = result {
                    state.lastDeviceError = "REST-Fehler: \(error.localizedDescription)"
                } else {
                    lastSentCamera = camera
                }
            }

            if state != lastState {
                lastState = state
                onUpdate(state)
            }
        }
    }

    private func stabilizedMicrophoneState(from rawValue: Bool) -> Bool {
        guard let currentStableValue = stableMicrophoneActive else {
            stableMicrophoneActive = rawValue
            pendingMicrophoneActive = rawValue
            pendingMicrophoneCount = 1
            return rawValue
        }

        if rawValue == currentStableValue {
            pendingMicrophoneActive = rawValue
            pendingMicrophoneCount = 0
            return currentStableValue
        }

        if pendingMicrophoneActive == rawValue {
            pendingMicrophoneCount += 1
        } else {
            pendingMicrophoneActive = rawValue
            pendingMicrophoneCount = 1
        }

        if pendingMicrophoneCount >= 2 {
            stableMicrophoneActive = rawValue
            pendingMicrophoneCount = 0
            return rawValue
        }

        return currentStableValue
    }

    private func sendDeviceNotificationsIfNeeded(for state: MediaState) {
        defer {
            lastObservedState = state
        }

        guard let previous = lastObservedState else { return }

        if previous.cameraActive != state.cameraActive {
            notificationCenter.send(deviceName: "Kamera", isActive: state.cameraActive, settings: settings)
        }

        if previous.microphoneActive != state.microphoneActive {
            notificationCenter.send(deviceName: "Mikrofon", isActive: state.microphoneActive, settings: settings)
        }
    }
}

final class DeviceNotificationCenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = DeviceNotificationCenter()

    private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
    }

    func enableNotifications(completion: ((Bool) -> Void)? = nil) {
        ensureAuthorization { granted in
            if granted {
                self.sendRaw(title: "OnAir Notifier", body: "Nachrichten sind aktiviert.")
            }
            completion?(granted)
        }
    }

    func send(deviceName: String, isActive: Bool, settings: AppSettings) {
        guard settings.notificationsEnabled else { return }

        center.getNotificationSettings { [weak self] notificationSettings in
            guard let self else { return }

            if notificationSettings.authorizationStatus == .notDetermined {
                self.enableNotifications()
                return
            }

            guard notificationSettings.authorizationStatus.allowsDelivery else {
                AppSettings.shared.notificationsEnabled = false
                return
            }

            self.sendRaw(title: "OnAir Notifier", body: "\(deviceName) ist jetzt \(isActive ? "aktiv" : "inaktiv").")
        }
    }

    private func ensureAuthorization(completion: @escaping (Bool) -> Void) {
        center.getNotificationSettings { [weak self] notificationSettings in
            guard let self else { return }

            if notificationSettings.authorizationStatus.allowsDelivery {
                AppSettings.shared.notificationsEnabled = true
                DispatchQueue.main.async {
                    completion(true)
                }
                return
            }

            guard notificationSettings.authorizationStatus == .notDetermined else {
                AppSettings.shared.notificationsEnabled = false
                NSLog("Notification authorization is not available: \(notificationSettings.authorizationStatus.rawValue)")
                DispatchQueue.main.async {
                    completion(false)
                }
                return
            }

            self.center.requestAuthorization(options: [.alert, .sound]) { granted, error in
                if let error {
                    NSLog("Unable to request notification authorization: \(error.localizedDescription)")
                }

                AppSettings.shared.notificationsEnabled = granted
                DispatchQueue.main.async {
                    completion(granted)
                }
            }
        }
    }

    private func sendRaw(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        if #available(macOS 12.0, *) {
            content.interruptionLevel = .active
        }

        let request = UNNotificationRequest(
            identifier: "onair-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        center.add(request) { error in
            if let error {
                NSLog("Unable to send notification: \(error.localizedDescription)")
            }
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

private extension Bundle {
    var appIconImage: NSImage? {
        if let iconFile = object(forInfoDictionaryKey: "CFBundleIconFile") as? String {
            let resourceName = (iconFile as NSString).deletingPathExtension
            let fileExtension = (iconFile as NSString).pathExtension.isEmpty ? "icns" : (iconFile as NSString).pathExtension
            if let iconURL = url(forResource: resourceName, withExtension: fileExtension),
               let image = NSImage(contentsOf: iconURL) {
                return image
            }
        }

        return NSImage(named: NSImage.applicationIconName)
    }
}

private extension UNAuthorizationStatus {
    var allowsDelivery: Bool {
        switch self {
        case .authorized, .provisional:
            return true
        case .notDetermined, .denied:
            return false
        @unknown default:
            return false
        }
    }
}

private extension NSImage {
    static func whiteSymbol(named name: String, accessibilityDescription: String) -> NSImage? {
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: accessibilityDescription) else {
            return nil
        }

        let image = NSImage(size: symbol.size)
        image.lockFocus()
        symbol.draw(
            in: NSRect(origin: .zero, size: symbol.size),
            from: .zero,
            operation: .sourceOver,
            fraction: 1
        )
        NSColor.white.set()
        NSRect(origin: .zero, size: symbol.size).fill(using: .sourceIn)
        image.unlockFocus()
        image.isTemplate = false
        return image
    }
}

final class OnAirDeviceClient {
    enum Command {
        case microphoneOn
        case microphoneOff
        case cameraOn
        case cameraOff
        case mediaOff

        var path: String {
            switch self {
            case .microphoneOn: return "/audio/on"
            case .microphoneOff: return "/audio/off"
            case .cameraOn: return "/video/on"
            case .cameraOff: return "/video/off"
            case .mediaOff: return "/media/off"
            }
        }
    }

    private let settings: AppSettings
    private let session: URLSession

    init(settings: AppSettings, session: URLSession = .shared) {
        self.settings = settings
        self.session = session
    }

    func send(_ command: Command) async -> Result<Void, Error> {
        guard let url = URL(string: settings.baseURL.normalizedBaseURL + command.path) else {
            return .failure(OnAirError.invalidURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = settings.requestTimeout

        do {
            let (_, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
                return .failure(OnAirError.badResponse)
            }
            return .success(())
        } catch {
            return .failure(error)
        }
    }
}

enum OnAirError: LocalizedError {
    case invalidURL
    case badResponse

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Ungültige OnAir-Light URL"
        case .badResponse: return "Unerwartete HTTP-Antwort"
        }
    }
}

final class MediaActivityDetector {
    func isMicrophoneActive() -> Bool {
        if audioInputDevices().contains(where: { deviceID in
            isAudioInputDeviceRunning(deviceID)
        }) {
            return true
        }

        return audioInputProcesses().contains { processObject in
            isAudioProcessRunningInput(processObject)
                && audioProcessUsesInputDevice(processObject)
                && !isIgnoredSystemAudioProcess(processObject)
        }
    }

    private func audioInputDevices() -> [AudioObjectID] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        var dataSize: UInt32 = 0
        var status = AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize
        )
        guard status == noErr, dataSize > 0 else { return [] }

        let count = Int(dataSize) / MemoryLayout<AudioObjectID>.size
        var devices = Array(repeating: AudioObjectID(0), count: count)
        status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize,
            &devices
        )
        guard status == noErr else { return [] }

        return devices.filter { deviceID in
            audioDeviceHasInputStreams(deviceID)
        }
    }

    private func audioDeviceHasInputStreams(_ deviceID: AudioObjectID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )

        var dataSize: UInt32 = 0
        let status = AudioObjectGetPropertyDataSize(
            deviceID,
            &address,
            0,
            nil,
            &dataSize
        )
        return status == noErr && dataSize > 0
    }

    private func isAudioInputDeviceRunning(_ deviceID: AudioObjectID) -> Bool {
        var inputScopedAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioDevicePropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        if getCoreAudioBoolean(deviceID, address: &inputScopedAddress) {
            return true
        }

        var globalAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        return getCoreAudioBoolean(deviceID, address: &globalAddress)
    }

    private func getCoreAudioBoolean(_ objectID: AudioObjectID, address: inout AudioObjectPropertyAddress) -> Bool {
        var value = UInt32(0)
        var valueSize = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(
            objectID,
            &address,
            0,
            nil,
            &valueSize,
            &value
        )
        return status == noErr && value != 0
    }

    private func audioInputProcesses() -> [AudioObjectID] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        var dataSize: UInt32 = 0
        var status = AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize
        )
        guard status == noErr, dataSize > 0 else { return [] }

        let count = Int(dataSize) / MemoryLayout<AudioObjectID>.size
        var processObjects = Array(repeating: AudioObjectID(0), count: count)
        status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize,
            &processObjects
        )
        guard status == noErr else { return [] }
        return processObjects
    }

    private func isAudioProcessRunningInput(_ processObject: AudioObjectID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyIsRunningInput,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        return getCoreAudioBoolean(processObject, address: &address)
    }

    private func audioProcessUsesInputDevice(_ processObject: AudioObjectID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyDevices,
            mScope: kAudioObjectPropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )

        var dataSize: UInt32 = 0
        let status = AudioObjectGetPropertyDataSize(
            processObject,
            &address,
            0,
            nil,
            &dataSize
        )
        return status == noErr && dataSize > 0
    }

    private func isIgnoredSystemAudioProcess(_ processObject: AudioObjectID) -> Bool {
        guard let bundleID = audioProcessBundleID(processObject)?.lowercased() else {
            return false
        }

        let ignoredFragments = [
            "notification",
            "usernoted",
            "systemuiserver",
            "controlcenter",
            "coreservices.uiagent",
            "onairnotifiermac"
        ]
        return ignoredFragments.contains { bundleID.contains($0) }
    }

    private func audioProcessBundleID(_ processObject: AudioObjectID) -> String? {
        var pidAddress = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyPID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var pid = pid_t(0)
        var pidSize = UInt32(MemoryLayout<pid_t>.size)
        let status = AudioObjectGetPropertyData(
            processObject,
            &pidAddress,
            0,
            nil,
            &pidSize,
            &pid
        )
        guard status == noErr, pid > 0 else { return nil }
        return NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
    }

    func isCameraActive() -> Bool {
        if isAnyCoreMediaIODeviceRunning() {
            return true
        }

        let ioregOutputs = [
            run("/usr/sbin/ioreg", arguments: ["-l", "-w0", "-r", "-c", "AppleH13CamIn", "-d", "1"]),
            run("/usr/sbin/ioreg", arguments: ["-l", "-w0", "-r", "-c", "AppleH16CamIn", "-d", "1"]),
            run("/usr/sbin/ioreg", arguments: ["-l", "-w0", "-r", "-c", "AppleExclaveCameraProxy", "-d", "1"]),
            run("/usr/sbin/ioreg", arguments: ["-l", "-w0", "-r", "-c", "IOUSBHostInterface", "-d", "2"])
        ]

        return ioregOutputs.contains { output in
            cameraOutputLooksActive(output)
        }
    }

    private func isAnyCoreMediaIODeviceRunning() -> Bool {
        var devicesAddress = CMIOObjectPropertyAddress(
            mSelector: UInt32(kCMIOHardwarePropertyDevices),
            mScope: UInt32(kCMIOObjectPropertyScopeGlobal),
            mElement: UInt32(kCMIOObjectPropertyElementMain)
        )

        var dataSize: UInt32 = 0
        var status = CMIOObjectGetPropertyDataSize(
            CMIOObjectID(kCMIOObjectSystemObject),
            &devicesAddress,
            0,
            nil,
            &dataSize
        )
        guard status == noErr, dataSize > 0 else { return false }

        let count = Int(dataSize) / MemoryLayout<CMIODeviceID>.size
        var devices = Array(repeating: CMIODeviceID(0), count: count)
        var dataUsed: UInt32 = 0
        status = devices.withUnsafeMutableBytes { buffer in
            CMIOObjectGetPropertyData(
                CMIOObjectID(kCMIOObjectSystemObject),
                &devicesAddress,
                0,
                nil,
                dataSize,
                &dataUsed,
                buffer.baseAddress
            )
        }
        guard status == noErr else { return false }

        return devices.contains { deviceID in
            isCoreMediaIODeviceRunning(deviceID)
        }
    }

    private func isCoreMediaIODeviceRunning(_ deviceID: CMIODeviceID) -> Bool {
        var runningSomewhereAddress = CMIOObjectPropertyAddress(
            mSelector: UInt32(kCMIODevicePropertyDeviceIsRunningSomewhere),
            mScope: UInt32(kCMIOObjectPropertyScopeGlobal),
            mElement: UInt32(kCMIOObjectPropertyElementMain)
        )

        if getCoreMediaIOBoolean(deviceID, address: &runningSomewhereAddress) {
            return true
        }

        var runningAddress = CMIOObjectPropertyAddress(
            mSelector: UInt32(kCMIODevicePropertyDeviceIsRunning),
            mScope: UInt32(kCMIOObjectPropertyScopeGlobal),
            mElement: UInt32(kCMIOObjectPropertyElementMain)
        )
        return getCoreMediaIOBoolean(deviceID, address: &runningAddress)
    }

    private func getCoreMediaIOBoolean(_ objectID: CMIOObjectID, address: inout CMIOObjectPropertyAddress) -> Bool {
        var value = UInt32(0)
        let valueSize = UInt32(MemoryLayout<UInt32>.size)
        var valueUsed: UInt32 = 0
        let status = CMIOObjectGetPropertyData(
            objectID,
            &address,
            0,
            nil,
            valueSize,
            &valueUsed,
            &value
        )
        return status == noErr && value != 0
    }

    private func cameraOutputLooksActive(_ output: String) -> Bool {
        let lowercased = output.lowercased()
        let activeNeedles = [
            "\"cameraactive\" = yes",
            "\"camerastreaming\" = yes",
            "\"deviceisrunning\" = yes",
            "\"frontcameraactive\" = yes",
            "\"frontcamerastreaming\" = yes",
            "\"isrunning\" = yes",
            "\"streaming\" = yes",
            "\"busy\" = yes",
            "\"iopowerstate\" = 2",
            "\"iopowerstate\" = 3"
        ]
        if activeNeedles.contains(where: lowercased.contains) {
            return true
        }

        let cameraNames = ["camera", "cam", "uvc"]
        let busyNames = ["iobusyinterest", "iouserserver", "capture"]
        return cameraNames.contains(where: lowercased.contains) && busyNames.contains(where: lowercased.contains)
    }

    private func run(_ launchPath: String, arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
        } catch {
            return ""
        }

        process.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8) ?? ""
    }
}

final class AppSettings {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    var baseURL: String {
        get {
            let value = defaults.string(forKey: "baseURL") ?? "http://onairlight"
            return value.isEmpty ? "http://onairlight" : value
        }
        set {
            defaults.set(newValue.normalizedBaseURL, forKey: "baseURL")
        }
    }

    var pollInterval: TimeInterval {
        max(1, defaults.double(forKey: "pollInterval").nonZero(or: 1))
    }

    var requestTimeout: TimeInterval {
        3
    }

    var showMenuBarText: Bool {
        get {
            if defaults.object(forKey: "showMenuBarText") == nil {
                return true
            }
            return defaults.bool(forKey: "showMenuBarText")
        }
        set {
            defaults.set(newValue, forKey: "showMenuBarText")
        }
    }

    var notificationsEnabled: Bool {
        get {
            defaults.bool(forKey: "notificationsEnabled")
        }
        set {
            defaults.set(newValue, forKey: "notificationsEnabled")
        }
    }

    var launchAtLogin: Bool {
        get {
            SMAppService.mainApp.status == .enabled
        }
        set {
            do {
                if newValue {
                    if SMAppService.mainApp.status != .enabled {
                        try SMAppService.mainApp.register()
                    }
                } else {
                    if SMAppService.mainApp.status == .enabled {
                        try SMAppService.mainApp.unregister()
                    }
                }
                defaults.set(newValue, forKey: "launchAtLogin")
            } catch {
                defaults.set(SMAppService.mainApp.status == .enabled, forKey: "launchAtLogin")
                NSLog("Unable to update login item: \(error.localizedDescription)")
            }
        }
    }
}

final class SettingsWindowController: NSWindowController {
    private let settings: AppSettings
    private let onSave: () -> Void
    private let urlField = NSTextField()

    init(settings: AppSettings, onSave: @escaping () -> Void) {
        self.settings = settings
        self.onSave = onSave

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 150),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "OnAir Notifier Einstellungen"
        window.center()
        super.init(window: window)
        buildContent()
    }

    required init?(coder: NSCoder) {
        nil
    }

    private func buildContent() {
        guard let contentView = window?.contentView else { return }

        let label = NSTextField(labelWithString: "OnAir-Light URL")
        label.frame = NSRect(x: 20, y: 96, width: 160, height: 22)
        contentView.addSubview(label)

        urlField.frame = NSRect(x: 20, y: 66, width: 420, height: 24)
        urlField.stringValue = settings.baseURL
        urlField.placeholderString = "http://onairlight"
        contentView.addSubview(urlField)

        let saveButton = NSButton(title: "Speichern", target: self, action: #selector(save))
        saveButton.bezelStyle = .rounded
        saveButton.frame = NSRect(x: 320, y: 20, width: 120, height: 32)
        contentView.addSubview(saveButton)
    }

    @objc private func save() {
        settings.baseURL = urlField.stringValue
        onSave()
        close()
    }
}

private extension String {
    var normalizedBaseURL: String {
        var value = trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty {
            value = "http://onairlight"
        }
        if !value.contains("://") {
            value = "http://\(value)"
        }
        while value.hasSuffix("/") {
            value.removeLast()
        }
        return value
    }
}

private extension Double {
    func nonZero(or fallback: Double) -> Double {
        self == 0 ? fallback : self
    }
}



let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
