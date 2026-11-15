import DepotKit
import QuickLook
import UIKit

/// Downloads a PDF or the CSV export with the app's cookies and shows it in QuickLook with the share button
/// (spec DF-1…4). The temporary file goes when the preview closes.
@MainActor
final class FilePreview: NSObject, @preconcurrency QLPreviewControllerDataSource, @preconcurrency QLPreviewControllerDelegate {
    private static var current: FilePreview?
    /// The file whose last download got a login answer; the login (AppRouter) clears it. A second login answer for
    /// it with no login in between shows `file.failed` instead of reloading again (DF-3).
    static var lastLoginAnswer: URL?
    private let file: URL

    private init(file: URL) { self.file = file }

    static func open(_ url: URL, from presenter: UIViewController) {
        let spinner = UIActivityIndicatorView(style: .large)
        spinner.center = CGPoint(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY)
        presenter.view.addSubview(spinner)
        spinner.startAnimating()
        Task {
            defer { spinner.removeFromSuperview() }
            let result = await NativeClient.download(url)
            guard case .ok(let downloaded, let response) = result else {
                // A login answer: the page reload runs the missing login step; the next tap opens the file (DF-3).
                if case .needsLogin = result, lastLoginAnswer != url {
                    lastLoginAnswer = url
                    AppRouter.shared.reloadForLogin()
                } else {
                    lastLoginAnswer = nil
                    fail(on: presenter)
                }
                return
            }
            lastLoginAnswer = nil
            let name = FileName.from(contentDisposition: response.value(forHTTPHeaderField: "Content-Disposition"),
                                     url: url, mimeType: response.mimeType)
            let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            let file = folder.appending(path: name)
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try FileManager.default.moveItem(at: downloaded, to: file)
            } catch {
                log.error("file move failed: \(error.localizedDescription, privacy: .public)")
                fail(on: presenter)
                return
            }
            let preview = FilePreview(file: file)
            current = preview
            let controller = QLPreviewController()
            controller.dataSource = preview
            controller.delegate = preview
            presenter.present(controller, animated: true)
        }
    }

    private static func fail(on presenter: UIViewController) {
        let alert = UIAlertController(title: String(localized: "file.failed", defaultValue: "Datei konnte nicht geladen werden."),
                                      message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        presenter.present(alert, animated: true)
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem { file as NSURL }

    func previewControllerDidDismiss(_ controller: QLPreviewController) {
        try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
        Self.current = nil
    }
}
