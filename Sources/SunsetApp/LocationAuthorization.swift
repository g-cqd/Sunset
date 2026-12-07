import SunsetWebModel

/// Whether macOS lets Sunset use the location, as CoreLocation tells it: when watching starts and at each change, never asked
/// for on the main thread. A new `CLLocationManager`'s `authorizationStatus` waits on locationd on the calling thread; read on
/// the main thread each time the app came to the front, a locationd that did not answer froze Sunset for six minutes
/// (2026-12-07).
@MainActor
protocol LocationAuthorization: AnyObject {
    /// Starts watching, once: `changed` gets each status CoreLocation reports, the first soon after.
    func watch(_ changed: @escaping @MainActor (SystemAsk.Status) -> Void)
}
