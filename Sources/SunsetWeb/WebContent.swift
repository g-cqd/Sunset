package import Foundation
package import Observation
package import SunsetPane
import SunsetPrivate
package import SunsetRuntime
package import SunsetShell
package import SwiftUI
package import WebKit

/// A web page as the content of a pane: the system's WebKit, named as Safari; made the first time it is shown; the default persistent store; brought
/// back with its address, history and scroll. Pages it opens (a link asking for a new tab, the link menu) are handed to `onOpen`, which places them.
@MainActor @Observable
package final class WebContent: PaneContent, PaneViewMaking {
    /// Where its tasks run, the clock it waits on, the time it reads; `.live` unless a test sets another.
    @ObservationIgnored package var runtime = Runtime.live

    package static let kind = PaneDescriptor.webKind

    package internal(set) var url: URL?
    package internal(set) var pageTitle = ""
    package internal(set) var progress: Double?
    package var failure: WebFailure?
    package internal(set) var canGoBack = false
    package internal(set) var canGoForward = false
    package internal(set) var isLoading = false
    /// The page asks for its address to be typed (a new empty page): the address field of the window takes the keyboard and clears this.
    package var wantsAddress = false
    @ObservationIgnored var forcing = false  // Its process ended on purpose (a force reload): not a crash to show.
    /// The site's settings are open beside its address field (its lock, or the field's menu).
    package var showsSiteSettings = false
    package internal(set) var permissionRequest: PermissionRequest?  // Waiting under the address.
    /// What the page captures now: the camera or microphone, the screen (shown as a dot on its tab and in its address field).
    package internal(set) var capture: PageCapture?
    package internal(set) var devices = PaneCapture()  // The microphone and the camera, each live or muted.
    package let find = PageFind()  // Find in the page (Cmd-F).
    package internal(set) var zoom = 1.0  // 1 for 100% (Cmd-+, Cmd--, Cmd-0; `WebContent+Zoom`).
    /// The site's icon, once fetched (`WebContent+Favicon`).
    package internal(set) var favicon: NSImage? {
        didSet {
            if favicon !== oldValue {
                iconColor = favicon.flatMap(Self.colour)
                faviconPicture = favicon?.panePicture
            }
        }
    }
    /// The icon as the tab's picture, made once for each icon (`glyph` is read at every drawing).
    @ObservationIgnored var faviconPicture: PanePicture?
    package internal(set) var pageBackground: NSColor?
    /// The colours the site declares (`<meta name="theme-color">`) and its icon has, as sRGB bytes.
    package internal(set) var themeColor: [UInt8]?
    package internal(set) var iconColor: [UInt8]?
    /// The frame where a video last started playing (`VideoFrameWatch`), for picture in picture.
    @ObservationIgnored var videoFrame: WKFrameInfo?
    /// The dialog the page asked for, waiting for its answer (`WebContent+Dialogs`).
    package internal(set) var dialog: PageDialog?
    /// Sharing: a tab asked for (the sheet shows it), the tab shared into this page, the calls it is shared into.
    package internal(set) var shareRequest: ShareRequest?
    package internal(set) var share: ShareSession?
    package internal(set) var reloadedAs: OtherProfile?  // Reload as, and its Space's:
    @ObservationIgnored var homeProfile: OtherProfile?
    @ObservationIgnored var shareWrapper: ShareWrapper?
    @ObservationIgnored var dialogPolicy = PageDialogPolicy()
    /// A server's question for a name and a password, waiting (`CredentialRequest`).
    package internal(set) var credentialRequest: CredentialRequest?
    /// The page plays sound; it is muted.
    package internal(set) var playsSound = false
    package internal(set) var isMuted = false
    @ObservationIgnored var soundWatch: NSObject?
    /// Its Now Playing card's identity, and where it reports what plays (roadmap 0114).
    @ObservationIgnored package let mediaID = UUID()
    @ObservationIgnored package var nowPlaying = NowPlaying.shared
    /// Where this page's sign-in fields are told, instead of the app's (`PasswordFill`): a test's.
    @ObservationIgnored package weak var passwordFillHost: (any PasswordFillHost)?
    /// The frame of the sign-in, card or contact field that last took the keyboard: where a fill runs (`PasswordFill`).
    @ObservationIgnored var fillFrame: WKFrameInfo?
    /// The frame of the sign-in form last shown: where a fill on load runs.
    @ObservationIgnored var formFrame: WKFrameInfo?
    /// The address of the link under the pointer (`LinkStatus`).
    package internal(set) var hoveredLink: String?
    /// The page, once it has been shown.
    @ObservationIgnored package internal(set) var webView: WKWebView?
    /// The extension whose page the view was made for (its base URL's host), nil for a web page's view
    /// (`WebContent+ExtensionPages`).
    @ObservationIgnored var extensionPageHost: String?
    /// The page's last snapshot (`takePicture`).
    package internal(set) var picture: CGImage?
    /// When a title change last asked for a picture (seconds of uptime).
    @ObservationIgnored var lastTitlePicture: Double?
    /// When the page was last pictured again for a change of its text.
    @ObservationIgnored var lastTextPicture: Double?
    /// When `picture` was taken (uptime).
    @ObservationIgnored var pictureTaken: Duration?
    /// A snapshot was asked for and has not arrived.
    @ObservationIgnored package internal(set) var takingPicture = false
    /// Its picture is its whole width (another window shows it), not a preview's: pictured again at that width.
    @ObservationIgnored var pictureIsFull = false
    /// When the person last clicked or typed in its view, as the system says (`SunsetWebView`).
    @ObservationIgnored package var lastUserInput: Duration?
    /// How long after a click or a key the page may ask for what needs one (a notification, sharing the screen), as
    /// browsers' transient activation.
    static let userInputLasts = Duration.seconds(5)
    /// How wide a preview card's picture is, in points: the card is 280; twice that is sharp on any screen.
    static let previewPictureWidth = 560.0

    /// It was on screen at the last `setState`.
    @ObservationIgnored var shown = false
    /// Its video floats because Sunset floated it as the page was left (`web.autoPictureInPicture`).
    @ObservationIgnored var floatedBySunset = false
    /// Since when it is not on screen, once it was made (S-f): what decides when it is unloaded.
    @ObservationIgnored package internal(set) var hiddenSince: Date?
    /// Its view was let go of to free memory (S-f): it is made again, where it was, when it is shown. Its icon is dimmed.
    package internal(set) var isUnloaded = false
    /// A page keeps its address and its place in its history when it is unloaded: it is not stopped.
    package var unloadsInPlace: Bool {
        true
    }

    package var onExit: () -> Void = {}
    package var onFocusRequest: () -> Void = {}
    /// Where the sites' icons are kept: the app's; a test gives its own.
    @ObservationIgnored package var icons = FaviconStore.shared
    /// When the page last changed its icon (seconds of uptime): followed once a second at most.
    @ObservationIgnored var lastIconChange: Double?
    /// A notification the page may show, to post.
    @ObservationIgnored package var onNotify: (WebNotification) -> Void = { _ in }
    /// The page took a notification of its own away (`close()`).
    @ObservationIgnored package var onNotificationClose: (Int) -> Void = { _ in }
    /// When it last showed one (seconds of uptime): one a second at most.
    @ObservationIgnored var lastNotification: Double?
    /// Sites allowed to notify once, for this page's life (Allow Once).
    @ObservationIgnored var notificationHosts: Set<String> = []
    /// A notification question of this page is shown: another asked meanwhile is answered at once.
    @ObservationIgnored var notificationAsking = false
    @ObservationIgnored let notificationClicks = NotificationClicks()
    /// A page this one opened, and where it goes.
    @ObservationIgnored package var onOpen: (WebContent, WebPlacement) -> Void = { _, _ in }
    /// The Space it is in, and the Spaces a site can be sent to: the app's; none in a test or a private window.
    @ObservationIgnored package var currentSpace: () -> UUID? = { nil }
    @ObservationIgnored package var spaceChoices: () -> [(id: UUID, name: String)] = { [] }
    /// Opens `url` in the Space `id`, as the site's rule says.
    @ObservationIgnored package var openInSpace: (URL, UUID) -> Void = { _, _ in }
    /// A swipe back with nothing to go back to: whether it closes the tab for its opener's (`only`), else doing it.
    @ObservationIgnored package var backOut: (_ only: Bool) -> Bool = { _ in false }
    /// The history visits are written to; nil keeps none (tests, and private pages).
    @ObservationIgnored package var history: HistoryStore?
    /// The profile its visits are noted in (its id); the app sets it.
    @ObservationIgnored package var historyProfile: () -> String? = { nil }
    /// Something the session file holds changed (the address, the title).
    @ObservationIgnored package var onChange: () -> Void = {}

    /// Followed when the configuration changes (`TerminalScene`); the engine, suggestions and http fallback apply at once.
    @ObservationIgnored package var settings: WebSettings
    /// The browser each site is shown: the app's rules; a test gives its own.
    @ObservationIgnored package var agents = SiteAgents.shared
    @ObservationIgnored var savedHistory: Data?
    @ObservationIgnored var observations: [NSKeyValueObservation] = []
    @ObservationIgnored var coordinator: WebCoordinator?
    /// Hosts whose untrusted certificate the person chose to accept, for this page (Visit Anyway).
    /// The certificates Visit Anyway trusted on this page, each the one shown (`CertificateExceptions`).
    @ObservationIgnored var acceptedCertificates = CertificateExceptions()
    /// Hosts the person chose to load over http on this page, HTTPS having failed ("ask", `web.httpsUpgrade`).
    @ObservationIgnored var httpHosts: Set<String> = []
    /// The size the page that opened it asked for, as a pop-up (`window.open` with a width): its window's.
    @ObservationIgnored package var popupSize: CGSize?
    /// It, as its profile's extensions see a tab.
    @ObservationIgnored package internal(set) var extensionTab: ExtensionTab?
    /// A private page's answers, in memory for its life.
    @ObservationIgnored var ownPermissions: SitePermissions?
    /// The host last typed without a scheme while the http setting is on: if https fails for it, http is tried (`WebCoordinator`).
    @ObservationIgnored var fallbackHost: String?
    /// What the person last asked this page for: loaded again when its site is shown another browser.
    @ObservationIgnored var asked = AskedAddress()

    /// A page to open at `url` (nil: an empty page that asks for an address), with what brings its history back.
    package init(url: URL?, title: String = "", history: Data? = nil, settings: WebSettings) {
        self.url = url
        pageTitle = title
        savedHistory = history
        self.settings = settings
    }

    /// A page WebKit asks for (a link opening a new tab): it must be made at once with WebKit's own configuration, which ties it to its opener.
    init(configuration: WKWebViewConfiguration, settings: WebSettings) {
        self.settings = settings
        makeWebView(configuration: configuration)
    }

    /// A saved page: its address, its title, its history (base64).
    package convenience init(descriptor: PaneDescriptor, settings: WebSettings) {
        let history = descriptor.state["history"].flatMap { Data(base64Encoded: $0) }
        self.init(
            url: descriptor.state["url"].flatMap(URL.init(string:)),
            title: descriptor.state["title"] ?? "",
            history: history,
            settings: settings
        )
        zoom = descriptor.state["zoom"].flatMap(Double.init) ?? 1
        if let other = Self.savedProfile(descriptor.state["as"]) { takeProfile(other.id) }
        // Not loaded until it is shown or pointed at.
        isUnloaded = url != nil
    }

    // MARK: PaneContent

    package var descriptor: PaneDescriptor {
        var state: [String: String] = [:]
        if let url { state["url"] = url.absoluteString }
        if !pageTitle.isEmpty { state["title"] = pageTitle }
        if settings.zoomScope == .page, abs(zoom - 1) > 0.001 { state["zoom"] = String(zoom) }
        if isPrivate { state["private"] = "1" }
        if let reloadedAs { state["as"] = reloadedAs.id?.uuidString ?? "first" }
        if let history = (webView?.interactionState as? Data) ?? savedHistory {
            state["history"] = history.base64EncodedString()
        }
        return PaneDescriptor(kind: Self.kind, state: state)
    }

    package func setState(focused: Bool, visible: Bool) {
        if visible, webView == nil { makeWebView(configuration: nil) }
        if visible { isUnloaded = false }
        // Hidden: its last picture is taken while it is still drawn, for its tab's preview.
        if !visible, shown {
            // Hidden: a picture for its preview card, small (audit PERF-02/MEM-01).
            pictureIsFull = false
            takePicture(width: Self.previewPictureWidth)
        }
        if visible { hiddenSince = nil } else if hiddenSince == nil, webView != nil { hiddenSince = runtime.now() }
        followPictureInPicture(was: shown, now: visible)
        shown = visible
    }

    /// Its row is pointed at: a page not made yet is made and starts loading, drawn by the time it is shown. An unloaded
    /// page stays unloaded (n160): its preview is its last picture, and it loads when it is shown.
    package func prepare() {
        if webView == nil, !isUnloaded { makeWebView(configuration: nil) }
    }

    package func stop() {
        dialog?.answer(.cancel)
        credentialRequest?.answer(nil)
        endView(keepingHistory: false)
    }

    package func makeView(_ context: PaneViewContext) -> AnyView {
        if webView == nil { makeWebView(configuration: nil) }
        return AnyView(
            WebPaneView(content: self, focused: context.focused, topInset: context.topInset, backdrop: context.backdrop)
        )
    }
}
