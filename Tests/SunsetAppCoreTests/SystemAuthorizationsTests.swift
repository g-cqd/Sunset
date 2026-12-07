import CoreLocation
import SunsetWebModel
import Testing
import UserNotifications

@testable import SunsetApp

/// What macOS lets Sunset do is read without waiting on the main thread. The location's status was read from a new
/// `CLLocationManager` each time the app came to the front, which waits on locationd: one that did not answer froze Sunset for
/// six minutes (2026-12-07). It is told now, by one manager CoreLocation calls when it is made and at each change.
@MainActor
@Suite("macOS's answers are read without waiting on the main thread")
struct SystemAuthorizationsTests {
    /// A location status told by the test.
    final class Told: LocationAuthorization {
        var watches = 0
        var changed: (@MainActor (SystemAsk.Status) -> Void)?
        func watch(_ changed: @escaping @MainActor (SystemAsk.Status) -> Void) {
            watches += 1
            self.changed = changed
        }
    }

    @Test func `the location is watched once and told; coming to the front again does not ask for it`() {
        let authorizations = SystemAuthorizations()
        let location = Told()
        authorizations.location = location
        authorizations.notificationStatus = { .authorized }
        authorizations.begin()
        // What coming to the front does.
        for _ in 0 ..< 3 { authorizations.refresh() }
        #expect(location.watches == 1)
        #expect(authorizations.statuses[.location] == nil, "nothing is read before CoreLocation tells")
        location.changed?(.denied)
        #expect(authorizations.statuses[.location] == .denied)
        location.changed?(.allowed)
        #expect(authorizations.statuses[.location] == .allowed)
    }

    @Test func `starting twice watches once`() {
        let authorizations = SystemAuthorizations()
        let location = Told()
        authorizations.location = location
        authorizations.notificationStatus = { .authorized }
        authorizations.begin()
        authorizations.begin()
        #expect(location.watches == 1)
    }

    @Test func `CoreLocation's statuses read as the sidebar's`() {
        #expect(LiveLocationAuthorization.status(.notDetermined) == .notAsked)
        #expect(LiveLocationAuthorization.status(.denied) == .denied)
        #expect(LiveLocationAuthorization.status(.restricted) == .denied)
        #expect(LiveLocationAuthorization.status(.authorizedAlways) == .allowed)
    }
}
