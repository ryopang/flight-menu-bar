# Plan — Leave-By Fly-By Alert (v1.7.0)

A full-screen, click-through overlay: a United 767 flies across the active display towing a
wavy banner at leave-by time, with the uploaded jet flyby audio. Toggleable, with size,
speed, and banner-text options plus a Preview button in Settings.

## Decisions (confirmed)

| Question | Choice |
|---|---|
| Plane | The uploaded United 767 illustration, bundled in `Assets.xcassets` |
| Sound | `~/Downloads/airplane.mp3` (5.98 s, stereo, 32 kHz), bundled as a resource |
| Displays | Active screen only (`NSScreen.main`) |
| Persistence | Single pass, click-through, auto-closes |
| Triggers | Leave-by only (leave-by time − lead minutes) |
| Banner text | User-editable, default `Time to pick up 太太🐷 !!` |

## Open item

The plane image needs to exist as a file before I can import it. Save it (e.g.
`~/Downloads/united-plane.png`) and give me the path. Transparent background preferred; if
it's the white-background sticker I'll mask the white out during import.

It's third-party artwork containing United's trademarked globe — decide whether it's
committed or gitignored like `Config.secret.swift`, since the repo is public.

## Visual design

**Plane** — `Image("UnitedPlane")` from the asset catalog, `.resizable()`, aspect-fit,
`.interpolation(.high)`. The reference art already faces right, so a left→right crossing
needs no mirroring. A soft `.shadow` grounds it against whatever's behind the overlay.

**Banner** — towed on a thin catenary line off the tail, ~2.2× plane length:
- Fabric: United blue `#0033A0` with a white 1.5 pt border, subtle inner gradient
- Text: white, bold, auto-scaled to fit the banner height, one line
- Content: the user's banner text (default `Time to pick up 太太🐷 !!`)
- Ripples as it flies — see below

**Wave** — a Metal `distortionEffect` shader (`Wave.metal`, `[[stitchable]]`), available on
the macOS 14 deployment target. A travelling sine displaces each column vertically, with
amplitude ramping up toward the trailing edge so the free end whips hardest, and the text
warps with the fabric rather than sitting flat on top of it. Wavelength and amplitude scale
with banner size so it looks the same at every size setting.

*Fallback if the shader path proves fiddly in a hand-edited pbxproj:* slice the banner into
~24 vertical strips and offset each by the same sine — cheaper-looking but no Metal
dependency. I'll try the shader first and report if I fall back.

**Motion** — `TimelineView(.animation)` driving a normalized progress `t ∈ [0,1]`:
1. Fade in just off the left edge (first 6% of the crossing)
2. Traverse left→right, gentle eased ends, ~12 pt vertical bob
3. Banner trails with a ~0.35 s positional lag plus whip, so it swings when the plane bobs
4. Fade out past the right edge (last 6%), then the window closes

**Reduced motion** — when `NSWorkspace.shared.accessibilityDisplayShouldReduceMotion` is on,
skip the traversal: static centered banner, cross-faded, for 6 s. Same text, same sound.

## Sound

`FlyBySound.swift` wrapping `AVAudioPlayer` on the bundled `airplane.mp3`:
- **Rate-matched to speed** — `enableRate = true`, `rate = 5.976 / crossingDuration` clamped
  to `0.5…2.0`, so the engine note stretches or compresses with the speed setting instead of
  ending early on a slow pass
- **Panned to the plane** — a 30 Hz timer drives `player.pan` from −1 to +1 following the
  plane's normalized x, so the jet crosses your speakers with the image
- Stops and releases on completion or early dismissal
- Silent when the sound sub-toggle is off

## New settings

All in the existing ⚙ panel, in a "Fly-By Alert" section. The sub-options reveal only when
the toggle is on, so the 300 pt popover stays readable.

| Control | Type | Range / default |
|---|---|---|
| Leave-By Fly-By | checkbox | default **on** |
| Sound | checkbox | default **on** |
| Size | slider | 0.5× – 2.0×, default **1.0×** (1.0× ≈ plane spans 22% of screen width) |
| Speed | slider | 4 s – 16 s crossing, default **9 s**, labelled in seconds |
| Banner text | text field | default `Time to pick up 太太🐷 !!`, saved on submit/blur |
| Preview | button | plays the overlay immediately with current settings |

Preview uses live flight data when tracking, otherwise a demo payload. It respects the size,
speed, text, and sound settings — it's inside the enabled group, so there's no "preview while
disabled" case to handle.

## Files

| File | Change |
|---|---|
| `FlyByOverlayWindow.swift` | **new** — `NSPanel`: borderless, `.nonactivatingPanel`, clear background, `ignoresMouseEvents = true`, `level = .screenSaver`, `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]`, sized to `NSScreen.main.frame`. Singleton with a re-entrancy guard so a second trigger can't stack windows. Auto-closes on completion. |
| `FlyByOverlayView.swift` | **new** — SwiftUI: plane image, tow line, wavy banner, `TimelineView` driver |
| `FlyBySound.swift` | **new** — `AVAudioPlayer` wrapper with rate matching and position panning |
| `Wave.metal` | **new** — stitchable distortion shader for the banner ripple |
| `Assets.xcassets/UnitedPlane.imageset/` | **new** — the plane artwork |
| `airplane.mp3` | **new** — copied into the bundle as a resource |
| `Config.swift` | add `flyByEnabledKey`, `flyBySoundEnabledKey`, `flyBySizeKey`, `flyBySpeedKey`, `flyByBannerTextKey` + computed accessors, matching the existing `leaveByLeadMinutes` pattern |
| `MenuBarView.swift` | the Fly-By Alert settings section above |
| `AppState.swift` | fire the overlay inside the existing `leaveByTask` |
| `FlightMenuBar.xcodeproj/project.pbxproj` | hand-add source refs, the `.metal` source, and a Resources build phase entry for the mp3 — this project uses explicit refs, not synchronized groups |
| `README.md` | feature bullet + settings documentation |

## Trigger wiring

`AppState.refreshDriving()` already builds `leaveByTask`, which sleeps until
`arrival − drive − leadMinutes` then sends Bark + Tesla nav. The fly-by hooks in there:

```swift
leaveByTask = Task { [weak self] in
    try? await Task.sleep(...)
    guard !Task.isCancelled, self?.isTracking == true else { return }
    FlyByOverlay.shared.show(flight: ..., airport: ..., terminal: ...)  // new
    await BarkService.send(...)
    await TeslaService.shared.sendNavigation(...)
}
```

Two inherited behaviors, worth knowing:

- **Mac asleep at leave-by time** — the task resumes on wake and the fly-by fires late. I'll
  skip the overlay if it's already past arrival time; otherwise show it, since a late "you
  should have left" beats silence. The Bark push to your iPhone is the real safety net.
- **Focus / Do Not Disturb** — this is a window, not a notification, so it renders through
  Focus modes. That's the point, but it will also cut across a screen-share.

## Verification

- `xcodebuild` clean build of the Debug scheme
- Launch, hit Preview, confirm: renders over a fullscreen window, click-through (clicks land
  on the app underneath), audio pans left→right, window closes itself
- Size at 0.5× and 2.0×, speed at 4 s and 16 s — banner wave and audio rate track both
- Banner text with the CJK + emoji default renders without tofu or clipping
- Toggle off → leave-by path no longer shows it
- Reduced Motion on → static banner path
- All settings survive a relaunch

## Out of scope

- No fly-by on the T-1h arrival alert (leave-by only)
- No multi-display or cross-display flight
- No per-flight banner text — one string for all alerts

## Git

Branch `feat/leave-by-flyby-alert`, commits split as: assets, overlay window + view, sound,
settings + wiring, README. No commit to `main`.
