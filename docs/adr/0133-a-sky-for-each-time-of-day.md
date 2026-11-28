---
status: accepted
date: 2026-11-28
---

# 0133 — A sky for each time of day, the sun on the window's edge

## Context

The welcome, its opening and the update window's header draw Sunset's sky live (`App/SunsetSky.metal`), in one of the
four icons' looks chosen by the hour (n143): Dawn, Sunset, Twilight, Dusk. The owner asked for the rest of the day
(Sunrise, Later morning, Noon, Afternoon, and Night), proposed as icons, openings, headers and welcome windows, and
approved them for alpha.25 (2026-11-28), with the sun on the window's bottom edge rather than in a corner.

## Decision

- **Nine skies** (`SkyPreset`), each by its hours: Night 23–4, Dawn 5, Sunrise 6–7, Later morning 8–10, Noon 11–13,
  Afternoon 14–16, Sunset 17–18, Twilight 19–20, Dusk 21–22. The new ones are the icons' (`Design/Icons/Sky.metal`):
  daylight (`day`), the afternoon's warmth low down (`gold`), the night's moon and stars (`night`).
- **The window's sky is the proposals' shader**: the same code as the approved images, checked by rendering all nine
  skies, welcome and header, through `App/SunsetSky.metal` and comparing them with the approved ones (identical).
- **The sun on the window's bottom edge** (`WelcomeOpening.sunHeight` 0.98, the horizon at 0.9), so that the sky's
  gradient covers the whole window. A high sun is kept at 5° in a window (`windowElevation`), so the sky keeps its
  gradient at noon.
- **The opening**: the morning's suns (Sunrise, Later morning, Noon) rise from under the window into place; the others
  come down to it, as the sunset's did.
- **Ink**: the day's bright skies (Later morning, Noon, Afternoon) take dark text on a light veil (`darkInk`: the light
  appearance, a white veil at 45%); the others keep light text on a dark veil (35%).
- The icons' automatic cycle keeps the four original icons (ADR-0084); the new ones are chosen by hand.
