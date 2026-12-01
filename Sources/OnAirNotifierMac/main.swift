import AppKit
import CoreAudio
import CoreMediaIO
import Foundation
import ServiceManagement
import UserNotifications

// Owns the menu bar lifecycle, status rendering, and wiring between user actions and the media monitor.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var monitor: MediaMonitor!
    private var settingsWindowController: SettingsWindowController?
    private var lastRenderedState: MediaState?
    private var blinkTimer: Timer?
    private var blinkPhase = false
    private var updateTimer: Timer?
    private var updateURL: URL?

    private let statusMenuItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let updateMenuItem = NSMenuItem(title: "", action: #selector(openUpdatePage), keyEquivalent: "")
    private let updateSeparator = NSMenuItem.separator()
    private let refreshMenuItem = NSMenuItem(title: "", action: #selector(refreshNow), keyEquivalent: "r")
    private let openDeviceMenuItem = NSMenuItem(title: "", action: #selector(openDevice), keyEquivalent: "o")
    private let settingsMenuItem = NSMenuItem(title: "", action: #selector(showSettings), keyEquivalent: ",")
    private let quitMenuItem = NSMenuItem(title: "", action: #selector(quit), keyEquivalent: "q")

    // Menu bar apps run for weeks, so the startup check is repeated once a day.
    private static let updateCheckInterval: TimeInterval = 24 * 60 * 60

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        _ = DeviceNotificationCenter.shared
        NSApp.applicationIconImage = Bundle.main.appIconImage

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.font = .systemFont(ofSize: 15, weight: .semibold)
        statusItem.button?.imagePosition = .imageLeading
        statusItem.menu = makeMenu()
        applyTexts()

        checkForUpdateIfEnabled()
        updateTimer = Timer.scheduledTimer(withTimeInterval: Self.updateCheckInterval, repeats: true) { [weak self] _ in
            self?.checkForUpdateIfEnabled()
        }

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

    // Keep the OnAir-Light in a known inactive state when the menu bar app exits.
    // Termination is deferred until the media-off request completed (bounded by the request timeout),
    // otherwise the process exits before the request is ever sent.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        blinkTimer?.invalidate()
        blinkTimer = nil
        guard let monitor else { return .terminateNow }
        monitor.stop(sendMediaOff: true) {
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    // The menu intentionally stays small; all persistent options live in the settings window.
    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(statusMenuItem)
        menu.addItem(.separator())
        // Only visible when a newer release was found.
        updateMenuItem.isHidden = true
        updateSeparator.isHidden = true
        menu.addItem(updateMenuItem)
        menu.addItem(updateSeparator)
        menu.addItem(refreshMenuItem)
        menu.addItem(openDeviceMenuItem)
        menu.addItem(settingsMenuItem)
        menu.addItem(.separator())
        menu.addItem(quitMenuItem)
        return menu
    }

    // Sets all menu texts in the current UI language (also called after the language was changed).
    private func applyTexts() {
        statusMenuItem.title = lastRenderedState?.menuTitle ?? L10n.tr(.menuStatusPending)
        refreshMenuItem.title = L10n.tr(.menuRefresh)
        openDeviceMenuItem.title = L10n.tr(.menuOpenDevice)
        settingsMenuItem.title = L10n.tr(.menuSettings)
        quitMenuItem.title = L10n.tr(.menuQuit)
        if let latest = availableUpdateVersion {
            updateMenuItem.title = L10n.tr(.menuUpdateAvailable, latest.description)
        }
    }

    // Applies the latest camera/microphone state to the menu title and status item.
    private func render(_ state: MediaState) {
        lastRenderedState = state
        updateBlinkTimer(for: state)
        renderStatusItem(state)
        statusMenuItem.title = state.menuTitle
    }

    // MARK: - Update check

    private var availableUpdateVersion: AppVersion?

    // Checks GitHub for a newer release; errors (e.g. no internet connection) are only logged.
    private func checkForUpdateIfEnabled() {
        guard AppSettings.shared.checkForUpdates else { return }
        Task { @MainActor [weak self] in
            do {
                let result = try await UpdateChecker.check()
                NSLog("Update check: installed \(result.installed), latest \(result.latest)")
                self?.handleUpdateResult(result)
            } catch {
                NSLog("Checking for a new version failed: \(error.localizedDescription)")
            }
        }
    }

    // Shows a menu entry for a newer version and notifies once per new version.
    private func handleUpdateResult(_ result: UpdateCheckResult) {
        guard result.isUpdateAvailable else { return }
        let isNewlyFound = availableUpdateVersion != result.latest
        availableUpdateVersion = result.latest
        updateURL = result.downloadURL
        updateMenuItem.isHidden = false
        updateSeparator.isHidden = false
        applyTexts()

        if isNewlyFound {
            DeviceNotificationCenter.shared.sendUpdateAvailable(
                title: L10n.tr(.updateNotifyTitle),
                body: L10n.tr(.updateNotifyText, result.latest.description, result.installed.description),
                url: result.downloadURL
            )
        }
    }

    @objc private func openUpdatePage() {
        NSWorkspace.shared.open(updateURL ?? UpdateChecker.releasesPage)
    }

    // Uses white SF Symbols so the status item stays readable in the macOS menu bar.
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

    // Blinks while any input device is active without changing the measured media state.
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
        monitor.refreshNow(forceNotifyDevice: true)
    }

    @objc private func openDevice() {
        guard let url = URL(string: AppSettings.shared.baseURL.normalizedBaseURL) else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func showSettings() {
        let controller = settingsWindowController ?? SettingsWindowController(
            settings: AppSettings.shared,
            onSave: { [weak self] in
                self?.applyTexts()
                self?.monitor.refreshNow(forceNotifyDevice: true)
                if let lastRenderedState = self?.lastRenderedState {
                    self?.renderStatusItem(lastRenderedState)
                }
            },
            onUpdateFound: { [weak self] result in
                self?.handleUpdateResult(result)
            }
        )
        settingsWindowController = controller
        NSApp.activate(ignoringOtherApps: true)
        controller.showWindow(nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}

// Immutable snapshot of the currently observed media activity plus the last REST error, if any.
struct MediaState: Equatable {
    var cameraActive: Bool
    var microphoneActive: Bool
    var lastDeviceError: String?

    var isAnyActive: Bool {
        cameraActive || microphoneActive
    }

    var menuTitle: String {
        let camera = L10n.tr(cameraActive ? .statusCameraOn : .statusCameraOff)
        let microphone = L10n.tr(microphoneActive ? .statusMicrophoneOn : .statusMicrophoneOff)
        if let lastDeviceError {
            return "\(camera), \(microphone) - \(lastDeviceError)"
        }
        return "\(camera), \(microphone)"
    }
}

// Polls macOS media state, debounces noisy microphone transitions, and mirrors changes to OnAir-Light.
final class MediaMonitor {
    private let settings: AppSettings
    private let deviceClient: OnAirDeviceClient
    private let detector = MediaActivityDetector()
    private let notificationCenter = DeviceNotificationCenter.shared
    private let onUpdate: (MediaState) -> Void
    private var timer: Timer?
    private var lastState: MediaState?
    private var lastObservedState: MediaState?
    private var lastSentCamera: Bool?
    private var lastSentMicrophone: Bool?
    private var lastHeartbeatSentAt: Date?
    private var deviceError: String?
    private var isSyncingDevice = false
    private var pendingForcedSync = false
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

    // The completion runs on the main thread once the media-off request finished (or failed/timed out).
    func stop(sendMediaOff: Bool, completion: (() -> Void)? = nil) {
        timer?.invalidate()
        timer = nil
        guard sendMediaOff else {
            completion?()
            return
        }
        Task { @MainActor in
            _ = await deviceClient.send(.mediaOff)
            completion?()
        }
    }

    // Performs one full polling cycle: detect devices, notify the user, then call the REST endpoints.
    // A 10-minute heartbeat refreshes OnAir-Light even when the state did not change.
    // Must be called on the main thread; all monitor state is only touched there.
    func refreshNow(forceNotifyDevice: Bool = false) {
        let camera = detector.isCameraActive()
        let microphone = stabilizedMicrophoneState(from: detector.isMicrophoneActive())
        let state = MediaState(cameraActive: camera, microphoneActive: microphone, lastDeviceError: deviceError)
        sendDeviceNotificationsIfNeeded(for: state)
        publish(state)
        syncDevice(force: forceNotifyDevice)
    }

    private func publish(_ state: MediaState) {
        guard state != lastState else { return }
        lastState = state
        onUpdate(state)
    }

    // Sends the current state to OnAir-Light. Only one sync runs at a time so requests can't overlap
    // (polling is 1s, request timeout 3s) or arrive at the device out of order.
    private func syncDevice(force: Bool) {
        if isSyncingDevice {
            pendingForcedSync = pendingForcedSync || force
            return
        }
        guard let current = lastState else { return }

        let camera = current.cameraActive
        let microphone = current.microphoneActive
        let refreshAll = force || shouldSendHeartbeat()
        guard refreshAll || lastSentMicrophone != microphone || lastSentCamera != camera else { return }

        isSyncingDevice = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            var error: String?

            if refreshAll || self.lastSentMicrophone != microphone {
                let result = await self.deviceClient.send(microphone ? .microphoneOn : .microphoneOff)
                if case let .failure(failure) = result {
                    error = L10n.tr(.errorRest, failure.localizedDescription)
                } else {
                    self.lastSentMicrophone = microphone
                }
            }

            if refreshAll || self.lastSentCamera != camera {
                let result = await self.deviceClient.send(camera ? .cameraOn : .cameraOff)
                if case let .failure(failure) = result {
                    error = L10n.tr(.errorRest, failure.localizedDescription)
                } else {
                    self.lastSentCamera = camera
                }
            }

            if refreshAll && error == nil {
                self.lastHeartbeatSentAt = Date()
            }

            self.deviceError = error
            self.isSyncingDevice = false
            if var latest = self.lastState {
                latest.lastDeviceError = error
                self.publish(latest)
            }

            if self.pendingForcedSync {
                self.pendingForcedSync = false
                self.syncDevice(force: true)
            }
        }
    }

    private func shouldSendHeartbeat() -> Bool {
        guard let lastHeartbeatSentAt else {
            return true
        }

        return Date().timeIntervalSince(lastHeartbeatSentAt) >= settings.deviceHeartbeatInterval
    }

    // Requires repeated microphone readings before accepting a state change to avoid short system-sound spikes.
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

    // Sends local macOS notifications only when a stable camera or microphone state changed.
    private func sendDeviceNotificationsIfNeeded(for state: MediaState) {
        defer {
            lastObservedState = state
        }

        guard let previous = lastObservedState else { return }

        if previous.cameraActive != state.cameraActive {
            notificationCenter.send(body: L10n.tr(state.cameraActive ? .notifyCameraOn : .notifyCameraOff), settings: settings)
        }

        if previous.microphoneActive != state.microphoneActive {
            notificationCenter.send(body: L10n.tr(state.microphoneActive ? .notifyMicrophoneOn : .notifyMicrophoneOff), settings: settings)
        }
    }
}

// Thin wrapper around UNUserNotificationCenter that keeps notification permissions and delivery in one place.
final class DeviceNotificationCenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = DeviceNotificationCenter()

    private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
    }

    // Requests macOS notification permission and persists the result in AppSettings.
    func enableNotifications(completion: ((Bool) -> Void)? = nil) {
        ensureAuthorization { granted in
            if granted {
                self.sendRaw(title: "OnAir Notifier", body: L10n.tr(.notifyEnabled))
            }
            completion?(granted)
        }
    }

    // Emits a device-state notification only if the user enabled notifications and macOS allows delivery.
    func send(body: String, settings: AppSettings) {
        guard settings.notificationsEnabled else { return }

        center.getNotificationSettings { [weak self] notificationSettings in
            guard let self else { return }

            if notificationSettings.authorizationStatus == .notDetermined {
                self.ensureAuthorization { granted in
                    if granted {
                        self.sendRaw(title: "OnAir Notifier", body: body)
                    }
                }
                return
            }

            guard notificationSettings.authorizationStatus.allowsDelivery else {
                AppSettings.shared.notificationsEnabled = false
                return
            }

            self.sendRaw(title: "OnAir Notifier", body: body)
        }
    }

    // Normalizes the three permission states the app cares about: allowed, undecided, or blocked.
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

    // Announces a new version; clicking the notification opens the download page.
    // Respects the notification setting and never asks for permission just for this.
    func sendUpdateAvailable(title: String, body: String, url: URL) {
        guard AppSettings.shared.notificationsEnabled else { return }
        center.getNotificationSettings { [weak self] notificationSettings in
            guard let self, notificationSettings.authorizationStatus.allowsDelivery else { return }
            self.sendRaw(title: title, body: body, userInfo: [Self.urlUserInfoKey: url.absoluteString])
        }
    }

    private static let urlUserInfoKey = "url"

    // Schedules a banner/list notification without attachments so macOS uses the app icon on the left.
    private func sendRaw(title: String, body: String, userInfo: [String: String] = [:]) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.userInfo = userInfo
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

    // Click on a notification: open the attached URL (used by the "new version" notification).
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           let string = response.notification.request.content.userInfo[Self.urlUserInfoKey] as? String,
           let url = URL(string: string) {
            DispatchQueue.main.async {
                NSWorkspace.shared.open(url)
            }
        }
        completionHandler()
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
    // Renders SF Symbols as explicit white images because template tinting is inconsistent for status items here.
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

// Sends the REST GET commands expected by the OnAir-Light firmware.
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

    // Builds the command URL from the configured base URL and treats only 2xx responses as success.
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
        case .invalidURL: return L10n.tr(.errorInvalidURL)
        case .badResponse: return L10n.tr(.errorBadResponse)
        }
    }
}

// Reads CoreAudio/CoreMediaIO state and falls back to ioreg probes for camera implementations not reported there.
final class MediaActivityDetector {
    // Checks device-level input first, then process-level input while filtering known system notification processes.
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

    // Enumerates all CoreAudio devices with input streams.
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

    // Checks whether any camera-like CoreMediaIO device is running, then probes Apple camera IORegistry classes.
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

        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return ""
        }

        // Drain the pipe before waiting: if the output exceeds the pipe buffer (~64 KB, easy with
        // IOUSBHostInterface and a dock attached), ioreg blocks on write and waitUntilExit never returns.
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(data: data, encoding: .utf8) ?? ""
    }
}

// Persists user preferences and wraps the macOS Login Item registration API.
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

    var deviceHeartbeatInterval: TimeInterval {
        10 * 60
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

    // Check GitHub for a new released version on startup (default: on, like the Windows version).
    var checkForUpdates: Bool {
        get {
            if defaults.object(forKey: "checkForUpdates") == nil {
                return true
            }
            return defaults.bool(forKey: "checkForUpdates")
        }
        set {
            defaults.set(newValue, forKey: "checkForUpdates")
        }
    }

    // UI language as two letter code; empty means "system default".
    var language: String {
        get {
            defaults.string(forKey: "language") ?? ""
        }
        set {
            defaults.set(newValue, forKey: "language")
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

// Simple AppKit settings window for REST URL, language, updates and persistent app options.
final class SettingsWindowController: NSWindowController {
    private let settings: AppSettings
    private let onSave: () -> Void
    private let onUpdateFound: (UpdateCheckResult) -> Void

    private let urlLabel = NSTextField(labelWithString: "")
    private let urlField = NSTextField()
    private let notificationsCheckbox = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let launchAtLoginCheckbox = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let menuBarTextCheckbox = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let languageLabel = NSTextField(labelWithString: "")
    private let languagePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private let updatesLabel = NSTextField(labelWithString: "")
    private let checkForUpdatesCheckbox = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let installedVersionLabel = NSTextField(labelWithString: "")
    private let checkNowButton = NSButton(title: "", target: nil, action: nil)
    private let updateResultButton = NSButton(title: "", target: nil, action: nil)
    private let saveButton = NSButton(title: "", target: nil, action: nil)

    // Download page of a new version found by "Check now".
    private var updateURL: URL?
    private var updateCheckTask: Task<Void, Never>?

    init(
        settings: AppSettings,
        onSave: @escaping () -> Void,
        onUpdateFound: @escaping (UpdateCheckResult) -> Void
    ) {
        self.settings = settings
        self.onSave = onSave
        self.onUpdateFound = onUpdateFound

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 410),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        // Programmatic NSWindows default to releasing themselves on close, which over-releases under ARC
        // when the controller keeps the window around and the settings are opened a second time.
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        buildContent()
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func showWindow(_ sender: Any?) {
        syncControlsFromSettings()
        super.showWindow(sender)
    }

    // Builds the form manually to keep the app dependency-free and lightweight.
    private func buildContent() {
        guard let contentView = window?.contentView else { return }

        urlLabel.frame = NSRect(x: 20, y: 366, width: 420, height: 22)
        contentView.addSubview(urlLabel)

        urlField.frame = NSRect(x: 20, y: 338, width: 420, height: 24)
        urlField.placeholderString = "http://onairlight"
        contentView.addSubview(urlField)

        notificationsCheckbox.frame = NSRect(x: 20, y: 302, width: 420, height: 24)
        contentView.addSubview(notificationsCheckbox)

        launchAtLoginCheckbox.frame = NSRect(x: 20, y: 274, width: 420, height: 24)
        contentView.addSubview(launchAtLoginCheckbox)

        menuBarTextCheckbox.frame = NSRect(x: 20, y: 246, width: 420, height: 24)
        contentView.addSubview(menuBarTextCheckbox)

        languageLabel.frame = NSRect(x: 20, y: 207, width: 130, height: 22)
        contentView.addSubview(languageLabel)

        languagePopUp.frame = NSRect(x: 150, y: 202, width: 290, height: 28)
        contentView.addSubview(languagePopUp)

        let separator = NSBox(frame: NSRect(x: 20, y: 184, width: 420, height: 1))
        separator.boxType = .separator
        contentView.addSubview(separator)

        updatesLabel.frame = NSRect(x: 20, y: 152, width: 420, height: 22)
        updatesLabel.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        contentView.addSubview(updatesLabel)

        checkForUpdatesCheckbox.frame = NSRect(x: 20, y: 124, width: 420, height: 24)
        contentView.addSubview(checkForUpdatesCheckbox)

        installedVersionLabel.frame = NSRect(x: 20, y: 94, width: 270, height: 22)
        contentView.addSubview(installedVersionLabel)

        checkNowButton.bezelStyle = .rounded
        checkNowButton.target = self
        checkNowButton.action = #selector(checkNow)
        checkNowButton.frame = NSRect(x: 290, y: 88, width: 150, height: 32)
        contentView.addSubview(checkNowButton)

        // Looks like a label; acts as a link while a newer version is shown.
        updateResultButton.isBordered = false
        updateResultButton.alignment = .left
        updateResultButton.target = self
        updateResultButton.action = #selector(openUpdatePage)
        updateResultButton.frame = NSRect(x: 20, y: 58, width: 420, height: 22)
        contentView.addSubview(updateResultButton)

        saveButton.bezelStyle = .rounded
        saveButton.target = self
        saveButton.action = #selector(save)
        saveButton.keyEquivalent = "\r"
        saveButton.frame = NSRect(x: 290, y: 16, width: 150, height: 32)
        contentView.addSubview(saveButton)

        applyTexts()
    }

    // Sets all texts in the current UI language.
    private func applyTexts() {
        window?.title = L10n.tr(.settingsTitle)
        urlLabel.stringValue = L10n.tr(.settingsURL)
        notificationsCheckbox.title = L10n.tr(.settingsNotifications)
        launchAtLoginCheckbox.title = L10n.tr(.settingsLaunchAtLogin)
        menuBarTextCheckbox.title = L10n.tr(.settingsMenuBarText)
        languageLabel.stringValue = L10n.tr(.settingsLanguage)
        updatesLabel.stringValue = L10n.tr(.settingsUpdates)
        checkForUpdatesCheckbox.title = L10n.tr(.settingsCheckOnStartup)
        installedVersionLabel.stringValue = L10n.tr(.settingsInstalledVersion, UpdateChecker.installedVersion.description)
        checkNowButton.title = L10n.tr(.settingsCheckNow)
        saveButton.title = L10n.tr(.settingsSave)
        fillLanguagePopUp()
    }

    // Language list: system default first, then the languages by their native name.
    private func fillLanguagePopUp() {
        languagePopUp.removeAllItems()

        let systemItem = NSMenuItem(
            title: L10n.tr(.settingsLanguageSystem, L10n.nativeName(of: L10n.systemLanguage)),
            action: nil,
            keyEquivalent: ""
        )
        systemItem.representedObject = ""
        languagePopUp.menu?.addItem(systemItem)

        let languages = L10n.supportedLanguages.sorted {
            L10n.nativeName(of: $0).localizedCaseInsensitiveCompare(L10n.nativeName(of: $1)) == .orderedAscending
        }
        for code in languages {
            let item = NSMenuItem(title: L10n.nativeName(of: code), action: nil, keyEquivalent: "")
            item.representedObject = code
            languagePopUp.menu?.addItem(item)
        }
        selectLanguage(settings.language)
    }

    private func selectLanguage(_ code: String) {
        let index = languagePopUp.itemArray.firstIndex { ($0.representedObject as? String) == code } ?? 0
        languagePopUp.selectItem(at: index)
    }

    private var selectedLanguage: String {
        languagePopUp.selectedItem?.representedObject as? String ?? ""
    }

    // "Check now": ask GitHub for the latest release and show the result.
    @objc private func checkNow() {
        updateCheckTask?.cancel()
        checkNowButton.isEnabled = false
        showUpdateResult(L10n.tr(.updateChecking), url: nil)

        updateCheckTask = Task { @MainActor [weak self] in
            do {
                let result = try await UpdateChecker.check()
                guard let self, !Task.isCancelled else { return }
                if result.isUpdateAvailable {
                    self.showUpdateResult(L10n.tr(.updateAvailable, result.latest.description), url: result.downloadURL)
                    self.onUpdateFound(result)
                } else {
                    self.showUpdateResult(L10n.tr(.updateUpToDate), url: nil)
                }
            } catch {
                NSLog("Checking for a new version failed: \(error.localizedDescription)")
                guard let self, !Task.isCancelled else { return }
                self.showUpdateResult(L10n.tr(.updateFailed, error.localizedDescription), url: nil)
            }
            self?.checkNowButton.isEnabled = true
        }
    }

    private func showUpdateResult(_ text: String, url: URL?) {
        updateURL = url
        var attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: NSFont.systemFontSize)]
        if url != nil {
            attributes[.foregroundColor] = NSColor.linkColor
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        } else {
            attributes[.foregroundColor] = NSColor.secondaryLabelColor
        }
        updateResultButton.attributedTitle = NSAttributedString(string: text, attributes: attributes)
    }

    @objc private func openUpdatePage() {
        guard let updateURL else { return }
        NSWorkspace.shared.open(updateURL)
    }

    // Applies checkbox values to AppSettings; enabling notifications may asynchronously ask macOS for permission.
    @objc private func save() {
        settings.baseURL = urlField.stringValue
        settings.launchAtLogin = launchAtLoginCheckbox.state == .on
        settings.showMenuBarText = menuBarTextCheckbox.state == .on
        settings.checkForUpdates = checkForUpdatesCheckbox.state == .on
        settings.language = selectedLanguage

        if notificationsCheckbox.state == .on {
            DeviceNotificationCenter.shared.enableNotifications { [weak self] _ in
                self?.finishSave()
            }
        } else {
            settings.notificationsEnabled = false
            finishSave()
        }
    }

    private func syncControlsFromSettings() {
        applyTexts()
        urlField.stringValue = settings.baseURL
        notificationsCheckbox.state = settings.notificationsEnabled ? .on : .off
        launchAtLoginCheckbox.state = settings.launchAtLogin ? .on : .off
        menuBarTextCheckbox.state = settings.showMenuBarText ? .on : .off
        checkForUpdatesCheckbox.state = settings.checkForUpdates ? .on : .off
        // Keep a found update (or a running check) visible; otherwise start with an empty result line.
        if updateURL == nil && checkNowButton.isEnabled {
            showUpdateResult("", url: nil)
        }
    }

    private func finishSave() {
        notificationsCheckbox.state = settings.notificationsEnabled ? .on : .off
        applyTexts()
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
