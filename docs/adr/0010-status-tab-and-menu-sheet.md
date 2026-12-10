# Status is the last tab; the other ☰ pages open in the Menü-Sheet

With ADR 0008 the last tab was ☰: a tap opened the list, and every page that is no web tab's own showed under it. On 2026-12-09 the Main Operator asked for a Status tab in its place, with the other ☰ items behind a menu at the top right of Status, opening in a modal. They answered the twelve questions on 2026-12-10 ("Yes to all"). This supersedes ADR 0008 except its reason for our own tab bar controller (which changes, below) and the limit of four web tabs; it changes ADR 0006's "Where a page opens" again and ADR 0009's "The ☰ tab … is never preloaded".

- **The Status tab.** After the tabs read from `nav.main > a` comes Status (`/status`, „Status“, symbol `checklist`), fixed in the app, always last, never part of the stored list. It is a web tab like the others: its own Navigator, its own page only, preloaded after the others (ADR 0009). If the Depot ever puts `/status` into `nav.main > a`, that link folds into the fixed tab, so Status never shows twice.
- **The Menü.** On every page of the Status tab, a ☰ button at the top right (VoiceOver „Menü“) opens a native iOS menu (`UIMenu`) of the Depot's ☰ items, read from the page as before (ADR 0006), the tabs' pages left out (so Status too). No tick and no dot: the page on screen is Status, and the dot is on the tab. The items come from the Status page, else the newest menu any page reported; before any, the button is there with no items.
- **The Menü-Sheet.** Picking an item opens its page in a sheet over the current tab (`.pageSheet`, large, on both devices; UIKit sizes it on iPad). It has its own Navigator (the former ☰ one), presented by the tab bar controller. A ✕ at the top right (the system's close item) or a swipe down closes it; no pull to refresh inside it, since it fights the swipe (as in the Exit Order sheet, `path-configuration.md`). The next pick loads the picked page, whatever the sheet showed before.
- **One rule for where a page opens.** A page whose path is a tab's (Status included, any query) shows in that tab; every other Depot page shows in the Menü-Sheet over the current tab: Menü items, links in a page (a share in Portfolio), the „Analysten“ App-Mitteilung and the page after the Access login (over the first tab). Inside the sheet a link replaces its page, no back button (Depot ADR 0008); a link to a tab's page closes the sheet and switches tab (AB-19's same-page and `#ISIN` rule unchanged). An App-Mitteilung to a sheet page while the sheet is up replaces its page (AM-6: the same page reloads in place); to a tab's page it closes the sheet.
- **The problem dot** is on the Status tab: a badge on the iPhone with the VoiceOver label „Status, Probleme“, the dot view at the tab's corner on iPad's top bar (which still ignores that label, ADR 0008).
- **Not Hotwire's modal.** Each Navigator has one modal stack (`modalSession`): a page routed modally from a tab would share it with an Exit Order sheet, which would then open inside the Menü-Sheet, and its „Fertig“ (a refresh) would close both. With its own Navigator, the sheet's modal stack is its own, so an Exit Order opened from a sheet page stacks over it.
- **Our own `UITabBarController`, still**, but only for tab-list rebuilds that keep each tab's Navigator (ADR 0007); the ☰ tap that needed `shouldSelectTab` is gone. Hotwire's `HotwireTabBarController` fixes its tabs at creation.

Sheets and the Menü-Sheet (UIKit shows one presented controller per presenter; whatever is presented goes on top of the topmost one):
- **Basic Auth sheet:** presented on the top controller, so over the Menü-Sheet when that is up; routes are held until it is answered (AB-21).
- **Access login:** replaces the window's root; the Menü-Sheet goes with the tab bar.
- **Exit Order sheet:** opens from Portfolio only today, never while the Menü-Sheet is up; from a sheet page it would stack over it. „Zu Status“ closes it (and anything under it) and selects the Status tab.
- **Safari sheet, PDF/CSV preview:** presented on the top controller, over the Menü-Sheet; closing them returns to it.
- **The Menü itself** is a `UIMenu`, not a presented controller; a route closes it.
- **An App-Mitteilung** closes anything over the Menü-Sheet (Safari, preview, Exit Order), then replaces the sheet's page, or closes the sheet too when its target is a tab's page.

Rejected:
- **Keeping ☰ as a tab next to Status:** the Main Operator asked for Status in its place.
- **The Menü as a popover list (`MenuList`)**: it was needed for the dot on Status; with Status the tab, the native menu is less code and the system's look.
- **A sheet page pushed with a back button:** Depot ADR 0008 replaces every visit.
- **Each tab's Hotwire modal:** above.
