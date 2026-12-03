import DepotKit
@preconcurrency import HotwireNative
import UIKit
import WebKit

/// The tab bar (spec AB-16, ADR 0006): Portfolio, Charts, Verlierer, each with its own Navigator, so a tab keeps its
/// page while another shows. A tab's Navigator starts the first time the tab shows, so a cold start meets the Basic
/// Auth challenge once, not three times at once. Not Hotwire's `HotwireTabBarController`: tapping the tab already
/// selected must bring back the tab's own page (AB-20), which needs the delegate that one keeps for itself.
@MainActor
final class TabBarController: UITabBarController, UITabBarControllerDelegate {
    let navigators: [DepotTab: Navigator]

    init(navigatorDelegate: NavigatorDelegate) {
        navigators = Dictionary(uniqueKeysWithValues: DepotTab.allCases.map { tab in
            (tab, Navigator(configuration: .init(name: tab.rawValue, startLocation: tab.url(base: AppConfig.base)),
                            delegate: navigatorDelegate))
        })
        super.init(nibName: nil, bundle: nil)
        tabs = DepotTab.allCases.map { tab in
            UITab(title: tab.title, image: UIImage(systemName: tab.symbol), identifier: tab.rawValue) { [navigators] _ in
                navigators[tab]!.rootViewController
            }
        }
        mode = .tabBar  // no sidebar on iPad
        delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var current: DepotTab { selectedTab.flatMap { DepotTab(rawValue: $0.identifier) } ?? .portfolio }
    var activeNavigator: Navigator { navigators[current]! }

    func tab(of navigator: Navigator) -> DepotTab? {
        navigators.first { $0.value === navigator }?.key
    }

    func select(_ tab: DepotTab) {
        selectedTab = self.tab(forIdentifier: tab.rawValue)
    }

    /// The tab already selected: a ☰ item may have replaced its page; the tab's own page comes back (AB-20).
    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        if tab == selectedTab, let depotTab = DepotTab(rawValue: tab.identifier) {
            let top = navigators[depotTab]!.rootViewController.topViewController as? Visitable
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
    var title: String {
        switch self {
        case .portfolio: String(localized: "tab.portfolio", defaultValue: "Portfolio")
        case .charts: String(localized: "tab.charts", defaultValue: "Charts")
        case .verlierer: String(localized: "tab.verlierer", defaultValue: "Verlierer")
        }
    }

    var symbol: String {
        switch self {
        case .portfolio: "briefcase"
        case .charts: "chart.xyaxis.line"
        case .verlierer: "chart.line.downtrend.xyaxis"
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

    /// Posts the Depot's ☰ items to `depotMenu` after every Turbo render: `turbo:load` (a visit, also one the app
    /// starts) and `turbo:morph` (a same-page refresh, a Status submit). `textContent`, since the Depot hides `nav.main`
    /// in the app. A page without `nav.main` posts no items, which takes the button away.
    static let script = WKUserScript(source: """
        (() => {
          const post = () => {
            const nav = document.querySelector("nav.main")
            const items = nav ? [...nav.querySelectorAll(".menu-items a")].map(a => ({
              title: a.textContent, href: a.href, active: a.classList.contains("active"), dot: !!a.querySelector(".alert-dot")
            })) : []
            window.webkit.messageHandlers.depotMenu.postMessage({ items, problems: !!nav?.querySelector(".alert-dot") })
          }
          document.addEventListener("turbo:load", post)
          document.addEventListener("turbo:morph", post)
        })()
        """, injectionTime: .atDocumentStart, forMainFrameOnly: true)
}
