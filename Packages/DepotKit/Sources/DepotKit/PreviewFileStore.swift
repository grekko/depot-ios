import Foundation

/// Stages downloaded PDFs and CSVs inside one dedicated temporary folder (`tmp/FilePreview`) and cleans them up
/// when a preview closes, fails to stage, or after a force-quit on next launch (spec DF-4).
public struct PreviewFileStore: Sendable {
    public let root: URL

    public init(root: URL = FileManager.default.temporaryDirectory.appending(path: "FilePreview", directoryHint: .isDirectory)) {
        self.root = root
    }

    /// Moves `downloaded` into a fresh subfolder under `root` named `name`. If staging fails, removes `downloaded`
    /// and any empty subfolder created so no temporary file is left behind.
    public func stage(downloaded: URL, name: String) throws -> URL {
        let folder = root.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let destination = folder.appending(path: name)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: downloaded, to: destination)
            return destination
        } catch {
            try? FileManager.default.removeItem(at: downloaded)
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    /// Removes the staged file's parent subfolder under `root`. Safe to call more than once (both on dismiss and in `deinit`).
    public func remove(_ file: URL) {
        let folder = file.deletingLastPathComponent()
        guard folder.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL.path
                == root.resolvingSymlinksInPath().standardizedFileURL.path else { return }
        try? FileManager.default.removeItem(at: folder)
    }

    /// Wipes the `FilePreview` folder on app launch so files left by a force-quit are removed.
    public func cleanAll() {
        try? FileManager.default.removeItem(at: root)
    }
}
