import AppKit
import os
import SwiftUI
import WebKit

/// Netflix-first mini browser: a slim toolbar and one web view per tab. Its tabs are shown in the
/// editor area's tab strip; background tabs stay alive (and keep playing) while out of the view hierarchy.
final class BrowserPaneViewController: NSViewController, NSMenuItemValidation {
    let session: ProjectSession
    private(set) var tabs: [BrowserTab] = []
    private(set) var selectedID: UUID?

    private let toolbarModel = BrowserToolbarModel()
    /// Tabs were added, removed, retitled or started/stopped loading.
    var onTabsChange: () -> Void = {}
    /// A tab became the selected one (by click, by a link opening a new tab, or by Run).
    var onSelect: (UUID) -> Void = { _ in }
    private let container = ThemedLayerView(fill: Theme.NS.background)
    /// The selected tab's alert, confirm, prompt or permission request, drawn over its page.
    private let dialogHost = NSHostingView(rootView: WebDialogView(dialog: nil))
    private var shownDialogID: UUID?
    private var hasRestored = false
    private let downloads: BrowserDownloads

    var selectedTab: BrowserTab? { tabs.first { $0.id == selectedID } }
    /// The web view of the selected tab, for focus and the responder chain.
    var webView: WKWebView? { selectedTab?.webView }

    /// `downloadsFolder` is for tests; files go to ~/Downloads.
    init(session: ProjectSession, downloadsFolder: URL? = nil) {
        self.session = session
        downloads = downloadsFolder.map { BrowserDownloads(folder: $0) } ?? BrowserDownloads()
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func loadView() {
        let root = NSView()
        root.wantsLayer = true

        let toolbarActions = BrowserToolbarActions(
            back: { [weak self] in self?.selectedTab?.goBack() },
            forward: { [weak self] in self?.selectedTab?.goForward() },
            reloadOrStop: { [weak self] in self?.reloadOrStop() },
            home: { [weak self] in self?.load(WebViewFactory.homeURL) },
            navigate: { [weak self] text in self?.navigate(to: text) },
            focusWebView: { [weak self] in self?.focusWebView() }
        )
        let toolbar = NSHostingView(rootView: BrowserToolbar(model: toolbarModel, actions: toolbarActions))
        toolbar.sizingOptions = []
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        container.translatesAutoresizingMaskIntoConstraints = false

        dialogHost.sizingOptions = []
        dialogHost.translatesAutoresizingMaskIntoConstraints = false
        dialogHost.isHidden = true

        root.addSubview(toolbar)
        root.addSubview(container)
        root.addSubview(dialogHost)
        NSLayoutConstraint.activate([
            toolbar.topAnchor.constraint(equalTo: root.topAnchor),
            toolbar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: 40),
            container.topAnchor.constraint(equalTo: toolbar.bottomAnchor),
            container.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            container.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            dialogHost.topAnchor.constraint(equalTo: container.topAnchor),
            dialogHost.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            dialogHost.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            dialogHost.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        view = root
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        downloads.onFinish = { [weak self] name, file in self?.downloadFinished(name: name, file: file) }
        restoreTabs()
        startSleepingIdleTabs()
    }

    // MARK: - Tabs

    @discardableResult
    func openTab(url: URL?, select shouldSelect: Bool = true, asleep: Bool = false) -> BrowserTab {
        if session.state.browserClosed == true { session.update { $0.browserClosed = false } }
        let tab = BrowserTab(asleepAt: asleep ? url : nil)
        wire(tab)
        tabs.append(tab)
        observe(tab)
        if !tab.isAsleep {
            if let url { tab.load(url) } else { tab.loadStartPage() }
        }
        if shouldSelect { select(tab.id) } else { syncStrip() }
        persistTabs()
        return tab
    }

    private func wire(_ tab: BrowserTab) {
        tab.navigationDelegate = self
        tab.ui.openWindow = { [weak self] configuration, _ in self?.openWindow(with: configuration) }
        tab.ui.closeWindow = { [weak self, weak tab] in
            guard let self, let tab else { return }
            close(tab.id)
        }
    }

    /// A page opened a window (window.open, a target=_blank link): it becomes a new tab, selected,
    /// still connected to the page that opened it, as sign-in popups need.
    private func openWindow(with configuration: WKWebViewConfiguration) -> WKWebView {
        if session.state.browserClosed == true { session.update { $0.browserClosed = false } }
        let tab = BrowserTab(openedWith: configuration)
        wire(tab)
        tabs.append(tab)
        observe(tab)
        select(tab.id)
        persistTabs()
        return tab.webView
    }

    func select(_ id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }) else { return }
        selectedTab?.markUsed()
        selectedID = id
        for subview in container.subviews where subview !== tab.webView {
            subview.removeFromSuperview()
        }
        if tab.webView.superview == nil {
            tab.webView.frame = container.bounds
            tab.webView.autoresizingMask = [.width, .height]
            container.addSubview(tab.webView)
        }
        syncStrip()
        syncToolbar()
        syncDialog()
        persistTabs()
        onSelect(id)
    }

    func close(_ id: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        let tab = tabs.remove(at: index)
        tab.tearDown()
        if tabs.isEmpty {
            // Closing the last tab closes the browser; the activity bar brings it back.
            selectedID = nil
            session.update { $0.browserClosed = true }
            syncStrip()
            syncDialog()
            persistTabs()
            return
        }
        if selectedID == id {
            select(tabs[min(index, tabs.count - 1)].id)
        } else {
            syncStrip()
            persistTabs()
        }
    }

    func tab(withID id: UUID?) -> BrowserTab? {
        guard let id else { return selectedTab }
        return tabs.first { $0.id == id }
    }

    private func restoreTabs() {
        guard !hasRestored else { return }
        hasRestored = true
        let urls = session.state.browserTabURLs.compactMap(URL.init(string:))
        if urls.isEmpty {
            if session.state.browserClosed != true { openTab(url: nil) }
        } else {
            // Read first: opening a tab saves the list, and the selection with it.
            let selected = session.state.browserSelectedTab
            for url in urls { openTab(url: url, select: false, asleep: true) }
            let index = min(max(selected, 0), tabs.count - 1)
            select(tabs[index].id)
        }
    }

    /// Runs for as long as the pane exists. Whatever the selected tab is doing, it's in view.
    private func startSleepingIdleTabs() {
        Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                self?.sleepIdleTabs()
            }
        }
    }

    func sleepIdleTabs(at now: Date = .now) {
        for tab in tabs where tab.id != selectedID && tab.canSleep(at: now) {
            tab.sleep()
        }
    }

    private func persistTabs() {
        guard hasRestored else { return }
        let urls = tabs.map { $0.url?.absoluteString ?? "" }.filter { $0.hasPrefix("http") }
        let index = selectedID.flatMap { id in tabs.firstIndex { $0.id == id } } ?? 0
        session.update {
            $0.browserTabURLs = urls
            $0.browserSelectedTab = index
        }
    }

    private func syncStrip() {
        onTabsChange()
    }

    private func syncToolbar() {
        guard let tab = selectedTab else { return }
        // The new-tab page leaves the address bar empty, ready to type into.
        let isBlank = tab.url.map { $0.scheme == "about" || NewTabPage.isNewTab($0) } ?? true
        toolbarModel.tabID = tab.id
        toolbarModel.urlText = isBlank ? "" : tab.url?.absoluteString ?? ""
        toolbarModel.address = isBlank ? "" : tab.url.map(BrowserTab.address) ?? ""
        toolbarModel.canGoBack = tab.canGoBack
        toolbarModel.canGoForward = tab.canGoForward
        toolbarModel.isLoading = tab.isLoading
        toolbarModel.isSecure = tab.isSecure
    }

    /// Re-syncs the tab strip and, for the selected tab, the address bar whenever this tab's title,
    /// address or loading state changes. One chain per tab, so tabs opened later are tracked too.
    private func observe(_ tab: BrowserTab) {
        withObservationTracking {
            _ = tab.title
            _ = tab.url
            _ = tab.isLoading
            _ = tab.canGoBack
            _ = tab.canGoForward
            _ = tab.isSecure
            _ = tab.isAsleep
            _ = tab.ui.current
        } onChange: { [weak self, weak tab] in
            Task { @MainActor in self?.tabDidChange(tab) }
        }
    }

    private func tabDidChange(_ tab: BrowserTab?) {
        guard let tab, tabs.contains(where: { $0 === tab }) else { return }
        syncStrip()
        if tab.id == selectedID {
            syncToolbar()
            syncDialog()
        }
        persistTabs()
        observe(tab)
    }

    /// Shows the selected tab's waiting dialog over its page, or takes it away. A background tab's
    /// dialog waits until the tab is shown; the page stays paused meanwhile.
    private func syncDialog() {
        guard isViewLoaded else { return }
        let dialog = selectedTab?.ui.current
        guard dialog?.id != shownDialogID else { return }
        let responder = view.window?.firstResponder
        // Only take the keyboard from the browser itself, never from the terminal beside it.
        let browserHasFocus = responder === view.window || (responder as? NSView)?.isDescendant(of: view) == true
        let dialogHadFocus = shownDialogID != nil && (responder as? NSView)?.isDescendant(of: dialogHost) == true
        shownDialogID = dialog?.id
        dialogHost.rootView = WebDialogView(dialog: dialog, takesFocus: browserHasFocus)
        dialogHost.isHidden = dialog == nil
        if dialog == nil, dialogHadFocus { focusWebView() }
    }

    // MARK: - Navigation

    func load(_ url: URL, in tab: BrowserTab? = nil) {
        (tab ?? selectedTab)?.load(url)
    }

    private func navigate(to text: String) {
        guard let url = WebViewFactory.url(forInput: text) else { return }
        load(url)
    }

    private func reloadOrStop() {
        guard let webView else { return }
        if webView.isLoading { webView.stopLoading() } else { selectedTab?.reload() }
    }

    func focusWebView() {
        guard let webView else { return }
        view.window?.makeFirstResponder(webView)
    }

    // MARK: - Menu actions (responder chain; same selectors as the terminal pane)

    @objc func newTab(_ sender: Any?) {
        openTab(url: nil)
        toolbarModel.focusRequest += 1
    }

    @objc func closeTab(_ sender: Any?) {
        guard let selectedID else { return }
        close(selectedID)
    }

    @objc func nextTab(_ sender: Any?) {
        guard tabs.count > 1, let index = tabs.firstIndex(where: { $0.id == selectedID }) else { return }
        select(tabs[(index + 1) % tabs.count].id)
    }

    @objc func previousTab(_ sender: Any?) {
        guard tabs.count > 1, let index = tabs.firstIndex(where: { $0.id == selectedID }) else { return }
        select(tabs[(index - 1 + tabs.count) % tabs.count].id)
    }

    @objc func openLocation(_ sender: Any?) {
        toolbarModel.focusRequest += 1
    }

    @objc func reloadPage(_ sender: Any?) { selectedTab?.reload() }
    @objc func hardReloadPage(_ sender: Any?) { selectedTab?.reload(bypassingCache: true) }
    @objc func zoomInPage(_ sender: Any?) { selectedTab?.zoom(by: 1) }
    @objc func zoomOutPage(_ sender: Any?) { selectedTab?.zoom(by: -1) }
    @objc func actualSizePage(_ sender: Any?) { selectedTab?.zoom(by: 0) }

    @objc func openInDefaultBrowser(_ sender: Any?) {
        guard let url = selectedTab?.failedURL ?? selectedTab?.url, url.scheme?.hasPrefix("http") == true else { return }
        NSWorkspace.shared.open(url)
    }

    /// Cookies, cache, storage and service workers of the selected tab's site, then a fresh load:
    /// for a dev server stuck on an old service worker or stale storage. Signs you out of that site.
    @objc func clearSiteData(_ sender: Any?) {
        guard let tab = selectedTab, let host = tab.url?.host() else { return }
        Task {
            let store = WKWebsiteDataStore.default()
            let types = WKWebsiteDataStore.allWebsiteDataTypes()
            let records = await store.dataRecords(ofTypes: types).filter { Self.record($0.displayName, matches: host) }
            await store.removeData(ofTypes: types, for: records)
            tab.log(.info, String(localized: "Cleared this site's cookies, cache, storage and service workers."))
            tab.reload(bypassingCache: true)
            toast(String(localized: "Cleared data for \(host)"), String(localized: "You're signed out of this site."))
        }
    }

    /// WebKit names a site's data by its registrable domain ("google.com" holds www.google.com's).
    nonisolated static func record(_ name: String, matches host: String) -> Bool {
        let host = host.lowercased(), name = name.lowercased()
        return host == name || host.hasSuffix("." + name)
    }

    private func downloadFinished(name: String, file: URL?) {
        if let file {
            toast(String(localized: "Downloaded \(name)"), String(localized: "Click to show it in Finder.")) {
                NSWorkspace.shared.activateFileViewerSelecting([file])
            }
        } else {
            toast(String(localized: "Couldn't download \(name)"), nil)
        }
    }

    private func toast(_ title: String, _ message: String?, action: (() -> Void)? = nil) {
        (view.window?.windowController as? MainWindowController)?.toast.show(title: title, message: message, action: action)
    }
    @objc func goBack(_ sender: Any?) { selectedTab?.goBack() }
    @objc func goForward(_ sender: Any?) { selectedTab?.goForward() }
    @objc func goHome(_ sender: Any?) { load(WebViewFactory.homeURL) }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(goBack(_:)): return webView?.canGoBack ?? false
        case #selector(goForward(_:)): return webView?.canGoForward ?? false
        case #selector(nextTab(_:)), #selector(previousTab(_:)): return tabs.count > 1
        case #selector(zoomInPage(_:)): return (selectedTab?.zoom ?? 1) < BrowserTab.zoomLevels.last!
        case #selector(zoomOutPage(_:)): return (selectedTab?.zoom ?? 1) > BrowserTab.zoomLevels.first!
        case #selector(actualSizePage(_:)): return selectedTab != nil && selectedTab?.zoom != 1
        case #selector(clearSiteData(_:)): return selectedTab?.url?.host() != nil
        case #selector(openInDefaultBrowser(_:)): return (selectedTab?.failedURL ?? selectedTab?.url)?.scheme?.hasPrefix("http") == true
        default: return true
        }
    }

    func prepareForTermination() {
        persistTabs()
    }
}

extension BrowserPaneViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        // A download link (<a download>, or one the page marked so) saves the file instead.
        if navigationAction.shouldPerformDownload { return .download }
        guard let url = navigationAction.request.url, let scheme = url.scheme else { return .allow }
        // Vibex serves its own new-tab page; only other schemes (mailto:, apps) go to macOS.
        if ["http", "https", "about", "blob", "data", NewTabPage.scheme].contains(scheme) {
            // Leaving the page: whatever it is still asking is answered "Cancel".
            if navigationAction.targetFrame?.isMainFrame == true { tab(for: webView)?.ui.cancelAll() }
            return .allow
        }
        // Hand app links to macOS only when the user clicked one, so a page can't pop up dialogs on its own.
        if navigationAction.navigationType == .linkActivated { NSWorkspace.shared.open(url) }
        return .cancel
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        guard let tab = tab(for: webView) else { return }
        tab.ui.pageDidChange()
        tab.didCommit(navigation)
    }

    /// What WebKit can't show (an archive, an attachment) is saved, not dropped.
    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        if !navigationResponse.canShowMIMEType { return .download }
        let disposition = (navigationResponse.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        if disposition.lowercased().hasPrefix("attachment") { return .download }
        return .allow
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        downloads.track(download)
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        downloads.track(download)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard let tab = tab(for: webView) else { return }
        tab.webProcessDidTerminate(inView: tab.id == selectedID)
    }

    /// The page never arrived (server down, bad host, TLS): say so, instead of a blank or stale view.
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        guard !BrowserErrorPage.isIgnorable(error), let tab = tab(for: webView) else { return }
        let nsError = error as NSError
        let url = (nsError.userInfo[NSURLErrorFailingURLErrorKey] as? URL) ?? webView.url ?? tab.url
        Log.browser.error("load failed: \(error.localizedDescription, privacy: .public)")
        guard let url, url.scheme?.hasPrefix("http") == true else { return }
        tab.log(.error, "\(url.absoluteString): \(error.localizedDescription)")
        tab.showError(BrowserErrorPage.content(for: error, url: url), for: url)
    }

    private func tab(for webView: WKWebView) -> BrowserTab? {
        tabs.first { $0.owns(webView) }
    }

    /// Failed after the page committed: what arrived stays on screen; the console says what broke.
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        guard !BrowserErrorPage.isIgnorable(error) else { return }
        Log.browser.error("navigation failed: \(error.localizedDescription, privacy: .public)")
        tab(for: webView)?.log(.error, error.localizedDescription)
    }
}
