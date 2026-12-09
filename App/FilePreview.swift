import DepotKit
import QuickLook
import UIKit

/// Downloads a PDF or the CSV export with the app's cookies and shows it in QuickLook with the share button
/// (spec DF-1…4). The temporary file goes when the preview closes, is dismissed programmatically, or on next launch.
@MainActor
final class FilePreview: NSObject, QLPreviewControllerDataSource, @preconcurrency QLPreviewControllerDelegate {
    private static var current: FilePreview?
    private static var isLoading = false
    private nonisolated static let store = PreviewFileStore()
    /// The file whose last download got a login answer; the login (AppRouter) clears it. A second login answer for
    /// it with no login in between shows `file.failed` instead of reloading again (DF-3).
    static var lastLoginAnswer: URL?
    private let file: URL

    private init(file: URL) { self.file = file }

    deinit {
        Self.store.remove(file)
    }

    static func open(_ url: URL, from presenter: UIViewController) {
        guard !isLoading, current == nil, presenter.presentedViewController == nil else { return }
        isLoading = true
        let spinner = UIActivityIndicatorView(style: .large)
        spinner.center = CGPoint(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY)
        spinner.autoresizingMask = [.flexibleLeftMargin, .flexibleRightMargin, .flexibleTopMargin, .flexibleBottomMargin]
        presenter.view.addSubview(spinner)
        spinner.startAnimating()
        Task {
            defer {
                isLoading = false
                spinner.removeFromSuperview()
            }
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
            let file: URL
            do {
                file = try store.stage(downloaded: downloaded, name: name)
            } catch {
                log.error("file move failed: \(error.localizedDescription, privacy: .public)")
                fail(on: presenter)
                return
            }
            guard presenter.presentedViewController == nil, presenter.view.window != nil else {
                store.remove(file)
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

    /// Releases the active preview so a programmatic dismissal (e.g. an App-Mitteilung) removes its temporary file at once.
    static func clear() {
        current = nil
    }

    /// Wipes temporary preview files left behind by a force-quit.
    static func cleanUpStaleFiles() {
        store.cleanAll()
    }

    private static func fail(on presenter: UIViewController) {
        guard presenter.presentedViewController == nil, presenter.view.window != nil else { return }
        let alert = UIAlertController(title: String(localized: "file.failed", defaultValue: "Datei konnte nicht geladen werden."),
                                      message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        presenter.present(alert, animated: true)
    }

    func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

    func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem { file as NSURL }

    func previewControllerDidDismiss(_ controller: QLPreviewController) {
        Self.store.remove(file)
        if Self.current === self {
            Self.current = nil
        }
    }
}
