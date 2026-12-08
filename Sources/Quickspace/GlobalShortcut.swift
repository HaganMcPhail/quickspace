import Carbon

/// Register only these shortcuts; Quickspace does not monitor other keystrokes.
final class GlobalShortcut {
    private var handler: EventHandlerRef?
    private var primary: EventHotKeyRef?
    private var alternate: EventHotKeyRef?
    private let action: () -> Void

    var primaryActive: Bool { primary != nil }
    var alternateActive: Bool { alternate != nil }

    init(action: @escaping () -> Void) {
        self.action = action
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var identifier = EventHotKeyID()
            let result = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID), nil,
                                           numericCast(MemoryLayout<EventHotKeyID>.size), nil, &identifier)
            guard result == noErr, identifier.signature == 0x51535043 else {
                return OSStatus(eventNotHandledErr)
            }
            Unmanaged<GlobalShortcut>.fromOpaque(context).takeUnretainedValue().action()
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)

        if status == noErr {
            alternate = register(id: 2, modifiers: UInt32(cmdKey | optionKey))
        }
    }

    func setPrimaryEnabled(_ enabled: Bool) {
        if enabled, primary == nil {
            primary = register(id: 1, modifiers: UInt32(cmdKey))
        } else if !enabled, let primary {
            UnregisterEventHotKey(primary)
            self.primary = nil
        }
    }

    private func register(id: UInt32, modifiers: UInt32) -> EventHotKeyRef? {
        guard handler != nil else { return nil }
        var reference: EventHotKeyRef?
        let identifier = EventHotKeyID(signature: 0x51535043, id: id)
        let status = RegisterEventHotKey(UInt32(kVK_Space), modifiers, identifier, GetApplicationEventTarget(),
                                         UInt32(kEventHotKeyExclusive), &reference)
        return status == noErr ? reference : nil
    }

    deinit {
        if let primary { UnregisterEventHotKey(primary) }
        if let alternate { UnregisterEventHotKey(alternate) }
        if let handler { RemoveEventHandler(handler) }
    }
}
