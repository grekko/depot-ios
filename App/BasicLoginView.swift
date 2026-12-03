import SwiftUI
import UIKit

/// The native sheet for the Depot's Basic Auth (ADR 0002, spec AB-2, AB-3). Holds the password only until it is
/// handed to the challenge; nothing is stored.
struct BasicLoginView: View {
    @State var user: String
    @State private var password = ""
    let failed: Bool
    let submit: (String, String) -> Void
    @FocusState private var focus: Field?

    enum Field { case user, password }

    /// Orange, never red: the Main Operator needs cyan/orange. Darker in light mode (#B34D00, 4.7:1 on the sheet),
    /// where the system orange only reaches 2.1:1.
    private static let failureColor = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? .systemOrange : UIColor(red: 0xB3 / 255, green: 0x4D / 255, blue: 0, alpha: 1)
    })

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(String(localized: "login.user", defaultValue: "Benutzer"), text: $user)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .user)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                    SecureField(String(localized: "login.password", defaultValue: "Passwort"), text: $password)
                        .textContentType(.password)
                        .focused($focus, equals: .password)
                        .submitLabel(.go)
                        .onSubmit(send)
                } footer: {
                    if failed {
                        Text(String(localized: "login.failed", defaultValue: "Benutzer oder Passwort stimmt nicht."))
                            .foregroundStyle(Self.failureColor)
                    }
                }
                Button(String(localized: "login.submit", defaultValue: "Anmelden"), action: send)
                    .disabled(user.isEmpty || password.isEmpty)
            }
            .navigationTitle(String(localized: "login.title", defaultValue: "Bei Depot anmelden"))
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { focus = user.isEmpty ? .user : .password }
        }
    }

    private func send() {
        guard !user.isEmpty, !password.isEmpty else { return }
        submit(user, password)
    }

    @MainActor
    static func present(on presenter: UIViewController, user: String, failed: Bool, submit: @escaping (String, String) -> Void) {
        var host: UIHostingController<BasicLoginView>?
        host = UIHostingController(rootView: BasicLoginView(user: user, failed: failed) { user, password in
            // Answer only once the sheet is gone: a wrong password re-challenges at once, and the next sheet needs a
            // presenter that is still in the window.
            host?.dismiss(animated: true) { submit(user, password) }
        })
        guard let host else { return }
        host.isModalInPresentation = true // no swipe-away: the page behind needs the answer
        presenter.present(host, animated: true)
    }
}
