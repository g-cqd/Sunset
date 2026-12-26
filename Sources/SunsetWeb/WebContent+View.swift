import AppKit
import SunsetPrivate
import SunsetRuntime
import SunsetShell
import WebKit

/// The page's view: made the first time the page is shown, with what Sunset sets on every page, and watched for what the page says of
/// itself (its title, address, progress).
extension WebContent {
    func makeWebView(configuration offered: WKWebViewConfiguration?) {
        let given = offered ?? configurationForExtensionPage()
        let configuration = given ?? WKWebViewConfiguration()
        if given == nil {
            // A private page's own; else its profile's; else the one there always was (the first profile's).
            configuration.websiteDataStore =
                settings.privacy.map(PrivateStores.store(for:)) ?? VariantStore.store(for: settings.profile)
        }
        // Through the app's proxy, if there is one. Its profile's proxy, else the app's.
        if let proxy = settings.proxy {
            proxy.apply(to: configuration.websiteDataStore)
        } else {
            WebProxy.applyCurrent(to: configuration.websiteDataStore)
        }
        configuration.applicationNameForUserAgent = settings.applicationName
        if given == nil {
            configuration.webExtensionController = ExtensionHosts.shared.host(for: settings.profile)?.controller
        }
        installWatches(on: configuration)
        SignInWatch.install(on: configuration, privately: isPrivate, profile: settings.profile)
        PasswordFill.install(on: configuration, for: self, privately: isPrivate)
        if !isPrivate { shareWrapper = ShareWrapper.install(on: configuration, for: self) }
        if settings.agentScripts { AgentScript.install(on: configuration) }
        setPreferences(configuration.preferences)
        configurePageFeatures(on: configuration)
        configuration.defaultWebpagePreferences = WebProtection.preferences(for: settings)
        if given == nil {
            let host = url?.host()
            configuration.mediaTypesRequiringUserActionForPlayback =
                permissions.answer(.autoplay, for: host) == .allow ? [] : .audio
        }
        let view = TestProcessPools.keep(SunsetWebView(frame: .zero, configuration: configuration))
        openAsExtensionTab(in: configuration.webExtensionController)
        // Ads and trackers blocked, unless paused for the site.
        ContentBlocker.shared.attach(view, host: url?.host(), blocks: settings.blocking, profile: settings.profile)
        view.customUserAgent = agent(for: url).userAgent
        view.isInspectable = settings.developer
        view.allowsBackForwardNavigationGestures = true
        view.allowsMagnification = true
        view.offersPrivateTab = !isPrivate
        view.onFocus = { [weak self] in self?.onFocusRequest() }
        wireMenu(view)
        view.onUserInput = { [weak self] in self?.lastUserInput = self?.runtime.uptime() }
        wireSearch(view)
        let coordinator = WebCoordinator(content: self)
        view.navigationDelegate = coordinator
        view.uiDelegate = coordinator
        self.coordinator = coordinator
        webView = view
        isUnloaded = false
        find.attach(view)
        applyZoom()
        applyPageScheme()
        observe(view)
        soundWatch = WebAudio.watchPlaying(view) { [weak self] playing in
            self?.playsSound = playing
            self?.reportMedia()
        }
        // A view WebKit made for a pop-up loads itself; one made here loads the page (an extension's included).
        // An extension's page whose extensions have not loaded waits for them, its history kept for the view made then.
        guard offered == nil, !waitsForExtensions() else { return }
        if let history = savedHistory {
            view.interactionState = history as NSData
            savedHistory = nil
        }
        if view.url == nil, let url { view.load(URLRequest(url: url)) }
    }

    /// What Sunset sets on every page's preferences, from its settings.
    private func configurePageFeatures(on configuration: WKWebViewConfiguration) {
        SafariParity.configure(configuration)
        configuration.writingToolsBehavior = .complete
        configuration.allowsInlinePredictions = true
        configuration.supportsAdaptiveImageGlyph = true
    }

    private func setPreferences(_ preferences: WKPreferences) {
        WebDeveloperExtras.set(settings.developer, on: preferences)
        WebPermissionHooks.enable(on: preferences)
        WebFrameRate.set(fullRate: settings.fullFrameRate, on: preferences)
        WebAttribution.turnOff(on: preferences)
        SafariParity.turnOn(on: preferences)
        if settings.mediaDevices { WebFeature.set("MediaDevicesEnabled", enabled: true, on: preferences) }
        preferences.shouldPrintBackgrounds = true
        // Pop-ups without a click reach Sunset, which decides by the site's answer; sound does not play on its own unless the site may.
        preferences.javaScriptCanOpenWindowsAutomatically = true
        // A video, or an element the page asks to, can fill the screen; and float in picture in picture.
        preferences.isElementFullscreenEnabled = true
        WebNowPlaying.allowPictureInPicture(settings.pictureInPicture, in: preferences)
    }

    func observe(_ view: WKWebView) {
        observations = [
            view.observe(\.title, options: [.new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.changed(title: view.title) }
            },
            view.observe(\.url, options: [.new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.changed(url: view.url) }
            },
            view.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.progress = view.isLoading ? view.estimatedProgress : nil }
            },
            view.observe(\.isLoading, options: [.new]) { [weak self] view, _ in
                MainActor.assumeIsolated {
                    self?.isLoading = view.isLoading
                    if let self, let tab = self.extensionTab {
                        view.configuration.webExtensionController?.didChangeTabProperties(.loading, for: tab)
                    }
                    if !view.isLoading {
                        self?.progress = nil
                        self?.refreshFavicon()
                        // Pictured once (another window shows its picture, its tab's card): pictured again as it is now.
                        if let self, self.picture != nil { self.takePicture(width: self.repictureWidth) }
                    }
                }
            },
            view.observe(\.canGoBack, options: [.initial, .new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.canGoBack = view.canGoBack }
            },
            view.observe(\.canGoForward, options: [.initial, .new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.canGoForward = view.canGoForward }
            },
            view.observe(\.cameraCaptureState, options: [.new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.captureChanged(view) }
            },
            view.observe(\.microphoneCaptureState, options: [.new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.captureChanged(view) }
            }, observePageColor(view), observeThemeColor(view)
        ]
    }

    func changed(title: String?) {
        guard let title else { return }
        if let address = webView?.url?.absoluteString { history?.retitle(address, title: title) }
        guard title != pageTitle else { return }
        pageTitle = title
        if let tab = extensionTab {
            webView?.configuration.webExtensionController?.didChangeTabProperties(.title, for: tab)
        }
        onChange()
        if playsSound || nowPlaying.page(mediaID) != nil { reportMedia() }
        // Pictured once: pictured again as it changes without loading (a chat's count), once a second at most.
        if picture != nil, !isLoading {
            let now = ProcessInfo.processInfo.systemUptime
            if lastTitlePicture.map({ now - $0 >= 1 || now < $0 }) ?? true {
                lastTitlePicture = now
                takePicture(width: repictureWidth)
            }
        }
    }

    /// The page's text changed and its title did not (`TextWatch`): pictured once, it is pictured again, as for a new title,
    /// at most every two seconds.
    func textChanged(at now: Double) {
        guard picture != nil, !isLoading else { return }
        if let last = lastTextPicture, now >= last, now - last < Double(TextWatch.interval) / 1000 { return }
        lastTextPicture = now
        takePicture(width: repictureWidth)
    }

    func changed(url new: URL?) {
        guard let new, new != url else { return }
        let otherSite = new.host() != url?.host()
        url = new
        if let tab = extensionTab {
            webView?.configuration.webExtensionController?.didChangeTabProperties(.URL, for: tab)
        }
        if otherSite { siteChanged() }
        onChange()
    }

    /// Wires page-level context menu actions (Back, Forward, Copy Page Address, Print Page) onto `view`.
    private func wireMenu(_ view: SunsetWebView) {
        view.pageNavState = { [weak self] in
            (
                canGoBack: self?.canGoBack ?? false,
                canGoForward: self?.canGoForward ?? false,
                hasURL: self?.url != nil || self?.webView?.url != nil
            )
        }
        view.onNavigateBack = { [weak self] in self?.webView?.goBack() }
        view.canBackOut = { [weak self] in self?.tabRequest(.canBackOut) ?? false }
        view.onBackOut = { [weak self] in _ = self?.tabRequest(.backOut) }
        view.onBackOutProgress = { [weak self] progress in _ = self?.tabRequest(.backOutProgress(progress)) }
        view.onNavigateForward = { [weak self] in self?.webView?.goForward() }
        view.onCopyPageAddress = { [weak self] in if let self { Feedback.give(copyAddress()) } }
        view.onPrintPage = { [weak self] in self?.printPage() }
    }

    /// The text menu's Search the Web: Sunset's engine, the page's selection, a page the page opened.
    private func wireSearch(_ view: SunsetWebView) {
        view.runtime = runtime
        view.searchEngine = { [weak self] in self?.settings.engine }
        view.onSearch = { [weak self] address in
            guard let self else { return }
            onOpen(WebContent(url: address, settings: settings), .opened)
        }
        view.searchWords = { [weak view] in
            try? await view?.evaluateJavaScript("String(getSelection())") as? String
        }
    }

    /// Its profile's extensions see it as a tab (a private page only those allowed there: each context's own access to
    /// private data).
    private func openAsExtensionTab(in controller: WKWebExtensionController?) {
        guard let controller else { return }
        let tab = ExtensionTab(self)
        extensionTab = tab
        controller.didOpenTab(tab)
    }

    /// What reads the page for Sunset: the link under the pointer, its notifications, its icon, its text.
    private func installWatches(on configuration: WKWebViewConfiguration) {
        LinkHover.install(on: configuration, for: self)
        WebNotifications.install(on: configuration, for: self)
        IconWatch.install(on: configuration, for: self)
        VideoFrameWatch.install(on: configuration, for: self)
        TextWatch.install(on: configuration, for: self)
        if !isPrivate { StoreInstallButton.install(on: configuration, for: self) }
    }
}
