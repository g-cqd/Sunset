import AemiSDR
import SunsetConfig
import SunsetShell
import SunsetShellModel
import SwiftUI

/// The welcome (docs/research/welcome-design.md): the sky the whole window, the sun low; one question a page, its text
/// left-aligned in the darker sky above, answered with the system's own controls; Back, Skip Setup and one primary button
/// below. Return goes on, ← and → move, Esc leaves. Answers are written at once and stay in Settings.
struct WelcomeView: View {
    let store: AppConfiguration
    let clock: WelcomeOpeningClock
    var greeting = WelcomeGreeting.first
    var preset = SkyPreset.sunset
    let close: () -> Void
    @State private var index = 0

    private var steps: [WelcomeStep] {
        WelcomeStep.steps(for: store.configuration.features)
    }

    private var step: WelcomeStep {
        steps[min(index, steps.count - 1)]
    }

    var body: some View {
        WelcomeOpeningFocus(clock: clock) { content }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            WelcomePage(
                step: step,
                position: index + 1,
                count: steps.count,
                greeting: greeting,
                store: store,
                close: close
            )
            .id(step)
            .transition(.opacity)
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            buttons
        }
        .padding(Design.Welcome.margin)
        .background {
            ZStack {
                SunsetSkyView { _, size in SunsetSkyFrame.window(size, preset: preset) }
                // Dimmed where the text sits, the upper sky (brightened on the day's bright skies, under dark text); under
                // the buttons the sky out of focus, not darkened.
                LinearGradient(
                    stops: [
                        .init(color: veil, location: 0),
                        .init(color: .clear, location: Design.Welcome.dimmingReach)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                BlurBackdropView(Design.Welcome.buttonsBlur)
                    .frame(height: Design.Welcome.buttonsBlurSolid + Design.Welcome.buttonsBlurFade)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .allowsHitTesting(false)
            }
        }
        .environment(\.colorScheme, preset.darkInk ? .light : .dark)
        .frame(width: Design.Welcome.size.width, height: Design.Welcome.size.height)
        .ignoresSafeArea()
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { go(-1) }
        .onKeyPress(.rightArrow) { go(1) }
    }

    private var veil: Color {
        preset.darkInk ? .white.opacity(Design.Welcome.brightening) : .black.opacity(Design.Welcome.dimming)
    }

    private var buttons: some View {
        HStack(spacing: Design.Welcome.row) {
            if index > 0 {
                Button("Back") { _ = go(-1) }.buttonStyle(.glass)
            }
            Spacer()
            if step != .done {
                Button("Skip Setup", action: close).buttonStyle(.glass).keyboardShortcut(.cancelAction)
            }
            Button(step == .done ? "Start Using Sunset" : "Continue") {
                if step == .done { close() } else { _ = go(1) }
            }
            // The person's accent colour, as every primary button on the Mac (seen: a custom warm tint read as red).
            .buttonStyle(.glassProminent)
            .keyboardShortcut(.defaultAction)
        }
        .controlSize(.large)
        // The buttons sit on the bright band under the sun: the light appearance there, dark labels on light glass (seen:
        // light labels on the dark appearance's glass, washed out).
        .environment(\.colorScheme, .light)
    }

    private func go(_ by: Int) -> KeyPress.Result {
        let next = min(max(index + by, 0), steps.count - 1)
        guard next != index else { return .ignored }
        withAnimation(Design.Welcome.change) { index = next }
        return .handled
    }
}
