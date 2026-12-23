import Carbon.HIToolbox

// System-wide ⌃⌥⌘S. Carbon hot keys do not need the Accessibility permission.
final class Shortcut {
    private var key: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            Unmanaged<Shortcut>.fromOpaque(context!).takeUnretainedValue().action()
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func setEnabled(_ enabled: Bool) {
        if let key { UnregisterEventHotKey(key) }
        key = nil
        guard enabled else { return }
        let id = EventHotKeyID(signature: 0x5350_4155, id: 1)
        RegisterEventHotKey(UInt32(kVK_ANSI_S), UInt32(controlKey | optionKey | cmdKey), id,
                            GetApplicationEventTarget(), 0, &key)
    }

    deinit {
        setEnabled(false)
        if let handler { RemoveEventHandler(handler) }
    }
}
