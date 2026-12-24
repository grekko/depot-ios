import DepotKit
@preconcurrency import HotwireNative
import UIKit
import WebKit

/// The tab bar (spec AB-16, ADR 0007, ADR 0009, ADR 0010): one tab per link of the Depot's top navigation, then
/// Status, each with its own Navigator, so a tab keeps its page while another shows. A tab shows only its own page;
/// every other page shows in the Menü-Sheet, a Navigator of its own presented over the tab bar. Only the selected tab
/// starts at launch so a cold start meets the Depot's login page once; once the selected tab's signed-in
/// page has rendered, the other tabs preload one at a time in the background. Not Hotwire's `HotwireTabBarController`:
/// it fixes its tabs at creation, and the tabs here are rebuilt from the page, keeping each Navigator (ADR 0007).
@MainActor
final class TabBarController: UITabBarController, UITabBarControllerDelegate {
    /// The Menü-Sheet's identifier, which no path can be.
    static let sheetKey = "sheet"
    private static let statusTitle = String(localized: "status.label", defaultValue: "Status")

    private(set) var depotTabs: [DepotTab] = []  // `tabs` is UIKit's; Status last
    private(set) var navigators: [String: Navigator] = [:]  // by the tab's path, or `sheetKey`
    private unowned let navigatorDelegate: NavigatorDelegate
    /// The problem dot where the badge isn't drawn: iPad's top tab bar draws neither badges nor tab images (ADR 0008).
    private let topBarDot: UIView = {
        let dot = UIView(frame: CGRect(x: 0, y: 0, width: 9, height: 9))
        dot.backgroundColor = .problemOrange
        dot.layer.cornerRadius = 4.5
        dot.isUserInteractionEnabled = false
        dot.isAccessibilityElement = false
        dot.isHidden = true
        return dot
    }()

    init(_ depotTabs: [DepotTab], navigatorDelegate: NavigatorDelegate) {
        self.navigatorDelegate = navigatorDelegate
        super.init(nibName: nil, bundle: nil)
        mode = .tabBar  // no sidebar on iPad
        update(depotTabs)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.addSubview(topBarDot)
    }

    private var statusTab: UITab? { tab(forIdentifier: DepotTab.statusPath) }

    /// The top bar's dot follows the Status tab: a tab-list change and a rotation move it.
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let topBar = traitCollection.userInterfaceIdiom == .pad && traitCollection.horizontalSizeClass == .regular
        let frame = statusTab?.frame(in: view) ?? .null
        topBarDot.isHidden = !topBar || statusTab?.badgeValue == nil || frame.isNull || frame.isEmpty
        guard !topBarDot.isHidden else { return }
        topBarDot.center = CGPoint(x: frame.maxX - 10, y: frame.minY + 6)
        view.bringSubviewToFront(topBarDot)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// `read` is the page's top navigation; Status comes last. A path that stays keeps its tab, Navigator and page,
    /// and stays selected if it was; when the selected one is gone the first tab is selected. The caller starts the
    /// selected tab (`startSelected`).
    /// ponytail: with Status, at most four read tabs fit the iPhone before iOS's "Mehr" list, which doesn't show a
    /// Navigator's page. Handle more when the Depot gets a fifth top link (ADR 0008).
    func update(_ read: [DepotTab]) {
        let new = read.withStatus(title: Self.statusTitle)
        let selected = selectedTab?.identifier
        // UIKit reports a selection while the tabs change: that must not start a tab before the router has routed.
        delegate = nil
        defer { delegate = self }
        depotTabs = new
        var kept = Dictionary(uniqueKeysWithValues: new.map { tab in
            (tab.path, navigators[tab.path] ?? .depot(
                .init(name: tab.path, startLocation: tab.url(base: AppConfig.base)), delegate: navigatorDelegate))
        })
        kept[Self.sheetKey] = navigators[Self.sheetKey]
        navigators = kept
        // Workaround for an iOS bug (27.3, iPhone Duo's side bar): a shown bar keeps the kept tabs' old places, so two tabs
        // are drawn on top of each other until a tap. `setTabs(_:animated:)` and `performBatchUpdates` do the same; a bar
        // hidden during the change is laid out anew. Hidden only where the bar stands upright (the Duo's side bar; its
        // size classes are an ordinary iPhone's, so only the bar's own shape tells): on the iPad's top bar a hidden bar
        // left the Status dot behind, and on an iPhone it cut a scrolled page's offset by the bar's height.
        let sideBar = tabBar.bounds.height > tabBar.bounds.width
        isTabBarHidden = sideBar
        defer { isTabBarHidden = false }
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
        view.setNeedsLayout()
    }

    /// Whether `read` (the page's top navigation) is the tab bar's.
    func shows(_ read: [DepotTab]) -> Bool {
        read.withStatus(title: Self.statusTitle) == depotTabs
    }

    /// The selected tab's identifier.
    var currentKey: String { selectedTab?.identifier ?? depotTabs[0].path }
    /// The Menü-Sheet's Navigator while it is up, else the selected tab's.
    var activeNavigator: Navigator { shownSheet ?? navigators[currentKey]! }

    /// The Menü-Sheet's Navigator while the sheet is presented.
    var shownSheet: Navigator? {
        navigators[Self.sheetKey].flatMap { $0.rootViewController.presentingViewController == nil ? nil : $0 }
    }

    /// A fresh Navigator for the Menü-Sheet, so it never shows the page it had when it was last closed (ADR 0010). The
    /// caller routes it, then presents it (`AppRouter.show`).
    func newSheet() -> Navigator {
        let navigator = Navigator.depot(.init(name: Self.sheetKey, startLocation: AppConfig.base),
                                        delegate: navigatorDelegate)
        navigator.rootViewController.modalPresentationStyle = .pageSheet
        navigators[Self.sheetKey] = navigator
        return navigator
    }

    /// The identifier of the tab `navigator` belongs to.
    func key(of navigator: Navigator) -> String? {
        navigators.first { $0.value === navigator }?.key
    }

    /// The identifier of the tab whose main web view is `webView`.
    func key(of webView: WKWebView?) -> String? {
        guard let webView else { return nil }
        return navigators.first { $0.value.session.webView === webView }?.key
    }

    /// The identifier of the tab whose navigation stack holds `controller`.
    func key(of controller: UIViewController) -> String? {
        navigators.first { $0.value.rootViewController.viewControllers.contains(controller) }?.key
    }

    /// Whether `webView` belongs to any Navigator of this tab bar (main or modal).
    func owns(_ webView: WKWebView) -> Bool {
        navigators.values.contains { $0.session.webView === webView || $0.modalSession.webView === webView }
    }

    /// Web tabs that already have a page (shown, routed or preloading).
    var loadedKeys: Set<String> {
        Set(depotTabs.map(\.path).filter(hasPage))
    }

    private func hasPage(_ key: String) -> Bool {
        !(navigators[key]?.rootViewController.viewControllers.isEmpty ?? true)
    }

    /// What is open over the page: the Menü-Sheet when shown, what is presented over it, and over the tab bar.
    var openOverPage: (sheet: Navigator?, overSheet: Bool, overTabBar: Bool) {
        let sheet = shownSheet
        return (sheet, sheet?.rootViewController.presentedViewController != nil, presentedViewController != nil)
    }

    /// Where `url` shows: its tab, else the Menü-Sheet (spec AB-17, AB-19, AM-1).
    func key(for url: URL) -> String {
        depotTabs.tab(for: url, base: AppConfig.base)?.path ?? Self.sheetKey
    }

    func select(_ key: String) {
        selectedTab = tab(forIdentifier: key)
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelectTab selectedTab: UITab, previousTab: UITab?) {
        startSelected()
    }

    /// Starts the tab `key` with its root URL if it has no page yet; a tab that a route or preload already gave a page
    /// keeps it.
    func start(_ key: String) {
        guard key != Self.sheetKey, !hasPage(key) else { return }
        navigators[key]?.start()
    }

    /// Starts the selected web tab if it has no page yet; a tab that a route or preload already gave a page keeps it.
    func startSelected() {
        start(currentKey)
    }

    /// The orange dot on the Status tab (spec AB-18): a badge, orange through the tab bar's appearance; on iPad's top
    /// bar `topBarDot`.
    func showProblems(_ problems: Bool) {
        guard let statusTab, (statusTab.badgeValue != nil) != problems else { return }
        statusTab.badgeValue = problems ? "" : nil
        view.setNeedsLayout()
        statusTab.viewController?.tabBarItem.accessibilityLabel = problems
            ? String(localized: "status.label.problems", defaultValue: "Status, Probleme") : nil
        if problems, tabBar.standardAppearance.stackedLayoutAppearance.normal.badgeBackgroundColor != .problemOrange {
            let appearance = tabBar.standardAppearance.copy()
            for layout in [appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance,
                           appearance.compactInlineLayoutAppearance] {
                layout.normal.badgeBackgroundColor = .problemOrange
                layout.selected.badgeBackgroundColor = .problemOrange
            }
            tabBar.standardAppearance = appearance
            tabBar.scrollEdgeAppearance = appearance
        }
    }
}

extension DepotTab {
    /// The page has no symbol: the app's own for the Depot's known tabs, one neutral symbol for any other (ADR 0007).
    var symbol: String {
        switch path {
        case "/": "briefcase"
        case "/charts": "chart.xyaxis.line"
        case "/verlierer": "chart.line.downtrend.xyaxis"
        case "/trades": "arrow.left.arrow.right"
        case DepotTab.statusPath: "checklist"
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

/// The page script that reads the Depot's top navigation and ☰ (spec AB-16, AB-17).
@MainActor
enum MenuScript {
    /// Posts the Depot's top navigation links (the tabs) and ☰ items to `depotMenu` after every Turbo render: `turbo:load` (a visit, also one the app
    /// starts) and `turbo:morph` (a same-page refresh, a Status submit). `textContent`, since the Depot hides `nav.main`
    /// in the app. A page without `nav.main` posts neither: the tabs stay, the list is the newest page's.
    static let script = WKUserScript(source: """
        (() => {
          const post = () => {
            const nav = document.querySelector("nav.main")
            const tabs = nav ? [...nav.querySelectorAll(":scope > a")].map(a => ({ title: a.textContent, href: a.href })) : []
            const items = nav ? [...nav.querySelectorAll(".menu-items a")].map(a => ({ title: a.textContent, href: a.href })) : []
            window.webkit.messageHandlers.depotMenu.postMessage({ tabs, items, problems: !!nav?.querySelector(".alert-dot") })
          }
          document.addEventListener("turbo:load", post)
          document.addEventListener("turbo:morph", post)
        })()
        """, injectionTime: .atDocumentStart, forMainFrameOnly: true)
}
