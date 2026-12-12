import AppKit
import ApplicationServices
import Carbon

final class TransliterationService: NSObject {
    @objc(transliterateSelection:userData:error:)
    func transliterateSelection(_ pasteboard: NSPasteboard,
                                userData: String?,
                                error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let selection = pasteboard.string(forType: .string) else {
            error.pointee = "Select plain text to transliterate."
            return
        }
        pasteboard.clearContents()
        if !pasteboard.writeObjects([transliterate(selection) as NSString]) {
            error.pointee = "Could not return the transliterated text."
        }
    }
}

enum Selection {
    private static let queue = DispatchQueue(label: "local.ru-latin-transliterator.selection")
    private static var pending = false // Read and written only on the main thread.

    static func convertFrontmost(mode: ConversionMode, selectAll: Bool, completion: @escaping (Bool) -> Void) {
        guard !pending, let target = NSWorkspace.shared.frontmostApplication else { return }
        pending = true
        queue.async {
            var converted = false
            defer {
                let result = converted
                DispatchQueue.main.async {
                    pending = false
                    completion(result)
                }
            }
            guard target.isActive else { return }
            let app = AXUIElementCreateApplication(target.processIdentifier)
            AXUIElementSetMessagingTimeout(app, 1)
            let field: AXUIElement? = attribute(app, kAXFocusedUIElementAttribute)
            if let field, isSecure(field) { return }
            let window: AXUIElement? = attribute(app, kAXFocusedWindowAttribute)

            func targetStillFocused() -> Bool {
                guard target.isActive else { return false }
                if let window, !isFocused(window, in: app, by: kAXFocusedWindowAttribute) { return false }
                let current: AXUIElement? = attribute(app, kAXFocusedUIElementAttribute)
                if let current, isSecure(current) { return false }
                if let field, let current { return CFEqual(field, current) }
                return true
            }

            let canSendKeys = CGPreflightPostEventAccess() && waitForModifierRelease(in: target)
            if selectAll {
                guard canSendKeys, targetStillFocused(), postCommandKey(kVK_ANSI_A, to: target) else { return }
                // Give the app time to update its selection before the Accessibility fallback reads it.
                Thread.sleep(forTimeInterval: 0.05)
            }
            if canSendKeys {
                converted = replaceUsingClipboard(in: target, mode: mode, targetStillFocused: targetStillFocused)
            }
            if !converted, let field, targetStillFocused() {
                converted = replaceSelectedText(in: field, in: app, target: target, mode: mode)
            }
        }
    }

    private static func replaceSelectedText(in element: AXUIElement, in app: AXUIElement,
                                            target: NSRunningApplication, mode: ConversionMode) -> Bool {
        guard let selected: String = attribute(element, kAXSelectedTextAttribute), !selected.isEmpty else { return false }
        let replacement = mode.convert(selected)
        guard replacement != selected else { return true }
        guard target.isActive, isFocused(element, in: app, by: kAXFocusedUIElementAttribute),
              attribute(element, kAXSelectedTextAttribute) as String? == selected else { return false }
        let result = AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString, replacement as CFString)
        let current: String? = attribute(element, kAXSelectedTextAttribute)
        if current == replacement { return true }
        return result == .success && current != selected
    }

    private static func waitForModifierRelease(in target: NSRunningApplication) -> Bool {
        let modifiers: CGEventFlags = [.maskCommand, .maskControl, .maskAlternate, .maskShift]
        for _ in 0..<35 {
            guard target.isActive else { return false }
            if CGEventSource.flagsState(.combinedSessionState).intersection(modifiers).isEmpty { return true }
            Thread.sleep(forTimeInterval: 0.02)
        }
        return false
    }

    private static func replaceUsingClipboard(in target: NSRunningApplication, mode: ConversionMode,
                                              targetStillFocused: () -> Bool) -> Bool {
        guard targetStillFocused() else { return false }

        let board = NSPasteboard.general
        let originalChange = board.changeCount
        var saved: [NSPasteboardItem] = []
        for item in board.pasteboardItems ?? [] {
            let copy = NSPasteboardItem()
            for type in item.types {
                // Skip the fallback if the previous clipboard cannot be restored.
                guard let data = item.data(forType: type), copy.setData(data, forType: type) else { return false }
            }
            saved.append(copy)
        }
        guard board.changeCount == originalChange, targetStillFocused(),
              postCommandKey(kVK_ANSI_C, to: target) else { return false }

        for _ in 0..<20 {
            if board.changeCount != originalChange { break }
            Thread.sleep(forTimeInterval: 0.02)
        }
        var ownedChange = board.changeCount
        guard ownedChange != originalChange else { return false }
        defer {
            if board.changeCount == ownedChange {
                board.clearContents()
                if !saved.isEmpty { board.writeObjects(saved) }
            }
        }
        guard board.availableType(from: [.fileURL]) == nil,
              let selected = board.string(forType: .string), !selected.isEmpty else { return false }
        let replacement = mode.convert(selected)
        guard replacement != selected else { return true }
        guard targetStillFocused(), board.changeCount == ownedChange else { return false }
        board.clearContents()
        let wroteReplacement = board.setString(replacement, forType: .string)
        ownedChange = board.changeCount
        guard wroteReplacement, targetStillFocused(), board.changeCount == ownedChange,
              postCommandKey(kVK_ANSI_V, to: target) else { return false }
        Thread.sleep(forTimeInterval: 0.25)
        return true
    }

    private static func isSecure(_ element: AXUIElement) -> Bool {
        attribute(element, kAXSubroleAttribute) as String? == kAXSecureTextFieldSubrole
    }

    private static func isFocused(_ element: AXUIElement, in app: AXUIElement, by name: String) -> Bool {
        guard let current: AXUIElement = attribute(app, name) else { return false }
        return CFEqual(element, current)
    }

    private static func postCommandKey(_ keyCode: Int, to target: NSRunningApplication) -> Bool {
        guard let source = CGEventSource(stateID: .combinedSessionState),
              let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: false),
              NSWorkspace.shared.frontmostApplication?.processIdentifier == target.processIdentifier else { return false }
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.post(tap: .cgSessionEventTap)
        up.post(tap: .cgSessionEventTap)
        return true
    }

    private static func attribute<T>(_ element: AXUIElement, _ name: String) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? T
    }
}
