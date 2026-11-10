import Foundation
import UniformTypeIdentifiers

/// The name a downloaded PDF or CSV gets in the preview (spec DF-1, DF-2): `Content-Disposition` first
/// (`filename*=` over `filename=`), else the URL's last path part plus the MIME type's extension.
/// Only a last path part, so a name can never point outside the temporary folder.
public enum FileName {
    public static func from(contentDisposition: String?, url: URL, mimeType: String? = nil) -> String {
        if let header = contentDisposition, let name = safe(extended(header) ?? plain(header)) { return name }
        let last = safe(url.lastPathComponent) ?? "Datei"
        if (last as NSString).pathExtension.isEmpty, let mimeType,
           let ext = UTType(mimeType: mimeType)?.preferredFilenameExtension {
            return "\(last).\(ext)"
        }
        return last
    }

    private static func extended(_ header: String) -> String? {
        guard let range = header.range(of: "filename*=", options: .caseInsensitive) else { return nil }
        let value = header[range.upperBound...].prefix { $0 != ";" }.trimmingCharacters(in: .whitespaces)
        guard let quote = value.range(of: "''") else { return nil }
        return String(value[quote.upperBound...]).removingPercentEncoding
    }

    private static func plain(_ header: String) -> String? {
        for part in header.split(separator: ";") {
            let item = part.trimmingCharacters(in: .whitespaces)
            guard item.lowercased().hasPrefix("filename=") else { continue }
            return String(item.dropFirst("filename=".count)).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        }
        return nil
    }

    private static func safe(_ name: String?) -> String? {
        guard let last = name?.split(separator: "/").last.map(String.init)?.trimmingCharacters(in: .whitespaces),
              !last.isEmpty, last != ".", last != ".." else { return nil }
        return last
    }
}
