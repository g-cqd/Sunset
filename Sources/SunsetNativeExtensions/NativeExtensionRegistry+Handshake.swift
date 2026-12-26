internal import AemiKernel
internal import ExtensionFoundation
internal import Foundation
public import SunsetExtensionKit
internal import SunsetRuntime

extension NativeExtensionRegistry {
    /// Starts observing `AppExtensionPoint.Monitor` via `ExtensionFoundation`.
    public func start() {
        guard monitorTask == nil else { return }
        monitorTask = runtime.task(role: .observation) { [weak self] in
            do {
                let monitor = try await AppExtensionPoint.Monitor(appExtensionPoint: AppExtensionPoint.sunsetPane)
                await MainActor.run {
                    guard let self else { return }
                    self.activeMonitor = monitor
                    self.sync(identities: monitor.identities)
                }
                for await identities in Observations({ monitor.identities }) {
                    if Task.isCancelled { break }
                    await MainActor.run { self?.sync(identities: identities) }
                }
            } catch {
                // Expected when running from `swift test` or an unbundled CLI binary without `.appexpt`.
            }
        }
    }

    public func stop() {
        monitorTask?.cancel()
        monitorTask = nil
        activeMonitor = nil
    }

    /// Updates a discovered extension's manifest and seeds initial grants for bundled first-party extensions.
    public func registerManifest(
        _ manifest: SunsetExtensionManifest,
        for bundleID: String,
        peer: VerifiedPeerIdentity?
    ) {
        guard let validated = try? manifest.validated() else { return }
        manifestCache.store(validated, for: bundleID, cdHash: peer?.cdHash ?? "")
        if let idx = extensions.firstIndex(where: { $0.id == bundleID }) {
            extensions[idx].manifest = validated
        }
        let isBundled = bundledExtensionIDs.contains(bundleID)
        if grantStore.grant(for: bundleID) == nil {
            let initialScopes =
                isBundled
                ? Set(validated.requestedScopes).filter { $0.tier != .elevated }
                : SunsetExtensionScope.baselineSet
            if isBundled || peer != nil {
                grantStore.approve(
                    bundleIdentifier: bundleID,
                    peer: peer,
                    scopes: initialScopes,
                    enabled: isBundled
                )
            }
        } else if let peer {
            grantStore.verifyAndUpdatePin(peer: peer, isFirstPartyBundled: isBundled)
        }
        revision &+= 1
    }

    func sync(identities: [AppExtensionIdentity]) {
        let existingByID = Dictionary(uniqueKeysWithValues: extensions.map { ($0.id, $0) })
        var updated: [DiscoveredNativeExtension] = []
        var needsHandshake: [AppExtensionIdentity] = []

        for identity in identities {
            let bundleID = identity.bundleIdentifier
            let isBundled = bundledExtensionIDs.contains(bundleID)
            let cached = existingByID[bundleID]?.manifest ?? manifestCache.manifest(for: bundleID)
            updated.append(
                DiscoveredNativeExtension(
                    identity: identity,
                    manifest: cached,
                    isBundledFirstParty: isBundled,
                    isCircuitTripped: circuitBreaker.isTripped(for: bundleID),
                    lastError: existingByID[bundleID]?.lastError
                )
            )
            if cached == nil {
                needsHandshake.append(identity)
            } else if isBundled, grantStore.grant(for: bundleID) == nil, let cached {
                let initialScopes = Set(cached.requestedScopes).filter { $0.tier != .elevated }
                grantStore.approve(bundleIdentifier: bundleID, peer: nil, scopes: initialScopes, enabled: true)
            }
        }

        extensions = updated
        revision &+= 1

        for identity in needsHandshake {
            runtime.task { [weak self] in await self?.probeManifest(for: identity) }
        }
    }

    private func probeManifest(for identity: AppExtensionIdentity) async {
        let bundleID = identity.bundleIdentifier
        do {
            let result = try await Self.fetchManifestAndPeer(identity: identity, runtime: runtime)
            registerManifest(result.manifest, for: bundleID, peer: result.peer)
        } catch {
            if let idx = extensions.firstIndex(where: { $0.id == bundleID }) {
                extensions[idx].lastError = error.localizedDescription
                revision &+= 1
            }
        }
    }

    private nonisolated static func fetchManifestAndPeer(
        identity: AppExtensionIdentity,
        runtime: Runtime
    ) async throws -> (manifest: SunsetExtensionManifest, peer: VerifiedPeerIdentity?) {
        let proc = try await AppExtensionProcess(
            configuration: AppExtensionProcess.Configuration(appExtensionIdentity: identity) {}
        )
        defer { proc.invalidate() }
        let connection = try proc.makeXPCConnection()
        connection.remoteObjectInterface = SunsetXPCInterfaces.extensionChannel()
        connection.resume()
        defer { connection.invalidate() }

        let payload = try SunsetExtensionCodec.encode(SunsetHostToExtensionMessage.describeManifest)
        let reply: SunsetExtensionReply = try await withCheckedThrowingContinuation { continuation in
            let gate = Locked<CheckedContinuation<SunsetExtensionReply, any Error>?>(continuation)
            let finish: @Sendable (Result<SunsetExtensionReply, any Error>) -> Void = { result in
                let pending: CheckedContinuation<SunsetExtensionReply, any Error>? = gate.withLock { slot in
                    let taken = slot
                    slot = nil
                    return taken
                }
                pending?.resume(with: result)
            }
            let watchdog = runtime.task {
                _ = await runtime.sleep(for: .seconds(SunsetExtensionLimits.defaultRPCTimeoutSeconds))
                finish(.failure(Self.handshakeError(14, "Manifest handshake timed out")))
            }
            let proxy =
                connection.remoteObjectProxyWithErrorHandler { error in
                    watchdog.cancel()
                    finish(.failure(error))
                } as? any SunsetExtensionXPCChannel
            guard let proxy else {
                watchdog.cancel()
                finish(.failure(Self.handshakeError(10, "Invalid extension XPC proxy")))
                return
            }
            proxy.deliverHostFrame(payload, attachment: nil) { data, _ in
                watchdog.cancel()
                guard let data else {
                    finish(.failure(Self.handshakeError(11, "Empty manifest reply")))
                    return
                }
                do {
                    finish(.success(try SunsetExtensionCodec.decode(SunsetExtensionReply.self, from: data)))
                } catch {
                    finish(.failure(error))
                }
            }
        }
        let peer = PeerIdentityVerifier.verify(connection: connection)
        switch reply {
            case .manifest(let manifest): return (try manifest.validated(), peer)
            case .error(let msg): throw Self.handshakeError(12, msg)
            case .ok: throw Self.handshakeError(13, "Unexpected .ok reply to describeManifest")
        }
    }

    private nonisolated static func handshakeError(_ code: Int, _ message: String) -> NSError {
        NSError(domain: "studio.aemi.sunset.extension", code: code, userInfo: [NSLocalizedDescriptionKey: message])
    }

    static func scanBundledExtensions(in bundle: Bundle) -> Set<String> {
        let extDir = bundle.bundleURL.appendingPathComponent("Contents/Extensions", isDirectory: true)
        guard let entries = try? FileManager.default.contentsOfDirectory(at: extDir, includingPropertiesForKeys: nil)
        else { return [] }
        return Set(entries.filter { $0.pathExtension == "appex" }.compactMap { Bundle(url: $0)?.bundleIdentifier })
    }
}
