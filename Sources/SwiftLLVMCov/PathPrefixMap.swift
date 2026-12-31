import Foundation

/// Where a folder of the computer that measured the coverage is on this one.
///
/// Coverage data names files by their full path. This lets a report on Linux read data from Windows, for example.
///
/// - Since: 0.3.0
public struct PathPrefixMap: Hashable, Sendable {
    /// The folder in the coverage data, such as `D:\a\repo\repo`.
    ///
    /// - Since: 0.3.0
    public var old: String
    /// The same folder here; a relative path starts at the folder of the report.
    ///
    /// - Since: 0.3.0
    public var new: String

    /// Creates a map from one folder to another.
    ///
    /// - Since: 0.3.0
    public init(old: String, new: String) {
        self.old = old
        self.new = new
    }

    /// Reads `OLD=NEW`, the form compilers use for such options. `nil` if there is no `=` or nothing before it.
    ///
    /// - Since: 0.3.0
    public init?(_ text: String) {
        guard let separator = text.firstIndex(of: "="), separator > text.startIndex else { return nil }
        self.init(old: String(text[..<separator]), new: String(text[text.index(after: separator)...]))
    }

    /// The path here, or `nil` if the file isn't in the old folder.
    func apply(to path: String, in directory: URL) -> String? {
        // Only for a folder of Windows: elsewhere a backslash may be part of a name.
        let isWindows = old.contains("\\") || old.dropFirst().first == ":"
        func parts(_ path: String) -> [Substring] {
            path.split(omittingEmptySubsequences: false) { $0 == "/" || (isWindows && $0 == "\\") }
        }
        var folder = parts(old)
        while folder.count > 1, folder.last?.isEmpty == true { folder.removeLast() }
        let file = parts(path)
        // By folder, not by character: `/a/repo` isn't the start of `/a/repository`.
        guard file.count > folder.count, file.starts(with: folder) else { return nil }
        let base = new.hasPrefix("/") ? URL(fileURLWithPath: new, isDirectory: true) : directory.appending(path: new)
        return base.appending(path: file.dropFirst(folder.count).joined(separator: "/")).path(percentEncoded: false)
    }
}
