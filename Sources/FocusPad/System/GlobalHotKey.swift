import Carbon.HIToolbox
import Foundation

/// A system-wide hotkey registered with Carbon (`RegisterEventHotKey`), which needs
/// no Accessibility or Input Monitoring permission. ⌃⌥F by default.
@MainActor
final class GlobalHotKey {
    nonisolated(unsafe) private static var action: (@MainActor () -> Void)?
    nonisolated(unsafe) private static let callback: EventHandlerUPP = { _, _, _ in
        // Carbon delivers hotkey events on the main thread, so this is safe to assume.
        MainActor.assumeIsolated {
            GlobalHotKey.action?()
        }
        return noErr
    }

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?

    /// Registers the hotkey. If another app already owns the combination, the app keeps working
    /// from the menu bar item and a note is logged.
    init(keyCode: UInt32, modifiers: UInt32) {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let handlerStatus = InstallEventHandler(
            GetApplicationEventTarget(), GlobalHotKey.callback, 1, &eventType, nil, &handlerRef)
        let hotKeyID = EventHotKeyID(signature: OSType(0x4650_4144), id: 1)
        let registerStatus = RegisterEventHotKey(
            keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
        if handlerStatus != noErr || registerStatus != noErr {
            NSLog("FocusPad: could not register the global hotkey (OSStatus %d). Use the menu bar item.", registerStatus)
        }
    }

    /// Sets what the hotkey does. Kept static because Carbon callbacks cannot capture context.
    static func onPress(_ handler: @escaping @MainActor () -> Void) {
        action = handler
    }
}
