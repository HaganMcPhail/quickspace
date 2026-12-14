/// An ordered list of pinned app paths. Position decides the ⌘1–⌘9 slot.
public struct PinnedApps: Equatable {
    public static let limit = 9

    public enum ToggleResult: Equatable {
        case pinned(slot: Int)
        case unpinned
        case full
    }

    public private(set) var paths: [String]

    public init(paths: [String] = []) {
        var seen = Set<String>()
        self.paths = Array(paths.filter { seen.insert($0).inserted }.prefix(Self.limit))
    }

    /// The 1-based slot for `path`, or nil when it isn't pinned.
    public func slot(of path: String) -> Int? {
        paths.firstIndex(of: path).map { $0 + 1 }
    }

    /// The path pinned to a 1-based `slot`, or nil when the slot is empty.
    public func path(forSlot slot: Int) -> String? {
        paths.indices.contains(slot - 1) ? paths[slot - 1] : nil
    }

    @discardableResult
    public mutating func toggle(_ path: String) -> ToggleResult {
        if let index = paths.firstIndex(of: path) {
            paths.remove(at: index)
            return .unpinned
        }
        guard paths.count < Self.limit else { return .full }
        paths.append(path)
        return .pinned(slot: paths.count)
    }

    /// Drops pins whose path isn't in `available`, keeping the remaining order.
    public func pruned(keeping available: Set<String>) -> PinnedApps {
        PinnedApps(paths: paths.filter(available.contains))
    }
}
