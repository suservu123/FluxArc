// MARK: - HeldContacts
// Tracks fingers and buttons held down so they can be released.
struct HeldContacts<Key: Hashable> {
    private(set) var touches: [Key: UInt32] = [:]
    private(set) var buttons: [Key: UInt32] = [:]

    mutating func beginTouch(_ key: Key) -> UInt32 {
        var id: UInt32 = 0
        while touches.values.contains(id) { id += 1 }
        touches[key] = id
        return id
    }

    mutating func endTouch(_ key: Key) -> UInt32? { touches.removeValue(forKey: key) }

    mutating func press(_ button: UInt32, by key: Key) { buttons[key] = button }

    mutating func release(_ key: Key) -> UInt32? { buttons.removeValue(forKey: key) }

    mutating func releaseAll() -> (touches: [UInt32], buttons: [UInt32]) {
        defer { (touches, buttons) = ([:], [:]) }
        return (touches.values.sorted(), buttons.values.sorted())
    }
}
// End: HeldContacts
