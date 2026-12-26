public import Foundation
public import SunsetExtensionKit
public import SunsetRuntime

/// Central capability-enforcement broker standing between every native Sunset extension and Sunset's subsystems.
@MainActor
public final class ExtensionBroker {
    struct RequestContext {
        let bundleID: String
        let manifest: SunsetExtensionManifest
        let grant: NativeExtensionGrant
        let allowPrivate: Bool
        let delegate: any ExtensionBrokerHostDelegate
        let now: Date
    }

    private let grantStore: NativeExtensionGrantStore
    private let runtime: Runtime
    private weak var delegate: (any ExtensionBrokerHostDelegate)?
    private var inFlightCounts: [String: Int] = [:]
    var activeDialogs: Set<String> = []
    var lastNotificationTime: [String: Date] = [:]
    var sessionApprovedTerminalWrite: Set<String> = []

    public init(
        grantStore: NativeExtensionGrantStore,
        delegate: any ExtensionBrokerHostDelegate,
        runtime: Runtime = .live
    ) {
        self.grantStore = grantStore
        self.delegate = delegate
        self.runtime = runtime
    }

    /// Clears transient per-session approvals (such as `oncePerSession` terminal write) when an extension is disabled
    /// or its scopes are revoked.
    public func revokeSessionApprovals(for bundleID: String) {
        sessionApprovedTerminalWrite.remove(bundleID)
    }

    /// Evaluates and dispatches a single capability-brokered request from an authenticated extension.
    public func handle(
        _ request: SunsetBrokerRequest,
        from bundleID: String,
        manifest: SunsetExtensionManifest,
        now: Date? = nil
    ) async -> SunsetBrokerResponse {
        let timestamp = now ?? runtime.now()
        guard let delegate else { return .error("Sunset host unavailable") }
        if delegate.forbidsExtensionsByPolicy {
            return .denied(scope: request.requiredScope, reason: "Extensions are disabled by device policy")
        }

        let required = request.requiredScope
        let manifestScopes = Set(manifest.requestedScopes).union(SunsetExtensionScope.baselineSet)
        guard manifestScopes.contains(required) else {
            return .denied(scope: required, reason: "Scope '\(required.rawValue)' was not declared in manifest")
        }

        guard let grant = grantStore.grant(for: bundleID), grant.enabled else {
            return .denied(scope: required, reason: "Extension '\(bundleID)' is disabled")
        }
        let effective = grant.effectiveScopes
        guard effective.contains(required) else {
            let reason =
                grant.needsReapproval
                ? "Extension requires re-approval: \(grant.reapprovalReason ?? "identity changed")"
                : "Scope '\(required.rawValue)' is not granted to '\(manifest.displayName)'"
            return .denied(scope: required, reason: reason)
        }

        let currentInFlight = inFlightCounts[bundleID, default: 0]
        guard currentInFlight < SunsetExtensionLimits.maxConcurrentBrokerCalls else {
            return .error("Too many concurrent host requests")
        }
        let hostOK = ExtensionAuthorizationPolicy.authorizeHostAdmission(
            mdmForbids: delegate.forbidsExtensionsByPolicy ? 1 : 0,
            enabled: grant.enabled ? 1 : 0,
            inFlight: currentInFlight,
            maxInFlight: SunsetExtensionLimits.maxConcurrentBrokerCalls
        )
        let scopeOK = ExtensionAuthorizationPolicy.authorizeScope(
            isBaseline: required.isImplicit ? 1 : 0,
            needsReapproval: grant.needsReapproval ? 1 : 0,
            declaredInManifest: manifestScopes.contains(required) ? 1 : 0,
            grantedByUser: effective.contains(required) ? 1 : 0
        )
        guard hostOK == 1 && scopeOK == 1 else {
            return .denied(scope: required, reason: "Denied by formal authorization policy")
        }
        inFlightCounts[bundleID] = currentInFlight + 1
        defer { inFlightCounts[bundleID] = max(0, inFlightCounts[bundleID, default: 1] - 1) }

        let context = RequestContext(
            bundleID: bundleID,
            manifest: manifest,
            grant: grant,
            allowPrivate: effective.contains(.privateWindows),
            delegate: delegate,
            now: timestamp
        )
        return await dispatch(request, context: context)
    }

    /// Validates an outbound web URL for `web.navigate`: strictly `http` or `https` with a non-empty host.
    public static func validatedWebURL(_ raw: String) -> URL? {
        guard let url = URL(string: raw),
            let scheme = url.scheme?.lowercased(),
            scheme == "http" || scheme == "https",
            let host = url.host, !host.isEmpty
        else { return nil }
        return url
    }

    /// Canonicalizes an absolute file path, rejecting relative paths and embedded NUL bytes.
    public static func canonicalAbsolutePath(_ raw: String) -> String? {
        guard raw.hasPrefix("/"), !raw.contains("\0") else { return nil }
        return URL(filePath: raw).standardizedFileURL.resolvingSymlinksInPath().path
    }

    /// Deterministic, filesystem-safe isolated storage directory inside `extensionDataRoot` (`0700`).
    public static func isolatedStorageURL(root: URL, bundleID: String) -> URL {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-"))
        var safeName = String(bundleID.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
        while safeName.contains("..") {
            safeName = safeName.replacingOccurrences(of: "..", with: "_")
        }
        safeName = safeName.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return root.appendingPathComponent(safeName.isEmpty ? "extension" : safeName, isDirectory: true)
    }
}
