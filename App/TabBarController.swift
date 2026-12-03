import DepotKit
@preconcurrency import HotwireNative
import UIKit
import WebKit

/// The tab bar (spec AB-16, ADR 0006, ADR 0007): one tab per link of the Depot's top navigation, each with its own
/// Navigator, so a tab keeps its page while another shows. A tab's Navigator starts the first time the tab shows, so a
/// cold start meets the Basic Auth challenge once, not once per tab. Not Hotwire's `HotwireTabBarController`: tapping
/// the tab already selected must bring back the tab's own page (AB-20), which needs the delegate that one keeps for
/// itself.
@MainActor
final class TabBarController: UITabBarController, UITabBarControllerDelegate {
    private(set) var depotTabs: [DepotTab] = []  // `tabs` is UIKit's
    private(set) var navigators: [String: Navigator] = [:]  // by the tab's path
    private unowned let navigatorDelegate: NavigatorDelegate

    init(_ depotTabs: [DepotTab], navigatorDelegate: NavigatorDelegate) {
        self.navigatorDelegate = navigatorDelegate
        super.init(nibName: nil, bundle: nil)
        mode = .tabBar  // no sidebar on iPad
        update(depotTabs)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// A path that stays keeps its tab, Navigator and page, and stays selected if it was; when the selected one is gone
    /// the first tab is selected. The caller starts it (`startSelected`).
    /// ponytail: at most five tabs work on the iPhone; iOS's "Mehr" list doesn't show a Navigator's page. Handle more
    /// when the Depot gets a sixth top link (ADR 0007).
    func update(_ new: [DepotTab]) {
        let selected = selectedTab?.identifier
        // UIKit reports a selection while the tabs change: that must not start a tab before the router has routed.
        delegate = nil
        defer { delegate = self }
        depotTabs = new
        navigators = Dictionary(uniqueKeysWithValues: new.map { tab in
            (tab.path, navigators[tab.path] ?? Navigator(
                configuration: .init(name: tab.path, startLocation: tab.url(base: AppConfig.base)),
                delegate: navigatorDelegate))
        })
        tabs = new.map { tab in
            let navigator = navigators[tab.path]!
            let item = tabs.first { $0.identifier == tab.path }
                ?? UITab(title: tab.title, image: UIImage(systemName: tab.symbol), identifier: tab.path) { _ in
                    navigator.rootViewController
                }
            item.title = tab.title
            return item
        }
        selectedTab = tabs.first { $0.identifier == selected } ?? tabs.first
    }

    var current: DepotTab { depotTabs.first { $0.path == selectedTab?.identifier } ?? depotTabs[0] }
    var activeNavigator: Navigator { navigators[current.path]! }

    /// The path of the tab `navigator` belongs to.
    func path(of navigator: Navigator) -> String? {
        navigators.first { $0.value === navigator }?.key
    }

    func select(_ tab: DepotTab) {
        selectedTab = self.tab(forIdentifier: tab.path)
    }

    /// The tab already selected: a ☰ item may have replaced its page; the tab's own page comes back (AB-20).
    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        if tab == selectedTab, let depotTab = depotTabs.first(where: { $0.path == tab.identifier }) {
            let top = navigators[depotTab.path]!.rootViewController.topViewController as? Visitable
            if !depotTab.isOwnPage(top?.currentVisitableURL, base: AppConfig.base) {
                AppRouter.shared.show(depotTab.url(base: AppConfig.base))
            }
        }
        return true
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelectTab selectedTab: UITab, previousTab: UITab?) {
        startSelected()
    }

    /// The selected tab loads its own page the first time it shows; a tab that a route gave its page keeps that one.
    func startSelected() {
        if activeNavigator.rootViewController.viewControllers.isEmpty { activeNavigator.start() }
    }
}

extension DepotTab {
    /// The page has no symbol: the app's own for the Depot's three, one neutral symbol for any other (ADR 0007).
    var symbol: String {
        switch path {
        case "/": "briefcase"
        case "/charts": "chart.xyaxis.line"
        case "/verlierer": "chart.line.downtrend.xyaxis"
        default: "doc.text"
        }
    }
}

extension UIColor {
    /// Orange, never red: the Main Operator needs cyan/orange. Darker in light mode (#B34D00), where the system orange
    /// only reaches about 2.1:1.
    static let problemOrange = UIColor { traits in
        traits.userInterfaceStyle == .dark ? .systemOrange : UIColor(red: 0xB3 / 255, green: 0x4D / 255, blue: 0, alpha: 1)
    }
}

/// The ☰ button (spec AB-17, AB-18): the Depot's menu items, the page on screen ticked, the orange problem dot on the
/// button and on the item that carries it (Status). Orange, never red: the Main Operator needs cyan/orange.
@MainActor
enum MenuButton {
    static func make(_ menu: DepotMenu, in menus: DepotMenus, open: @escaping (URL) -> Void) -> UIBarButtonItem {
        let dot = UIImage(systemName: "circle.fill")?.withTintColor(.problemOrange, renderingMode: .alwaysOriginal)
        let actions = menu.items.map { item in
            let action = UIAction(title: item.title, state: item.active ? .on : .off) { _ in open(item.url) }
            if menus.dot(item) {
                action.image = dot
                action.accessibilityLabel = String(localized: "menu.item.problems", defaultValue: "\(item.title), Probleme")
            }
            return action
        }
        let button = UIBarButtonItem(image: UIImage(systemName: "line.3.horizontal"), menu: UIMenu(children: actions))
        if menus.problems {
            var badge = UIBarButtonItem.Badge.indicator()
            badge.backgroundColor = .problemOrange
            button.badge = badge
            button.accessibilityLabel = String(localized: "menu.label.problems", defaultValue: "Menü, Probleme")
        } else {
            button.accessibilityLabel = String(localized: "menu.label", defaultValue: "Menü")
        }
        return button
    }

    /// Posts the Depot's top navigation links (the tabs) and ☰ items to `depotMenu` after every Turbo render: `turbo:load` (a visit, also one the app
    /// starts) and `turbo:morph` (a same-page refresh, a Status submit). `textContent`, since the Depot hides `nav.main`
    /// in the app. A page without `nav.main` posts neither: the button goes, the tabs stay.
    static let script = WKUserScript(source: """
        (() => {
          const post = () => {
            const nav = document.querySelector("nav.main")
            const tabs = nav ? [...nav.querySelectorAll(":scope > a")].map(a => ({ title: a.textContent, href: a.href })) : []
            const items = nav ? [...nav.querySelectorAll(".menu-items a")].map(a => ({
              title: a.textContent, href: a.href, active: a.classList.contains("active"), dot: !!a.querySelector(".alert-dot")
            })) : []
            window.webkit.messageHandlers.depotMenu.postMessage({ tabs, items, problems: !!nav?.querySelector(".alert-dot") })
          }
          document.addEventListener("turbo:load", post)
          document.addEventListener("turbo:morph", post)
        })()
        """, injectionTime: .atDocumentStart, forMainFrameOnly: true)
}
