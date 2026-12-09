import Foundation

/// US-layout characters → USB HID keyboard usages, for typing into the simulator.
nonisolated enum HIDKeyboard {
    struct Stroke: Equatable {
        let usage: UInt32
        let shift: Bool
    }

    static let leftShift: UInt32 = 0xE1
    static let leftCommand: UInt32 = 0xE3

    /// A Mac modifier key: its key code, the HID usage it becomes, and its bit in the device-dependent
    /// part of `NSEvent.modifierFlags` (NX_DEVICE…KEYMASK), which tells left from right.
    struct Modifier: Equatable, Sendable {
        let keyCode: UInt16
        let usage: UInt32
        let deviceBit: UInt
    }

    /// Command is left out: ⌘ shortcuts belong to the Mac (⌘V pastes, though).
    static let modifiers: [Modifier] = [
        Modifier(keyCode: 56, usage: 0xE1, deviceBit: 0x02),   // left shift
        Modifier(keyCode: 60, usage: 0xE5, deviceBit: 0x04),   // right shift
        Modifier(keyCode: 59, usage: 0xE0, deviceBit: 0x01),   // left control
        Modifier(keyCode: 62, usage: 0xE4, deviceBit: 0x2000), // right control
        Modifier(keyCode: 58, usage: 0xE2, deviceBit: 0x20),   // left option
        Modifier(keyCode: 61, usage: 0xE6, deviceBit: 0x40),   // right option
    ]

    static let capsLockKeyCode: UInt16 = 57
    static let capsLock: UInt32 = 0x39

    /// Whether the modifier behind a flagsChanged event went down (true) or up (false); nil for keys
    /// that aren't forwarded.
    static func modifierChange(keyCode: UInt16, flags: UInt) -> (Modifier, Bool)? {
        guard let modifier = modifiers.first(where: { $0.keyCode == keyCode }) else { return nil }
        return (modifier, flags & modifier.deviceBit != 0)
    }

    static let named: [String: UInt32] = [
        "return": 0x28, "enter": 0x28, "escape": 0x29, "esc": 0x29, "backspace": 0x2A, "delete": 0x2A,
        "tab": 0x2B, "space": 0x2C, "right": 0x4F, "left": 0x50, "down": 0x51, "up": 0x52,
        "arrowright": 0x4F, "arrowleft": 0x50, "arrowdown": 0x51, "arrowup": 0x52, "home": 0x4A, "end": 0x4D,
    ]

    private static let plain: [Character: UInt32] = {
        var map: [Character: UInt32] = [:]
        for (offset, letter) in "abcdefghijklmnopqrstuvwxyz".enumerated() { map[letter] = 0x04 + UInt32(offset) }
        for (offset, digit) in "123456789".enumerated() { map[digit] = 0x1E + UInt32(offset) }
        map["0"] = 0x27
        map["\n"] = 0x28; map["\t"] = 0x2B; map[" "] = 0x2C
        map["-"] = 0x2D; map["="] = 0x2E; map["["] = 0x2F; map["]"] = 0x30; map["\\"] = 0x31
        map[";"] = 0x33; map["'"] = 0x34; map["`"] = 0x35; map[","] = 0x36; map["."] = 0x37; map["/"] = 0x38
        return map
    }()

    private static let shifted: [Character: Character] = [
        "!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6", "&": "7", "*": "8", "(": "9", ")": "0",
        "_": "-", "+": "=", "{": "[", "}": "]", "|": "\\", ":": ";", "\"": "'", "~": "`", "<": ",", ">": ".", "?": "/",
    ]

    /// nil for characters the US layout cannot produce (emoji, accents).
    static func stroke(for character: Character) -> Stroke? {
        if let usage = plain[character] { return Stroke(usage: usage, shift: false) }
        if character.isUppercase, let lower = character.lowercased().first, let usage = plain[lower] {
            return Stroke(usage: usage, shift: true)
        }
        if let base = shifted[character], let usage = plain[base] { return Stroke(usage: usage, shift: true) }
        return nil
    }

    static func stroke(forKeyName name: String) -> Stroke? {
        if let usage = named[name.lowercased()] { return Stroke(usage: usage, shift: false) }
        if name.count == 1, let character = name.first { return stroke(for: character) }
        return nil
    }
}
