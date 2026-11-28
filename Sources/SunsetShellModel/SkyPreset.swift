package import Foundation

/// The skies of the icons (`Design/Icons/RenderIcon.swift`) brought into the live sky shader (`App/SunsetSky.metal`) for
/// the welcome, its opening and the update window's header (n143), one for each time of day: Dawn, Sunrise, Later
/// morning, Noon, Afternoon, Sunset, Twilight, Dusk and Night (the owner, 2026-11-28).
package struct SkyPreset: Equatable, Sendable {
    package let elevation: Double
    package let exposure: Double
    package var pale = 0.0
    package var burn = 0.0
    package var airy = 0.0
    /// Daylight, the afternoon's warmth, the night's moon and stars (the shader's `day`, `gold`, `night`).
    package var day = 0.0
    package var gold = 0.0
    package var night = 0.0
    /// The sky is bright where text sits: dark text on a light veil rather than light text on a dark one.
    package var darkInk = false
    /// The opening's sun rises from under the window into place (the morning's); otherwise it comes down to it.
    package var rises = false

    package static let dawn = Self(elevation: 0.6, exposure: 0.85, pale: 1, airy: 1)
    package static let sunrise = Self(elevation: 3.0, exposure: 0.86, day: 0.3, gold: 1, rises: true)
    package static let morning = Self(elevation: 10, exposure: 0.66, day: 0.75, darkInk: true, rises: true)
    package static let noon = Self(elevation: 30, exposure: 0.56, day: 1, darkInk: true, rises: true)
    package static let afternoon = Self(elevation: 14, exposure: 0.64, day: 0.75, gold: 1, darkInk: true)
    package static let sunset = Self(elevation: -0.4, exposure: 0.92)
    package static let twilight = Self(elevation: 0.2, exposure: 0.80, pale: 1)
    package static let dusk = Self(elevation: -3.0, exposure: 0.95, burn: 1)
    package static let night = Self(elevation: -6.0, exposure: 0.85, night: 1)

    /// The sun's elevation in a window: the day's highest suns kept low, so that the sky keeps its gradient over it.
    package var windowElevation: Double {
        min(elevation, 5)
    }

    /// The sky for the hour of day (0...23): Dawn at 5, Sunrise 6 to 7, Later morning 8 to 10, Noon 11 to 13, Afternoon
    /// 14 to 16, Sunset 17 to 18, Twilight 19 to 20, Dusk 21 to 22, Night 23 to 4.
    package static func forHour(_ hour: Int) -> Self {
        let normalized = ((hour % 24) + 24) % 24
        return schedule.last { $0.from <= normalized }?.sky ?? .night
    }

    private static let schedule: [(from: Int, sky: Self)] = [
        (0, .night), (5, .dawn), (6, .sunrise), (8, .morning), (11, .noon), (14, .afternoon), (17, .sunset),
        (19, .twilight), (21, .dusk), (23, .night)
    ]

    /// The sky for `date` in `calendar`.
    package static func at(_ date: Date, in calendar: Calendar = .current) -> Self {
        forHour(calendar.component(.hour, from: date))
    }
}
