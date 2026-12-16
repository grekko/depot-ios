import DepotKit
import SwiftUI
import UIKit
import WidgetKit

/// Widget-Zugang (spec widget.md, WA-1 to WA-3): puts the Positionen-Widget's token from the clipboard into the shared
/// Keychain. Shows only whether it is stored, never a value, and has no field to type into (decision 1).
struct WidgetAccessView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var stored = Keychain.shared.apiToken != nil
    @State private var result: Result?

    enum Result { case saved, invalid, failed }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(String(localized: "access.body", defaultValue: "Kopiere am Mac den Zugang in die Zwischenablage und setze ihn hier ein. Der Wert bleibt nur im Schlüsselbund dieses iPhones."))
                }
                Section {
                    row(String(localized: "access.token", defaultValue: "Schlüssel"), stored: stored)
                }
                Section {
                    PasteButton(payloadType: String.self) { strings in
                        Task { @MainActor in paste(strings.joined(separator: "\n")) }
                    }
                } footer: {
                    switch result {
                    case .saved:
                        Label(String(localized: "access.saved", defaultValue: "Gespeichert."), systemImage: "checkmark.circle")
                    case .invalid:
                        Label(String(localized: "access.invalid", defaultValue: "Die Zwischenablage enthält keinen Zugang (eine Zeile)."),
                              systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    case .failed:
                        Label(String(localized: "access.failed", defaultValue: "Nicht gespeichert: Der Schlüsselbund hat abgelehnt. Bitte erneut einsetzen."),
                              systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    case nil:
                        EmptyView()
                    }
                }
            }
            .navigationTitle(String(localized: "access.title", defaultValue: "Widget-Zugang"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "access.done", defaultValue: "Fertig")) { dismiss() }
                }
            }
        }
    }

    /// Stored or missing, with an icon as the second signal next to the word (AGENTS.md, Colour).
    private func row(_ title: String, stored: Bool) -> some View {
        HStack {
            Text(title)
            Spacer()
            Label(stored ? String(localized: "access.stored", defaultValue: "gespeichert")
                         : String(localized: "access.missing", defaultValue: "fehlt"),
                  systemImage: stored ? "checkmark.circle" : "minus.circle")
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    /// WA-2, WA-3: one line is written (update, else add), then the clipboard is emptied and the widget reloads;
    /// anything else writes nothing and leaves the clipboard.
    private func paste(_ text: String) {
        guard let token = WidgetAccess.parse(text) else {
            result = .invalid
            return
        }
        let status = Keychain.shared.write(.apiToken, token)
        stored = Keychain.shared.apiToken != nil
        WidgetCenter.shared.reloadAllTimelines()
        guard status == errSecSuccess else {
            log.error("Keychain write: \(status)")
            result = .failed  // the clipboard keeps the value, so a second try needs no new copy
            return
        }
        UIPasteboard.general.items = []
        result = .saved
        log.info("Widget-Zugang saved")
    }
}
