// @dl:disable near-clone -- @Proof/@Spec formal contract attribute blocks share macro syntax across verified kernels
internal import Contracts

/// Formally verified pure decision core for Sunset's native extension security boundary.
///
/// Every predicate below is verified by `fcheck` (zero-Z3 SMT2 + Lean 4 `bv_decide` kernel proof in
/// `Proofs/SunsetSpec`) and invoked directly by `ExtensionBroker`, `ExtensionCircuitBreaker`, and
/// `NativeExtensionGrantStore` so the proved specification is the exact runtime code.
public enum ExtensionAuthorizationPolicy {
    /// Formally verified host-level admission gate: returns `1` iff MDM allows extensions (`mdmForbids == 0`),
    /// the extension is enabled (`enabled == 1`), and concurrent RPCs are below `maxInFlight`.
    @Proof(.realizes, .smt2("authorizeHostAdmission"))
    @Spec(
        requires: [
            "mdmForbids >= 0", "mdmForbids <= 1",
            "enabled >= 0", "enabled <= 1",
            "inFlight >= 0", "maxInFlight >= 1", "maxInFlight <= 1024"
        ],
        ensures: [
            "result >= 0", "result <= 1",
            "implies(mdmForbids == 1, result == 0)",
            "implies(enabled == 0, result == 0)",
            "implies(inFlight >= maxInFlight, result == 0)"
        ]
    )
    @inline(never)
    public static func authorizeHostAdmission(
        mdmForbids: Int,
        enabled: Int,
        inFlight: Int,
        maxInFlight: Int
    ) -> Int {
        (mdmForbids == 0 && enabled == 1 && inFlight < maxInFlight) ? 1 : 0
    }

    /// Formally verified capability scope gate: returns `1` iff the scope is baseline (`isBaseline == 1`) OR
    /// re-approval is clear (`needsReapproval == 0`), declared in manifest, and granted by the user.
    @Proof(.realizes, .smt2("authorizeScope"))
    @Spec(
        requires: [
            "isBaseline >= 0", "isBaseline <= 1",
            "needsReapproval >= 0", "needsReapproval <= 1",
            "declaredInManifest >= 0", "declaredInManifest <= 1",
            "grantedByUser >= 0", "grantedByUser <= 1"
        ],
        ensures: [
            "result >= 0", "result <= 1",
            "implies(isBaseline == 1, result == 1)",
            "implies(isBaseline == 0 && needsReapproval == 1, result == 0)",
            "implies(isBaseline == 0 && declaredInManifest == 0, result == 0)",
            "implies(isBaseline == 0 && grantedByUser == 0, result == 0)"
        ]
    )
    @inline(never)
    public static func authorizeScope(
        isBaseline: Int,
        needsReapproval: Int,
        declaredInManifest: Int,
        grantedByUser: Int
    ) -> Int {
        if isBaseline == 1 { return 1 }
        return (needsReapproval == 0 && declaredInManifest == 1 && grantedByUser == 1) ? 1 : 0
    }

    /// Formally verified private-window isolation gate: returns `1` iff both the extension holds
    /// `private.windows` (`allowPrivateScope == 1`) and the caller requested private items (`requestedPrivate == 1`).
    @Proof(.realizes, .smt2("admitsPrivateAccess"))
    @Spec(
        requires: [
            "allowPrivateScope >= 0", "allowPrivateScope <= 1",
            "requestedPrivate >= 0", "requestedPrivate <= 1"
        ],
        ensures: [
            "result >= 0", "result <= 1",
            "implies(allowPrivateScope == 0, result == 0)",
            "implies(requestedPrivate == 0, result == 0)",
            "implies(result == 1, allowPrivateScope == 1 && requestedPrivate == 1)"
        ]
    )
    @inline(never)
    public static func admitsPrivateAccess(allowPrivateScope: Int, requestedPrivate: Int) -> Int {
        (allowPrivateScope == 1 && requestedPrivate == 1) ? 1 : 0
    }

    /// Formally verified confused-deputy guard for `openPane`: admits only `"ext.<slug>"` kinds whose persisted
    /// state fits within `maxKeys` and `maxBytes`.
    @Proof(.realizes, .smt2("admitsOpenPaneKind"))
    @Spec(
        requires: [
            "isExtensionKind >= 0", "isExtensionKind <= 1",
            "isValidSlug >= 0", "isValidSlug <= 1",
            "stateKeys >= 0", "maxKeys >= 0",
            "stateBytes >= 0", "maxBytes >= 0"
        ],
        ensures: [
            "result >= 0", "result <= 1",
            "implies(isExtensionKind == 0, result == 0)",
            "implies(isValidSlug == 0, result == 0)",
            "implies(stateKeys > maxKeys, result == 0)",
            "implies(stateBytes > maxBytes, result == 0)"
        ]
    )
    @inline(never)
    public static func admitsOpenPaneKind(
        isExtensionKind: Int,
        isValidSlug: Int,
        stateKeys: Int,
        maxKeys: Int,
        stateBytes: Int,
        maxBytes: Int
    ) -> Int {
        (isExtensionKind == 1 && isValidSlug == 1 && stateKeys <= maxKeys && stateBytes <= maxBytes) ? 1 : 0
    }

    /// Formally verified circuit-breaker trip condition: trips iff `crashesInWindow >= maxCrashes`.
    @Proof(.realizes, .smt2("circuitBreakerTrips"))
    @Spec(
        requires: [
            "crashesInWindow >= 0", "maxCrashes >= 1", "maxCrashes <= 100"
        ],
        ensures: [
            "result >= 0", "result <= 1",
            "implies(crashesInWindow >= maxCrashes, result == 1)",
            "implies(crashesInWindow < maxCrashes, result == 0)"
        ]
    )
    @inline(never)
    public static func circuitBreakerTrips(crashesInWindow: Int, maxCrashes: Int) -> Int {
        crashesInWindow >= maxCrashes ? 1 : 0
    }

    /// Formally verified bounded line-count clamp for `readTerminal`: always produces a value in `[1, maxCap]`.
    @Proof(.realizes, .smt2("clampedTerminalReadLines"))
    @Spec(
        requires: [
            "requested >= -1000000", "requested <= 1000000",
            "maxCap >= 1", "maxCap <= 100000"
        ],
        ensures: [
            "result >= 1", "result <= maxCap",
            "implies(requested < 1, result == 1)",
            "implies(requested > maxCap, result == maxCap)",
            "implies(requested >= 1 && requested <= maxCap, result == requested)"
        ]
    )
    @inline(never)
    public static func clampedTerminalReadLines(requested: Int, maxCap: Int) -> Int {
        if requested < 1 { return 1 }
        if requested > maxCap { return maxCap }
        return requested
    }
}
