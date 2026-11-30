import Foundation

/// A group of clips.
///
/// Ditto stores groups as rows in the same table as clips, flagged with
/// `bIsGroup = 1` and linked to their parent via `lParentID`, which allows
/// arbitrarily nested group hierarchies. We model that with a dedicated type
/// and a parent identifier.
public final class Group: Identifiable, Hashable, Codable {

    public let id: UUID

    /// The group's display name.
    public var name: String

    /// The parent group's id, or `nil` for a top-level group.
    public var parentID: UUID?

    /// Ordering within the parent, matching Ditto's `clipGroupOrder`.
    public var sortIndex: Int64

    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        parentID: UUID? = nil,
        sortIndex: Int64 = 0,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.parentID = parentID
        self.sortIndex = sortIndex
        self.createdAt = createdAt
    }

    public static func == (lhs: Group, rhs: Group) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

/// A group together with its children, for rendering a tree.
public struct GroupNode: Identifiable {
    public let group: Group
    public let children: [GroupNode]
    /// The number of clips directly inside this group.
    public let clipCount: Int

    public var id: UUID { group.id }

    public init(group: Group, children: [GroupNode], clipCount: Int) {
        self.group = group
        self.children = children
        self.clipCount = clipCount
    }

    /// The total number of clips in this group and all its descendants.
    public var totalClipCount: Int {
        clipCount + children.reduce(0) { $0 + $1.totalClipCount }
    }
}
