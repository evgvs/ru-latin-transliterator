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

        hotkey.onPress = { [weak self] in self?.convertSelection() }
        startHotkey()
    }

    private func startHotkey() {
        let started = hotkey.start()
        toggle.state = started ? .on : .off
        status.title = started ? "Listening for ⌃⌘T" : "Couldn’t register ⌃⌘T"
        NSLog(started ? "Listening for Control + Command + T" : "Could not register Control + Command + T")
    }

    func menuWillOpen(_ menu: NSMenu) {
        if !AXIsProcessTrusted(), toggle.state == .on {
            status.title = "⌃⌘T needs Accessibility access"
        }
    }

    private func convertSelection() {
        guard AXIsProcessTrusted() else {
            status.title = "⌃⌘T needs Accessibility access"
            requestAccess()
            return
        }
        Selection.convertFrontmost { [weak self] converted in
            guard let self, self.toggle.state == .on else { return }
            self.status.title = converted ? "Listening for ⌃⌘T" : "Couldn’t replace the selection"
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
    var onPress: (() -> Void)?
    private var handler: EventHandlerRef?
    private var registration: EventHotKeyRef?

    func start() -> Bool {
        guard registration == nil else { return true }
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let target = GetApplicationEventTarget()
        let context = Unmanaged.passUnretained(self).toOpaque()
        let handlerResult = InstallEventHandler(target, { _, _, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            Unmanaged<Hotkey>.fromOpaque(context).takeUnretainedValue().onPress?()
            return noErr
        }, 1, &event, context, &handler)
        guard handlerResult == noErr else { return false }

        let id = EventHotKeyID(signature: 0x474F5354, id: 1) // GOST
        let result = RegisterEventHotKey(UInt32(kVK_ANSI_T), UInt32(controlKey | cmdKey), id, target, 0, &registration)
        if result != noErr { stop() }
        return result == noErr
    }

    func stop() {
        if let registration { UnregisterEventHotKey(registration) }
        if let handler { RemoveEventHandler(handler) }
        registration = nil
        handler = nil
    }

    deinit { stop() }
}

let app = NSApplication.shared
let delegate = MenuBarApp()
app.delegate = delegate
withExtendedLifetime(delegate) { app.run() }
