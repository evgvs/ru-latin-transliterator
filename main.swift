import AppKit
import ApplicationServices
import Carbon

final class MenuBarApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let provider = TransliterationService()
    private let hotkey = Hotkey()
    private var statusItem: NSStatusItem?
    private let toggle = NSMenuItem(title: "Hotkey Enabled", action: #selector(toggleHotkey), keyEquivalent: "")
    private let access = NSMenuItem(title: "Open Accessibility Settings…", action: #selector(openAccessibilitySettings), keyEquivalent: "")
    private let status = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = provider
        NSUpdateDynamicServices()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        item.button?.title = "A↔A"
        item.button?.toolTip = "GOST Transliterator"

        let menu = NSMenu()
        menu.delegate = self
        toggle.target = self
        access.target = self
        menu.addItem(status)
        menu.addItem(toggle)
        menu.addItem(access)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit GOST Transliterator", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
        item.menu = menu

        hotkey.onPress = { [weak self] mode in self?.convertSelection(mode) }
        startHotkey()
        if !AXIsProcessTrusted() {
            requestAccess()
        }
    }

    private func startHotkey() {
        hotkey.start()
        toggle.state = hotkey.activeModes.isEmpty ? .off : .on
        status.title = hotkey.statusTitle
        NSLog("%@", status.title)
    }

    func menuWillOpen(_ menu: NSMenu) {
        if !AXIsProcessTrusted(), toggle.state == .on {
            status.title = "Hotkeys need Accessibility access"
        }
    }

    private func convertSelection(_ mode: ConversionMode) {
        guard AXIsProcessTrusted() else {
            status.title = "Hotkeys need Accessibility access"
            requestAccess()
            return
        }
        Selection.convertFrontmost(mode: mode) { [weak self] converted in
            guard let self, self.toggle.state == .on else { return }
            self.status.title = converted ? self.hotkey.statusTitle : "Couldn’t replace the selection"
        }
    }

    @objc private func toggleHotkey() {
        if toggle.state == .on {
            hotkey.stop()
            toggle.state = .off
            status.title = "Hotkey off"
        } else {
            startHotkey()
        }
    }

    @objc private func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(url)
    }

    private func requestAccess() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
    }
}

final class Hotkey {
    var onPress: ((ConversionMode) -> Void)?
    private var handler: EventHandlerRef?
    private var registrations: [ConversionMode: EventHotKeyRef] = [:]

    var activeModes: [ConversionMode] { ConversionMode.allCases.filter { registrations[$0] != nil } }

    var statusTitle: String {
        let active = activeModes.map(\.shortcut).joined(separator: ", ")
        let unavailable = ConversionMode.allCases.filter { registrations[$0] == nil }
            .map(\.shortcut).joined(separator: ", ")
        if active.isEmpty { return "Couldn’t register \(unavailable)" }
        if unavailable.isEmpty { return "Listening for \(active)" }
        return "Listening for \(active) · \(unavailable) unavailable"
    }

    func start() {
        guard handler == nil else { return }
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let target = GetApplicationEventTarget()
        let context = Unmanaged.passUnretained(self).toOpaque()
        let handlerResult = InstallEventHandler(target, { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            let result = GetEventParameter(event, UInt32(kEventParamDirectObject), UInt32(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard result == noErr, id.signature == 0x474F5354, let mode = ConversionMode(rawValue: id.id) else {
                return OSStatus(eventNotHandledErr)
            }
            Unmanaged<Hotkey>.fromOpaque(context).takeUnretainedValue().onPress?(mode)
            return noErr
        }, 1, &event, context, &handler)
        guard handlerResult == noErr else { return }

        for mode in ConversionMode.allCases {
            let id = EventHotKeyID(signature: 0x474F5354, id: mode.rawValue) // GOST
            var registration: EventHotKeyRef?
            if RegisterEventHotKey(mode.keyCode, UInt32(controlKey | cmdKey), id, target, 0, &registration) == noErr {
                registrations[mode] = registration
            }
        }
        if registrations.isEmpty { stop() }
    }

    func stop() {
        for registration in registrations.values { UnregisterEventHotKey(registration) }
        if let handler { RemoveEventHandler(handler) }
        registrations.removeAll()
        handler = nil
    }

    deinit { stop() }
}

private extension ConversionMode {
    var keyCode: UInt32 { UInt32(self == .transliterateOnly ? kVK_ANSI_T : kVK_ANSI_R) }
    var shortcut: String { self == .transliterateOnly ? "⌃⌘T" : "⌃⌘R" }
}

let app = NSApplication.shared
let delegate = MenuBarApp()
app.delegate = delegate
withExtendedLifetime(delegate) { app.run() }
