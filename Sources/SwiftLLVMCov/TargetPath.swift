/// The folder of a part of a project, for data that isn't from a Swift package and so names no targets.
///
/// Several folders may have the same name; together they are one target.
///
/// - Since: 0.3.0
public struct TargetPath: Hashable, Sendable {
    /// The name for the report, such as `App`.
    ///
    /// - Since: 0.3.0
    public var name: String
    /// The folder, relative to the one of the report, such as `Sources/App`.
    ///
    /// - Since: 0.3.0
    public var folder: String

    /// Names a folder.
    ///
    /// - Since: 0.3.0
    public init(name: String, folder: String) {
        self.name = name
        self.folder = folder
    }

    /// Reads `NAME=FOLDER`. `nil` if one of them is missing.
    ///
    /// - Since: 0.3.0
    public init?(_ text: String) {
        guard let separator = text.firstIndex(of: "=") else { return nil }
        self.init(name: String(text[..<separator]), folder: String(text[text.index(after: separator)...]))
        guard !name.isEmpty, !folder.isEmpty else { return nil }
    }

    /// The parts of the folder, without those that say nothing, as in `./Sources/`.
    private var parts: [Substring] { folder.split(separator: "/").filter { $0 != "." } }

    /// The target of a file: the one with the innermost folder around it.
    static func target(of path: String, in targets: [Self]) -> String? {
        let file = path.split(separator: "/")
        return targets.filter { file.count > $0.parts.count && file.starts(with: $0.parts) }
            .max { $0.parts.count < $1.parts.count }?
            .name
    }
}
