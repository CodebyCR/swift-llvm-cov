/// How the lines of a file are added up.
///
/// - Since: 0.3.0
public enum LineCounting: String, CaseIterable, Codable, Sendable {
    /// Each line of the file counts once.
    ///
    /// - Since: 0.3.0
    case once
    /// Like `llvm-cov report` and Xcode: the lines of a closure count again for each function or closure around it.
    /// That weighs nested code, such as SwiftUI views, more heavily.
    ///
    /// - Since: 0.3.0
    case llvm
}

extension CoverageReport {
    /// The same report with its lines added up in another way. Which lines ran doesn't change, only the numbers of
    /// lines and their percentage.
    ///
    /// - Since: 0.3.0
    public func counting(_ lineCounting: LineCounting) -> Self {
        var result = self
        result.lineCounting = lineCounting
        for index in result.files.indices { result.files[index].lineCounting = lineCounting }
        return result
    }
}
