# FlightMenuBar

A macOS menu bar app that tracks a live flight and automatically sends GPS navigation to your Tesla when it's time to leave for the airport — so you never miss a pickup.

<p align="center">
  <img src="screenshots/demo.png" width="320" alt="FlightMenuBar showing UA733 ontime from Vancouver to Newark with live map, leave-by time, and Tesla battery percentage">
</p>

---

## Features

- **Live flight tracking** — enter any flight number and get real-time status, arrival countdown, delay info, and en-route / landed status via AeroDataBox
- **Live aircraft position** — shows the plane on a great-circle map with a heading-accurate icon, refreshed every 2 minutes via OpenSky Network
- **Driving time & leave-by reminder** — calculates drive time from your home address to the arrival airport using MapKit, and displays a "Leave by" time
- **Configurable home address** — set or update your home address any time via the ⚙ Settings panel without rebuilding the app
- **Configurable notification lead time** — choose how many minutes before leave time to be notified (0 – 30 min, default 15) via the ⚙ Settings panel
- **macOS banner notifications** — arrival alert 1 hour out and a leave-by alert fire as macOS notification banners, visible whether the popover is open or not
- **Bark push notification** — fires a push to your iPhone at exactly the right moment (T-1h for arrival, leave-by lead time for departure)
- **Tesla navigation** — sends GPS coordinates of the arrival terminal directly to your Tesla at leave-by time via the Fleet API signed-command protocol
- **Manual Tesla nav button** — tap the ⚡ bolt icon next to the leave-by time to send navigation immediately, without waiting for the auto-trigger
- **Tesla setup wizard** — in-app OAuth login, virtual key generation and hosting, partner registration, and key-add flow
- **Leave-by fly-by alert** — a United jet tows a rippling, customizable banner across the screen at leave-by time, with a synced flyby sound. Click-through and impossible to miss. Toggle it, adjust size/speed, edit the banner text, and preview it any time via the ⚙ Settings panel.
- **Auto-stop after landing** — tracking automatically stops 15 minutes after the flight lands; no manual cleanup needed
- **Menu bar countdown** — shows `✈ 2h 14m` in the menu bar with colour coding (green = on time, orange = delayed, red = >1h late)
- **Launch at Login** — one checkbox to enable, powered by `SMAppService`

---

## Requirements

| Requirement | Details |
|---|---|
| macOS | 13 Ventura or later |
| Xcode | 15 or later (to build from source) |
| [AeroDataBox API key](https://rapidapi.com/aedbx-aerodatabox) | Free tier covers personal use |
| [AeroAPI key](https://www.flightaware.com/aeroapi/portal/) (optional) | Adds live delay data — Personal tier includes $5/month free usage |
| [Bark iOS app](https://apps.apple.com/app/bark-customed-notifications/id1403753865) | For iPhone push notifications |
| Tesla account + Fleet API app | Register at [developer.tesla.com](https://developer.tesla.com) |
| A domain to host your Tesla public key | e.g. a free Vercel project |

---

## Installation

### 1. Clone the repo

```bash
git clone https://github.com/ryopang/flight-menu-bar.git
cd flight-menu-bar
```

### 2. Create your secrets file

```bash
cp FlightMenuBar/Config.secret.swift.template FlightMenuBar/Config.secret.swift
```

Open `Config.secret.swift` and fill in your values:

```swift
enum Secrets {
    static let rapidAPIKey          = "YOUR_RAPIDAPI_KEY"
    static let aeroAPIKey           = ""   // optional — FlightAware AeroAPI for live delays
    static let barkDeviceToken      = "YOUR_BARK_DEVICE_TOKEN"
    static let teslaClientID        = "YOUR_TESLA_CLIENT_ID"
    static let teslaClientSecret    = "YOUR_TESLA_CLIENT_SECRET"
    static let teslaKeyServerDomain = "yourdomain.vercel.app"
    static let homeAddress          = "YOUR_HOME_ADDRESS"  // default; overridable in-app
}
```

> `Config.secret.swift` is gitignored and will never be committed.

### 3. Build & run

Open `FlightMenuBar.xcodeproj` in Xcode, select the **FlightMenuBar** scheme, and press **⌘R**.

### 4. Grant notifications

On first launch, click the ✈ menu bar icon to open the popover — the system notification permission dialog will appear. Click **Allow**, then go to **System Settings → Notifications → FlightMenuBar** and set the alert style to **Alerts** so banners appear on screen.

---

## Setup Guide

### AeroDataBox (flight data)

1. Sign up at [RapidAPI](https://rapidapi.com/aedbx-aerodatabox)
2. Subscribe to **AeroDataBox** — the free tier is sufficient for personal use
3. Copy your API key into `Secrets.rapidAPIKey`

### FlightAware AeroAPI (optional — live delay data)

AeroDataBox sometimes has schedule-only records with no live status. With an
AeroAPI key configured, the app overlays FlightAware's live estimated arrival,
delay, and status on every lookup.

1. Sign up at the [AeroAPI portal](https://www.flightaware.com/aeroapi/portal/)
2. Choose the **Personal** tier — includes $5/month of free usage (a lookup
   costs $0.005, so personal polling stays well under the cap)
3. Copy the key into `Secrets.aeroAPIKey` (leave `""` to disable)

### Bark (iPhone push notifications)

1. Install [Bark](https://apps.apple.com/app/bark-customed-notifications/id1403753865) on your iPhone
2. Open the app — your device token is shown on the home screen
3. Copy it into `Secrets.barkDeviceToken`

### Tesla Fleet API

Tesla requires a registered developer app and a hosted public key.

#### Step 1 — Register your app

1. Go to [developer.tesla.com](https://developer.tesla.com) and create an application
2. Set **Allowed Origin** to `https://yourdomain.vercel.app/`
3. Set **Allowed Redirect URI** to `flightmenubar://auth/callback`
4. Enable the **Fleet API** scope
5. Copy the **Client ID** and **Client Secret** into `Secrets.teslaClientID` / `Secrets.teslaClientSecret`

#### Step 2 — Host your public key

The app generates a P-256 key pair. The public key must be hosted at:

```
https://yourdomain.vercel.app/.well-known/appspecific/com.tesla.3p.public-key.pem
```

In the app's Tesla setup wizard:

1. Click **Generate Key** — the PEM is shown and can be copied
2. Save it to `public/.well-known/appspecific/com.tesla.3p.public-key.pem` in your Vercel project and deploy
3. Set `Secrets.teslaKeyServerDomain = "yourdomain.vercel.app"`

#### Step 3 — Add the virtual key to your car

1. Click **Open tesla.com/_ak link** in the setup wizard — the app registers with Tesla's Fleet API backend, then opens the key-add page
2. Scan the QR code with the Tesla mobile app and tap **Add**
3. Back in the wizard, click **I've added the key ✓**

---

## Usage

1. Click the `✈` icon in the menu bar
2. Type a flight number (e.g. `UA1597`) and press **Track**
3. The app polls every 20 minutes for updates and recalculates driving time
4. At leave-by time you'll receive:
   - A macOS notification banner
   - A Bark push to your iPhone
   - Automatic GPS navigation sent to your Tesla
5. Tap the **⚡ bolt icon** next to the leave-by time to send Tesla navigation immediately
6. When the flight lands, tracking stops automatically after 15 minutes

### Settings (⚙ gear icon in the footer)

| Setting | Description |
|---|---|
| **Home Address** | The address used for driving time calculations. Enter a new address and tap Save — takes effect immediately. |
| **Leave-by Notification** | How many minutes before your leave-by time to notify you (0 – 30 min, 5-min steps). Default: 15 min. |
| **Leave-By Fly-By** | Toggle the on-screen fly-by alert on/off. Default: on. |
| **Sound** | Toggle the flyby sound effect. Default: on. |
| **Size** | Scale of the plane and banner (0.5× – 2.0×). Default: 1.0×. |
| **Speed** | Seconds to cross the screen (4 – 16 s). Default: 9 s. |
| **Banner text** | The text towed behind the plane. Default: `Time to pick up 太太🐷 !!` |
| **Preview** | Plays the fly-by immediately with the current settings, so you can check it without waiting for leave-by time. |

---

## Architecture

| File | Responsibility |
|---|---|
| `FlightMenuBarApp.swift` | App entry point, `NSApplicationDelegate` for URL scheme callbacks |
| `AppState.swift` | Central `ObservableObject`; polling timers, `leaveByTask`, `arrivalBarkTask`, `landedAutoStopTask` |
| `FlightService.swift` | AeroDataBox flight lookup + FlightAware AeroAPI live overlay + OpenSky real-time position |
| `DrivingService.swift` | MapKit driving time; reads home address from `UserDefaults` with `Secrets` fallback |
| `NotificationManager.swift` | macOS `UNUserNotificationCenter` notifications + `UNUserNotificationCenterDelegate` for foreground display |
| `TeslaService.swift` | Tesla OAuth, virtual key setup, partner registration, navigation |
| `TeslaCommandSigner.swift` | ECDH + HKDF + AES-GCM signed command protocol |
| `TeslaProto.swift` | Minimal protobuf encoder/decoder for Tesla's command wire format |
| `BarkService.swift` | Bark HTTP push to iPhone |
| `KeyManager.swift` | P-256 key generation and Keychain storage |
| `FlightMapView.swift` | MapKit great-circle route with live aircraft position |
| `MenuBarView.swift` | Main SwiftUI popover UI, settings panel, Tesla setup wizard |
| `Config.swift` | API keys, UserDefaults keys, computed helpers for `homeAddress`, `leaveByLeadMinutes`, and the fly-by settings |
| `FlyByOverlayWindow.swift` | Borderless, click-through `NSPanel` that hosts the fly-by animation above all Spaces and full-screen apps |
| `FlyByOverlayView.swift` | SwiftUI content for the fly-by: plane, tow line, and rippling banner |
| `FlyByMotion.swift` | Pure elapsed-time motion math shared by the view (drawing) and the sound (panning) |
| `FlyBySound.swift` | `AVAudioPlayer` wrapper for the flyby clip — rate-matched to the crossing speed, panned to the plane's position |

---

## Privacy

- No data is sent to any server other than AeroDataBox, OpenSky, Tesla Fleet API, and your own Bark server
- All credentials are stored in `UserDefaults` (access tokens) or the macOS Keychain (private key)
- The app has no analytics, no crash reporting, and no third-party SDKs

---

## Changelog

### v1.7.0 — 2026-07-28

**New feature: Leave-by fly-by alert**

- At leave-by time, a United jet flies across the active screen towing a rippling, dynamically-sized banner, with a synced flyby sound, on a click-through `NSPanel` that floats above every Space and full-screen app. Skipped if the alert would fire more than 10 minutes late (e.g. the Mac was asleep) — the existing Bark push remains the fallback in that case. Respects Reduce Motion (static cross-fade instead of the crossing animation).
- New Settings controls, reorganized into **Trip** and **Fly-By Alert** sections with a collapsible **Customize** disclosure so the panel stays uncluttered: on/off toggle, sound toggle, size (0.5×–2.0×), speed (4–16 s crossing), an editable banner text field (with an accessibility label), and a **Preview** button — click it again while the plane is flying to stop the preview early.
- Banner width and font size are derived from the actual banner text, not a fixed size, so short and long messages both fit naturally.

**Fixed: animation stutter on the first fly-by of each launch**

- The plane's first frame stalled ~600–1000ms before settling into a smooth 60fps crossing — traced to three one-time setup costs that were being paid live: creating a fresh `NSPanel` and `NSHostingView` on every trigger (both now created once and reused), and `AVAudioPlayer`'s first-ever playback engaging the audio hardware output route. A `warmUp()` pass now silently pays all three costs ~1s after launch, invisibly, so the first real fly-by is smooth from frame one.
- The banner's gradient and text are now rendered to a single cached image instead of being rebuilt as live CoreText content in all 90 wave strips on every animation frame.
- Fixed the wave animation clipping the top/bottom of the banner's curve at high amplitude.

### v1.6.1 — 2026-07-28

- **Fix: wrong flight shown when a flight number is reused for a later, unrelated leg the same day.** Airlines sometimes reuse a flight number for a second leg later in the day (e.g. `UA1149` flying SFO→EWR in the morning and, separately, EWR→LAS in the afternoon). Once the tracked flight ran late enough, its scheduled departure could end up clock-wise farther from "now" than the unrelated later flight's departure — so the app silently started tracking the wrong flight, showing mismatched airports, arrival time, and drive time. `pickBestFlight` now prefers whichever candidate is actually in progress (its best-known departure→arrival window contains the current time) before falling back to nearest-scheduled-time. The originally resolved flight instance is also pinned for the life of a tracking session so later polls can't drift onto a different leg.
- **Fix: map and drive-time destination could go stale.** `refreshFlight()` (the 20-minute poll) updated the arrival time and status but never refreshed the departure airport, coordinates, or IATA code — only the initial lookup did. Now refreshed on every poll.

### v1.6.0 — 2026-07-11

- **UI redesign: arrival time as hero** — the arrival time (e.g. "7:08 PM") is now displayed prominently as a large bold element, with the date shown as a small tertiary label above it. Countdown and on-time status appear together on a compact line below.
- **Settings panel cleanup** — section labels use small uppercase caps, the redundant "Current:" address line is removed, and the leave-by stepper is a single compact inline row. Much less visual clutter.

### v1.5.0 — 2026-07-06

- **Configurable home address** — set your home address in the new ⚙ Settings panel (footer gear icon) without editing code. Clears the geocode cache and re-fetches driving time immediately.
- **Configurable notification lead time** — choose 0 – 30 min (5-min steps) for how early to be notified before leave-by time. Default 15 min. Updates the pending Mac notification live when changed.
- **Fix: notifications not showing** — `UNUserNotificationCenterDelegate` was not set, causing macOS to silently suppress banners while the app was running (an LSUIElement menu bar app is always "running"). Added delegate with `willPresent` returning `.banner + .sound`. Also added a first-launch authorization check with a note to set alert style to **Alerts** in System Settings.
- **Fix: Bark push firing on every 20-minute poll** — the T-1h Bark push was sent immediately each time the flight was refreshed, not at T-1h. Moved it to `AppState.arrivalBarkTask`, a one-shot `Task` that fires exactly once at T-1h and self-cancels.
- **Auto-stop after landing** — when flight status becomes "Landed" or "Arrived", a `landedAutoStopTask` stops tracking automatically 15 minutes later. Status message updates to "Landed — auto-stopping tracking in 15 min".
- **New app icon** — deep navy → rich blue gradient squircle with a white commercial jet silhouette at landing-approach angle.

### v1.4.0 — 2026-07-04
- **Fix: live position showed the wrong aircraft.** OpenSky has no server-side callsign filter — the app was reading the first of ~11,000 returned aircraft. Now matches the callsign client-side, and derives the ICAO callsign (e.g. `UAL2301`) from airline data when AeroDataBox omits one.
- **Fix: repeated "arriving soon" notifications.** Polling in the final hour re-fired the arrival notification and Bark push every 20 minutes; now deduplicated, re-firing only if the arrival time actually changes.
- **Perf:** seconds countdown moved to `TimelineView` so the popover (including the map) no longer re-renders every second; date formatters cached; great-circle route computed once per route instead of per frame.
- **Privacy:** home address moved out of source into the gitignored secrets file (`Secrets.homeAddress`).
- OpenSky polling reduced to 2 min (anonymous rate limit is ~100 requests/day); failed flight refreshes now actually retry after 5 min.

### v1.3.0 — 2026-07-04
- **Flight map always visible** — the map now shows the route as soon as a flight is tracked, even before departure. Fixes cases where AeroDataBox omits airport coordinates by falling back to a built-in IATA dictionary (35 major US airports) then CLGeocoder.
- **Tesla battery %** — charging level appears next to "Tesla ready" in the footer (green/orange/red color coding). Fetched on connect and refreshed every 5 minutes while tracking.

### v1.2.0 — 2026-07-04
- **FlightAware AeroAPI integration** — live estimated arrival, real delay minutes, and accurate status (Delayed, En Route, Landed) overlay on top of AeroDataBox. Falls back gracefully when no key is configured.
- Fix: no longer shows a false "On time" badge when the API only has schedule-only data; shows "Scheduled time — no live updates yet" instead.

### v1.1.0 — 2026-07-01
- Aircraft heading now computed from departure airport → current GPS position (great-circle bearing), replacing the unreliable OpenSky `true_track` field which is frequently null.
- Tesla partner account registration (`POST /api/1/partner_accounts`) wired in before opening the `_ak` virtual key link — fixes "Unable to Grant Third-Party Access" error on first Tesla setup.
- Manual Tesla navigation button added next to the leave-by time.
- Bark leave-by notification fires at leave-by time (−15 min buffer before arrival).

### v1.0.0 — 2026-06-15
- Initial release: flight tracking, live map, driving time, leave-by alarm, Tesla navigation, Bark push, Launch at Login.

---

## Credits

The United 767 illustration used in the fly-by alert is by [PilotDecals](https://www.redbubble.com/people/PilotDecal).

## License

MIT — do whatever you want with it.
