import CoreGraphics
import Testing

@testable import SunsetShellModel

/// The sky presets for the welcome, its opening and the update header (n143): one for each time of day, matching the
/// icon renderer's parameters, chosen by the hour (the owner, 2026-11-28: nine).
@Suite("Sky presets by time of day")
struct SkyPresetTests {
    @Test func `each time of day has its hours, and every hour a sky`() {
        for (hour, expected) in [
            (0, SkyPreset.night), (4, .night), (5, .dawn), (6, .sunrise), (7, .sunrise), (8, .morning), (10, .morning),
            (11, .noon), (13, .noon), (14, .afternoon), (16, .afternoon), (17, .sunset), (18, .sunset),
            (19, .twilight), (20, .twilight), (21, .dusk), (22, .dusk), (23, .night), (-1, .night), (24, .night)
        ] {
            #expect(SkyPreset.forHour(hour) == expected, "hour \(hour)")
        }
        #expect(SkyPreset.sunset.pale == 0 && SkyPreset.sunset.burn == 0 && SkyPreset.sunset.airy == 0)
        #expect(SkyPreset.twilight.pale == 1 && SkyPreset.dawn.airy == 1 && SkyPreset.dusk.burn == 1)
        #expect(SkyPreset.noon.day == 1 && SkyPreset.afternoon.gold == 1 && SkyPreset.night.night == 1)
    }

    @Test func `the day's bright skies take dark text; the morning's sun rises, the others come down`() {
        let bright: [SkyPreset] = [.morning, .noon, .afternoon]
        let all: [SkyPreset] = [.dawn, .sunrise, .morning, .noon, .afternoon, .sunset, .twilight, .dusk, .night]
        for preset in all { #expect(preset.darkInk == bright.contains(preset), "\(preset)") }
        #expect(all.filter(\.rises) == [.sunrise, .morning, .noon])
        let frame = CGRect(x: 0, y: 0, width: 720, height: 470)
        let rest = frame.height * WelcomeOpening.sunHeight
        #expect(WelcomeOpening.at(0, frame: frame, rises: true).sun.y > frame.height, "from under the window")
        #expect(WelcomeOpening.at(0, frame: frame).sun.y < rest, "from above its place")
        #expect(abs(WelcomeOpening.at(WelcomeOpening.duration, frame: frame, rises: true).sun.y - rest) < 0.01)
    }

    @Test func `the opening rises toward the preset's elevation, a high sun's kept low in a window`() {
        for preset in [SkyPreset.dawn, .sunrise, .noon, .sunset, .twilight, .dusk, .night] {
            let start = WelcomeOpening.elevation(at: 0, for: preset)
            let end = WelcomeOpening.elevation(at: .infinity, for: preset)
            #expect(start < end, "\(preset)")
            #expect(abs(end - min(preset.elevation, 5)) < 1e-6, "\(preset)")
        }
    }
}
