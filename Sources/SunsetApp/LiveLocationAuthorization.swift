import CoreLocation
import Foundation
import SunsetWebModel

/// CoreLocation's: one manager for the app's life, whose delegate CoreLocation calls when it is made and at each change.
@MainActor
final class LiveLocationAuthorization: NSObject, LocationAuthorization, CLLocationManagerDelegate {
    private var manager: CLLocationManager?
    private var changed: (@MainActor (SystemAsk.Status) -> Void)?

    func watch(_ changed: @escaping @MainActor (SystemAsk.Status) -> Void) {
        self.changed = changed
        guard manager == nil else { return }
        // Made on the main thread, it calls its delegate there.
        let manager = CLLocationManager()
        manager.delegate = self
        self.manager = manager
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        // Read in the callback, where the manager already has it, as Apple advises.
        let status = Self.status(manager.authorizationStatus)
        MainActor.assumeIsolated { changed?(status) }
    }

    nonisolated static func status(_ status: CLAuthorizationStatus) -> SystemAsk.Status {
        switch status {
            case .notDetermined: .notAsked
            case .denied, .restricted: .denied
            default: .allowed
        }
    }
}
