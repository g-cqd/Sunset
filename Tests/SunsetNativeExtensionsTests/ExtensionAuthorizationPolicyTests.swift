import SunsetNativeExtensions
import Testing

@Suite("SunsetNativeExtensions · Formally Verified Policy Core")
struct ExtensionAuthorizationPolicyTests {
    @Test("authorizeHostAdmission and authorizeScope hold across all boolean input states and in-flight boundaries")
    func authorizeGatesExhaustive() {
        for mdm in 0 ... 1 {
            for enabled in 0 ... 1 {
                for inFlight in [0, 31, 32, 33] {
                    let actual = ExtensionAuthorizationPolicy.authorizeHostAdmission(
                        mdmForbids: mdm,
                        enabled: enabled,
                        inFlight: inFlight,
                        maxInFlight: 32
                    )
                    let expected = (mdm == 0 && enabled == 1 && inFlight < 32) ? 1 : 0
                    #expect(actual == expected)
                }
            }
        }
        for baseline in 0 ... 1 {
            for reapproval in 0 ... 1 {
                for declared in 0 ... 1 {
                    for granted in 0 ... 1 {
                        let actual = ExtensionAuthorizationPolicy.authorizeScope(
                            isBaseline: baseline,
                            needsReapproval: reapproval,
                            declaredInManifest: declared,
                            grantedByUser: granted
                        )
                        let expected = (baseline == 1 || (reapproval == 0 && declared == 1 && granted == 1)) ? 1 : 0
                        #expect(actual == expected)
                    }
                }
            }
        }
    }

    @Test("admitsPrivateAccess, admitsOpenPaneKind, circuitBreakerTrips & clampedTerminalReadLines hold on all edges")
    func secondaryPolicyPredicates() {
        #expect(ExtensionAuthorizationPolicy.admitsPrivateAccess(allowPrivateScope: 0, requestedPrivate: 0) == 0)
        #expect(ExtensionAuthorizationPolicy.admitsPrivateAccess(allowPrivateScope: 0, requestedPrivate: 1) == 0)
        #expect(ExtensionAuthorizationPolicy.admitsPrivateAccess(allowPrivateScope: 1, requestedPrivate: 0) == 0)
        #expect(ExtensionAuthorizationPolicy.admitsPrivateAccess(allowPrivateScope: 1, requestedPrivate: 1) == 1)

        #expect(
            ExtensionAuthorizationPolicy.admitsOpenPaneKind(
                isExtensionKind: 1,
                isValidSlug: 1,
                stateKeys: 64,
                maxKeys: 64,
                stateBytes: 65_536,
                maxBytes: 65_536
            ) == 1
        )
        #expect(
            ExtensionAuthorizationPolicy.admitsOpenPaneKind(
                isExtensionKind: 0,
                isValidSlug: 1,
                stateKeys: 0,
                maxKeys: 64,
                stateBytes: 0,
                maxBytes: 65_536
            ) == 0
        )
        #expect(
            ExtensionAuthorizationPolicy.admitsOpenPaneKind(
                isExtensionKind: 1,
                isValidSlug: 1,
                stateKeys: 65,
                maxKeys: 64,
                stateBytes: 10,
                maxBytes: 65_536
            ) == 0
        )
        #expect(
            ExtensionAuthorizationPolicy.admitsOpenPaneKind(
                isExtensionKind: 1,
                isValidSlug: 1,
                stateKeys: 1,
                maxKeys: 64,
                stateBytes: 65_537,
                maxBytes: 65_536
            ) == 0
        )

        #expect(ExtensionAuthorizationPolicy.circuitBreakerTrips(crashesInWindow: 0, maxCrashes: 3) == 0)
        #expect(ExtensionAuthorizationPolicy.circuitBreakerTrips(crashesInWindow: 2, maxCrashes: 3) == 0)
        #expect(ExtensionAuthorizationPolicy.circuitBreakerTrips(crashesInWindow: 3, maxCrashes: 3) == 1)
        #expect(ExtensionAuthorizationPolicy.circuitBreakerTrips(crashesInWindow: 10, maxCrashes: 3) == 1)

        #expect(ExtensionAuthorizationPolicy.clampedTerminalReadLines(requested: -50, maxCap: 20_000) == 1)
        #expect(ExtensionAuthorizationPolicy.clampedTerminalReadLines(requested: 0, maxCap: 20_000) == 1)
        #expect(ExtensionAuthorizationPolicy.clampedTerminalReadLines(requested: 500, maxCap: 20_000) == 500)
        #expect(ExtensionAuthorizationPolicy.clampedTerminalReadLines(requested: 999_999, maxCap: 20_000) == 20_000)
    }
}
