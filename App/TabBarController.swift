import DepotKit
@preconcurrency import HotwireNative
import UIKit
import WebKit

/// The tab bar (spec AB-16, ADR 0007, ADR 0008, ADR 0009): one tab per link of the Depot's top navigation, then the
/// Menü (☰), each with its own Navigator, so a tab keeps its page while another shows. A web tab shows only its own
/// page; every other page shows under ☰. Only the selected tab starts at launch so a cold start meets the Access and
/// Basic Auth challenges once; once the selected tab's signed-in page has rendered, the other web tabs preload one at a
/// time in the background. The ☰ Navigator never loads a page of its own. Not Hotwire's `HotwireTabBarController`: a
/// tap on ☰ must be able to open the list instead of selecting the tab, which needs the delegate that one keeps for
/// itself.
@MainActor
final class TabBarController: UITabBarController, UITabBarControllerDelegate {
    /// The ☰ tab's identifier, which no path can be.
    static let menuKey = "menu"

    private(set) var depotTabs: [DepotTab] = []  // `tabs` is UIKit's
    private(set) var navigators: [String: Navigator] = [:]  // by the tab's identifier: a web tab's path, or `menuKey`
    private unowned let navigatorDelegate: NavigatorDelegate
    /// Opens the ☰ list (the router knows the menus).
    var openList: () -> Void = {}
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

    private(set) lazy var menuTab: UITab = {
        let navigator = Navigator(configuration: .init(name: Self.menuKey, startLocation: AppConfig.base),
                                  delegate: navigatorDelegate)
        navigators[Self.menuKey] = navigator
        return UITab(title: String(localized: "menu.label", defaultValue: "Menü"), image: UIImage(systemName: "line.3.horizontal"),
                     identifier: Self.menuKey) { _ in navigator.rootViewController }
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

    /// The top bar's dot follows the ☰ tab: a tab-list change and a rotation move it.
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let topBar = traitCollection.userInterfaceIdiom == .pad && traitCollection.horizontalSizeClass == .regular
        let frame = menuTab.frame(in: view) ?? .null
        topBarDot.isHidden = !topBar || menuTab.badgeValue == nil || frame.isNull || frame.isEmpty
        guard !topBarDot.isHidden else { return }
        topBarDot.center = CGPoint(x: frame.maxX - 10, y: frame.minY + 6)
        view.bringSubviewToFront(topBarDot)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// A path that stays keeps its tab, Navigator and page, and stays selected if it was; when the selected one is gone
    /// the first tab is selected. The ☰ tab stays last, with its page. The caller starts the selected tab
    /// (`startSelected`).
    /// ponytail: with ☰, at most four web tabs fit the iPhone before iOS's "Mehr" list, which doesn't show a
    /// Navigator's page. Handle more when the Depot gets a fifth top link (ADR 0008).
    func update(_ new: [DepotTab]) {
        let selected = selectedTab?.identifier
        // UIKit reports a selection while the tabs change: that must not start a tab before the router has routed.
        delegate = nil
        defer { delegate = self }
        depotTabs = new
        let menuTab = menuTab
        navigators = Dictionary(uniqueKeysWithValues: new.map { tab in
            (tab.path, navigators[tab.path] ?? Navigator(
                configuration: .init(name: tab.path, startLocation: tab.url(base: AppConfig.base)),
                delegate: navigatorDelegate))
        }).merging([Self.menuKey: navigators[Self.menuKey]!]) { a, _ in a }
        tabs = new.map { tab in
            let navigator = navigators[tab.path]!
            let item = tabs.first { $0.identifier == tab.path }
                ?? UITab(title: tab.title, image: UIImage(systemName: tab.symbol), identifier: tab.path) { _ in
                    navigator.rootViewController
                }
            item.title = tab.title
            return item
        } + [menuTab]
        selectedTab = tabs.first { $0.identifier == selected } ?? tabs.first
        view.setNeedsLayout()
    }

    /// The selected tab's identifier.
    var currentKey: String { selectedTab?.identifier ?? depotTabs[0].path }
    var activeNavigator: Navigator { navigators[currentKey]! }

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
        Set(depotTabs.map(\.path).filter { !(navigators[$0]?.rootViewController.viewControllers.isEmpty ?? true) })
    }

    /// Where `url` shows: its web tab, else ☰ (spec AB-17, AB-19, AM-1).
    func key(for url: URL) -> String {
        depotTabs.tab(for: url, base: AppConfig.base)?.path ?? Self.menuKey
    }

    func select(_ key: String) {
        selectedTab = tab(forIdentifier: key)
    }

    /// The ☰ tab goes back to its page; while it is selected, or before anything opened under it, a tap opens the list
    /// and the selection stays (spec AB-20).
    func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        guard tab == menuTab else { return true }
        if tab == selectedTab || navigators[Self.menuKey]!.rootViewController.viewControllers.isEmpty {
            openList()
            return false
        }
        return true
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelectTab selectedTab: UITab, previousTab: UITab?) {
        startSelected()
    }

    /// Starts the web tab `key` with its root URL if it has no page yet; a tab that a route or preload already gave a
    /// page keeps it. The ☰ tab never loads a page of its own.
    func start(_ key: String) {
        guard key != Self.menuKey, let navigator = navigators[key],
              navigator.rootViewController.viewControllers.isEmpty else { return }
        navigator.start()
    }

    /// Starts the selected web tab if it has no page yet; a tab that a route or preload already gave a page keeps it.
    func startSelected() {
        start(currentKey)
    }

    /// The orange dot on the ☰ tab (spec AB-18): a badge, orange through the tab bar's appearance; on iPad's top bar
    /// `topBarDot`.
    func showProblems(_ problems: Bool) {
        guard (menuTab.badgeValue != nil) != problems else { return }
        menuTab.badgeValue = problems ? "" : nil
        view.setNeedsLayout()
        menuTab.viewController?.tabBarItem.accessibilityLabel = problems
            ? String(localized: "menu.label.problems", defaultValue: "Menü, Probleme") : nil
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

/// The ☰ list (spec AB-17, AB-18): the Depot's menu items of the page on screen, that page ticked, the orange problem
/// dot on the item that carries it (Status), in a popover at the ☰ tab on both devices. Orange, never red: the Main
/// Operator needs cyan/orange.
@MainActor
final class MenuList: UITableViewController, UIPopoverPresentationControllerDelegate {
    private let items: [DepotMenu.Item]
    private let dot: (DepotMenu.Item) -> Bool
    private let pick: (URL) -> Void

    init(_ items: [DepotMenu.Item], dot: @escaping (DepotMenu.Item) -> Bool, at tab: UITab, pick: @escaping (URL) -> Void) {
        self.items = items
        self.dot = dot
        self.pick = pick
        super.init(style: .plain)
        modalPresentationStyle = .popover
        popoverPresentationController?.sourceItem = tab
        popoverPresentationController?.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.backgroundColor = .clear
        // iOS 26 blurs the rows at the popover's edges, as if there were more to scroll to.
        tableView.topEdgeEffect.isHidden = true
        tableView.bottomEdgeEffect.isHidden = true
    }

    /// As tall as its rows, whatever the text size and the popover's insets.
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let insets = tableView.adjustedContentInset
        let size = CGSize(width: 260, height: tableView.contentSize.height + insets.top + insets.bottom)
        if preferredContentSize != size { preferredContentSize = size }
    }

    /// A popover on the iPhone too, not a sheet.
    func adaptivePresentationStyle(for controller: UIPresentationController, traitCollection: UITraitCollection)
        -> UIModalPresentationStyle { .none }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { items.count }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let item = items[indexPath.row]
        let cell = UITableViewCell()
        cell.backgroundColor = .clear
        var content = cell.defaultContentConfiguration()
        content.text = item.title
        if dot(item) {
            let text = NSMutableAttributedString(string: "\(item.title)  ")
            text.append(NSAttributedString(string: "●", attributes: [.foregroundColor: UIColor.problemOrange]))
            content.attributedText = text
            cell.accessibilityLabel = String(localized: "menu.item.problems", defaultValue: "\(item.title), Probleme")
        }
        cell.contentConfiguration = content
        cell.accessoryType = item.active ? .checkmark : .none
        if item.active { cell.accessibilityTraits.insert(.selected) }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let url = items[indexPath.row].url
        dismiss(animated: true) { [pick] in pick(url) }
    }

    /// Posts the Depot's top navigation links (the tabs) and ☰ items to `depotMenu` after every Turbo render: `turbo:load` (a visit, also one the app
    /// starts) and `turbo:morph` (a same-page refresh, a Status submit). `textContent`, since the Depot hides `nav.main`
    /// in the app. A page without `nav.main` posts neither: the tabs stay, the list is the newest page's.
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
