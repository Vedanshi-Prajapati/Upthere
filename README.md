<p align="center">
  <img src="docs/logo.png" width="100" height="100" alt="UpThere Logo" style="border-radius: 22px;">
</p>

<h1 align="center">UpThere</h1>

<p align="center">
  An iOS weather application built with SwiftUI, Apple WeatherKit, and deterministic forecast intelligence.
</p>

<p align="center">
  <a href="https://github.com/Vedanshi-Prajapati/Upthere/actions/workflows/ci.yml"><img src="https://github.com/Vedanshi-Prajapati/Upthere/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://swift.org"><img src="https://img.shields.io/badge/Swift-6.0-orange?logo=swift&logoColor=white" alt="Swift 6.0"></a>
  <a href="https://developer.apple.com/ios/"><img src="https://img.shields.io/badge/iOS-26.0%2B-blue?logo=apple&logoColor=white" alt="iOS 26.0+"></a>
  <a href="https://developer.apple.com/xcode/swiftui/"><img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-purple?logo=swift&logoColor=white" alt="SwiftUI"></a>
  <img src="https://img.shields.io/badge/Localization-EN%20%7C%20HI-teal" alt="English and Hindi">
  <img src="https://img.shields.io/badge/Tests-152%20Unit%20%C2%B7%2010%20UI-brightgreen" alt="Tests">
  <img src="https://img.shields.io/badge/SwiftLint-0%20Violations-brightgreen" alt="SwiftLint">
</p>

---

## Overview

Most weather apps show raw numbers—pressures, percentages, and hourly tables—and leave you to figure out what they mean for your day. **UpThere** turns hourly telemetry into plain-language, deterministic insights: pinpointing when rain starts and stops, scoring the best window to go outside, flagging UV peaks, and tracking temperature swings.

Built natively for **iOS 26+** with **Swift 6** strict concurrency (`SWIFT_STRICT_CONCURRENCY = complete`), UpThere pairs on-device forecast algorithms with flat geometric SwiftUI vector sky landscapes, typography-first hierarchy, bilingual localization (English & Hindi), and deep system integration across Widgets, Live Activities, Control Center, Siri Shortcuts, and Spotlight.

> [!NOTE]
> **Why iOS 26.0+ Only?**
> Targeting iOS 26.0+ exclusively removes runtime availability branching (`if #available(...)`) so the codebase can rely cleanly on Swift 6 concurrency, `@Observable` state models, `.glass` / `.glassProminent` Liquid Glass controls, modern MapKit address representations, Control Center widgets, Live Activities, and App Intents.

---

## Screenshots

UpThere uses a unified dark atmospheric appearance (`.preferredColorScheme(.dark)`) tuned for sky rendering and WCAG AA contrast across every screen and Dynamic Type scale.

### Core Screens

| Home | Forecast | Insights | Settings |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/home-dark.png" width="180" alt="Home Screen"> | <img src="docs/screenshots/forecast.png" width="180" alt="Forecast Screen"> | <img src="docs/screenshots/insights.png" width="180" alt="Insights Screen"> | <img src="docs/screenshots/settings.png" width="180" alt="Settings Screen"> |

### Adaptability & WidgetKit

| Dynamic Type (Extra Small) | Dynamic Type (Accessibility XL) | WidgetKit (Medium) |
| :---: | :---: | :---: |
| <img src="docs/screenshots/home-small.png" width="180" alt="Dynamic Type Extra Small"> | <img src="docs/screenshots/home-large.png" width="180" alt="Dynamic Type Accessibility XL"> | <img src="docs/screenshots/widget.png" width="280" alt="WidgetKit Medium Widget"> |

---

## Key Features

### Weather Experience & Accessibility
- **Geometric Vector Sky Landscapes**: Pure SwiftUI vector scenes (`SkyBackgroundView`, `SkyVectorShapes`, `SkyScene`, `SkyScenePalette`) rendering layered sky gradients, soft flat-bottomed clouds, concentric glow rings, celestial discs, and faceted snow-capped mountain silhouettes adapted across all 10 weather scenes.
- **Typography-First Hero & Interactive Forecasts**: Clean temperature-led hero (`ScaledHeroTemperature`), interactive `HourlyCard` selection and alignment in `ForecastView`, and standardized range bars across 10-day forecasts.
- **Interactive Temperature Curve**: Monotonic cubic-smoothed `TemperatureLineChart` with touch scrubbing to inspect exact hourly temperatures.
- **Dark-Frosted Cards & Liquid Glass**: Combines tinted `.ultraThinMaterial` cards (`WeatherCard` in `AppTheme`) with native `.glass` / `.glassProminent` controls (`TrackRainButton`) and a dark-tinted floating tab bar, respecting Reduce Motion, Reduce Transparency, and WCAG AA contrast.

### Deterministic Forecast Intelligence (`InsightEngine`)
All insights are computed deterministically on-device from `[HourlyWeather]` slices—no cloud inference or ML black boxes:
- `rainWindow`: Computes rain onset, cessation, peak probability hour, and accumulated precipitation.
- `bestOutdoorWindow`: Scores sliding 3-hour windows by penalizing rain probability (up to -80 pts), temperature deviation from 18–25°C, wind above 20 km/h, and UV above 7.
- `temperatureTrend`: Tracks diurnal highs, lows, and peak inflection windows.
- `strongestWind`, `peakUV`, and `cloudChange`: Surfaces gust peaks, UV boundaries, and clearing or incoming fronts.
- **Commute Weather Planner**: `CommutePlanner` (`MapKitRouteProvider`, `CommuteWeatherEvaluator`, `CommutePlannerCard`) in `InsightsView` computes multi-leg travel ETAs and evaluates route-segment rain, wind, and temperature conditions for saved destinations.
- **Extended Outlooks**: 24-hour continuous hourly forecast and 10-day daily outlook with range bars and precipitation charts.

### Locations, Preferences & Localization
- **City Search & Management**: Debounced `MKLocalSearch` powered city lookup (`CitySearchService`), saved list reordering, swipe deletion, and pinned live location.
- **Proximity Deduplication**: 5 km distance threshold (`CLLocation.distance`) prevents duplicate entries for the same metro area.
- **Reactive Units**: `@Observable` `UnitPreferences` for temperature (`°C` / `°F`), wind speed (`km/h` / `mph` / `m/s` / `kn`), and precipitation (`mm` / `in`) injected via the SwiftUI Environment.
- **Bilingual Localization**: Complete **English** and **Hindi (`hi`)** translations across both the app (`Upthere/Localizable.xcstrings`) and widget extension (`UpthereWidgets/Localizable.xcstrings`).
- **Graceful Fallbacks**: Falls back deterministically to Ghaziabad when location permission is denied or times out, with non-blocking status banners.

### Native iOS Integrations
- **WidgetKit**: Home Screen and Lock Screen widgets across `.systemSmall`, `.systemMedium`, `.systemLarge`, `.accessoryCircular`, `.accessoryRectangular`, and `.accessoryInline`.
- **Live Activities & Dynamic Island**: Rain onset countdown and intensity tracking (`RainStartActivityWidget`, `RainActivityManager`), toggled via `TrackRainButton` or Siri.
- **Control Center**: Quick weather launcher and severe weather alert toggle (`ControlWidget`).
- **App Shortcuts & Siri**: `CheckWeatherIntent`, `OpenLocationIntent`, `ToggleSevereAlertsIntent`, and `TrackRainIntent` (`UpthereShortcuts`).
- **Background Refresh (`BGAppRefreshTask`)**: `BackgroundWeatherRefreshManager` schedules periodic background refreshes (`$(PRODUCT_BUNDLE_IDENTIFIER).weatherRefresh` in `Shared/Upthere-Info.plist`) to update cached forecasts, widgets, Spotlight entries, Live Activities, and rain/severe notifications.
- **CoreSpotlight**: Indexes current weather and saved cities into iOS Search via `CSSearchableItem`, toggleable in Settings.

---

## Architecture

UpThere separates **Presentation**, **Domain**, **Data**, and **Platform & Extensions** layers with protocol-driven boundaries and `@MainActor` isolation on UI state.

```mermaid
graph TD
    subgraph Presentation ["Presentation Layer (SwiftUI & ViewModels)"]
        UI[Views: HomeView, ForecastView, InsightsView, LocationsView, SettingsView]
        VM[ViewModels: HomeViewModel, CitySearchViewModel, SettingsViewModel @Observable]
        UI -->|Binds to state| VM
    end

    subgraph Domain ["Domain Layer (Business Logic & Models)"]
        UC[GetWeatherUseCase]
        RC[WeatherRefreshCoordinator @MainActor]
        IE[InsightEngine & RainActivityStateCalculator]
        DM[Models: Weather, HourlyWeather, LocationStatus, SavedLocation]
        VM -->|Executes| UC
        VM -->|Delegates refresh side effects| RC
        VM -->|Evaluates forecast metrics| IE
    end

    subgraph Data ["Data Layer (Repositories & Persistence)"]
        RP[WeatherRepository Protocol]
        WR[WeatherKitWeatherRepository]
        MR[MockWeatherRepository]
        LS[LocationService & FileLocationStore]
        LM[SavedLocationsManager]
        CM[WeatherCacheManager]
        UC -->|Queries interface| RP
        RP -->|Production| WR
        RP -->|Offline / Testing| MR
        WR -->|Apple API| WK[WeatherService / CoreLocation]
        WR -->|Caches to| CM
        LM -->|Persists to| LS
    end

    subgraph Platform ["Platform & Extensions Layer"]
        WID[WidgetKit, ControlWidget & Live Activities: UpthereWidgets]
        WSS[WidgetSnapshotStore]
        SI[SpotlightService & CSSearchableItem]
        RAM[RainActivityManager]
        AI[App Intents: CheckWeather, OpenLocation, ToggleSevereAlerts, TrackRain]
        AG[AppGroup Shared Storage]
        RC -->|Writes snapshot| WSS
        RC -->|Indexes search| SI
        RC -->|Updates Live Activity| RAM
        WID -->|Reads snapshot| WSS
        AI -->|Invokes loader| WR
        WSS -->|Shares via| AG
    end
```

### Project Structure

```text
Upthere/
├── Upthere/
│   ├── App/                 # AppContainer, AppTheme, UnitPreferences, WeatherFormatter
│   ├── Domain/              # InsightEngine, CommutePlanner, UseCases, RefreshCoordinator, Models
│   ├── Data/                # WeatherKit & Mock repositories, LocationService, LocationStore, Cache, Notifications
│   ├── Features/            # Home, Forecast, Insights, Locations, Settings, Shared UI & Sky Canvas
│   └── Platform/            # App Intents, Shortcuts, SpotlightService, Signposts
├── Shared/                  # AppGroup, WeatherModels, WeatherDomainMapping, WeatherKitMapping, Upthere-Info.plist, WidgetSnapshotStore, Live Activity attributes
├── UpthereWidgets/          # Home/Lock widgets, Control Center controls, Rain Live Activity UI
├── UpthereTests/            # 22 Swift Testing suites (152 unit tests) + Support test doubles
├── UpthereUITests/          # 10 XCTest UI, accessibility, Dynamic Type, and performance tests
├── scripts/                 # Contrast auditing and simulator screenshot helpers
└── .github/                 # CI workflow (ci.yml) and simulator selector script
```

### Technical Highlights
- **Repository Abstraction**: Production code talks to `WeatherRepository`; `MockWeatherRepository` enables deterministic offline development and testing without WeatherKit signing.
- **State & Concurrency**: `@Observable` ViewModels on `@MainActor`, `AsyncStream<CLLocation>` bridging CoreLocation delegates, and structured `Task` cancellation for rapid refreshes and city switches.
- **Cache & Persistence**: `WeatherCacheManager` keeps JSON snapshots fresh for 30 minutes and readable as stale offline fallbacks for up to 24 hours; `FileLocationStore` stores saved locations in `Application Support/Upthere/` with schema versioning and `UserDefaults` migration.

---

## Testing & CI

### Verified Test Coverage

All **152 unit tests across 22 suites** pass using Apple's Swift Testing framework (`@Suite`, `@Test`, `#expect`), alongside **10 UI/performance/accessibility tests** in `UpthereUITests` and **0 SwiftLint violations** across 120 Swift files.

| Suite | Tests | Key Areas Covered |
| :--- | :---: | :--- |
| **Settings Tests** | **15** | `ToggleSevereAlertsIntent`, `SettingsViewModel` preferences & bundle version, Spotlight toggle, `SavedLocationsManager` pinning/reordering/dedup, and `AppGroup` migration. |
| **HomeViewModel Concurrency & Caching Tests** | **12** | Request ordering, city switching during fetches, refresh retention, debouncing, tab switch cache hits, stale response dropping, and delayed geocoding updates. |
| **WeatherMapping Tests** | **12** | Decoding failures, partial forecasts, condition codes, unit conversions (`km/h`/`mph`/`m/s`/`kn`), current-hour retention, midnight timestamps, expired alerts, and `WeatherFormatter`. |
| **Rain Activity State Tests** | **10** | Rain onset/cessation, accumulation-based intensity, sliding windows, and Live Activity `ContentState` mapping. |
| **HomeViewModel Tests** | **9** | First-launch location states, Ghaziabad permission fallback, permission revocation recovery, offline caches, API timeouts, and authorization errors. |
| **IntentWeatherLoader Tests** | **9** | Intent location resolution (`nil`, `current`, custom city), dual-key cache fallback, `WeatherUnavailableError`, and dialog snippets. |
| **InsightEngine Tests** | **8** | Contiguous rain windows with 1-hour cessation, daylight outdoor comfort scoring, temperature trends, peak UV, and cloud change detection. |
| **WidgetSnapshot Tests** | **8** | Snapshot JSON round-trip, fresh/stale/empty widget timeline entries, and missing snapshot handling. |
| **Notification Tests** | **7** | Severe alert deduplication, immediate rain alert deduplication within 15 minutes, rain alert scheduling/cancellation, and toggle gating. |
| **WeatherRefreshCoordinator Tests** | **7** | Single-run side effects, widget timeline reloads, fallback/non-home city suppression, Spotlight bypass, and error tolerance. |
| **Cache Tests** | **6** | City-isolated cache keys, 24-hour expiration enforcement, and cached fallbacks for `CheckWeatherIntent` and `TrackRainIntent`. |
| **CommutePlanner Tests** | **6** | Departure window scoring, precipitation penalties, commute conditions, and `RouteProviding` integration. |
| **HomeInsights Tests** | **6** | Rain windows, dry-day states, `HomeInsights` caching, time-based recomputation, unit changes, and invalidation. |
| **CommutePlannerViewModel Tests** | **5** | Multi-leg per-waypoint `CommuteWeatherEvaluator` verdicts, destination route evaluation, route errors, and selection clearing. |
| **City Search Tests** | **5** | Input debouncing, in-flight cancellation, and regional duplicate filtering. |
| **LocationService Tests** | **5** | 4-second timeout enforcement, reverse-geocoding immutability, request generation counters, and coordinate validation. |
| **LocationStatus Tests** | **5** | Banner copy and actions for `.denied`, `.timedOut`, `.savedCity`, and `.live`. |
| **WCAG AA Contrast Verification** | **4** | Real `SkyScenePalette` scrim and card luminance checks across all 10 weather scenes and `AppTheme` tokens. |
| **Sky Background Tests** | **4** | `SkyScene` mapping, flat vector palette hex stops, three-peak geometry, and WCAG AA contrast across all 10 scenes. |
| **BackgroundRefresh Tests** | **4** | `BGAppRefreshTask` scheduling/registration, selected vs. current location fetching, coordinator refresh, and retry rescheduling on failure. |
| **Location Store Tests** | **3** | `FileLocationStore` schema versioning, persistence round-trip, and legacy `UserDefaults` migration. |
| **Spotlight Tests** | **2** | `SpotlightService` identifier resolution and `LocationEntityQuery` fetching. |
| **Total Unit Tests** | **152** | **22 Suites — 100% Passing** |

**UI Tests (`UpthereUITests` — 10 tests):** Cold launch performance (`XCTApplicationLaunchMetric`), 5-tab navigation, widget snapshot disk output, hero frame layout, idle Clear & Rain CPU benchmarks (`XCTCPUMetric`), Dynamic Type XXXL rendering, VoiceOver label coverage, and sky background presence across all tabs.

### Continuous Integration

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs on `xcode-27` runners:
- **On PRs to `main`**: SwiftLint, Unit tests (`SWIFT_TREAT_WARNINGS_AS_ERRORS=YES`), Release builds (app + widgets), and a cold-launch UI Smoke Test.
- **On Push to `main`**: All PR checks plus the full 10-test `UpthereUITests` suite and Release archive verification (`xcodebuild archive`).
- **Nightly (`schedule`)**: Full `UpthereUITests` suite on a separate concurrency group so scheduled runs never cancel push builds.

---

## Getting Started

### Prerequisites
- **macOS**: macOS 15.0+ (verified on macOS 27.0)
- **Xcode**: Xcode 27.0+ (project format `objectVersion = 110`, `CreatedOnToolsVersion = 27.0`)
- **Simulator / Device**: iOS 26.0+ Simulator or physical device

### Opening in Xcode
1. Clone and open the project:
   ```bash
   git clone https://github.com/Vedanshi-Prajapati/Upthere.git
   cd Upthere
   open Upthere.xcodeproj
   ```
2. Select the `Upthere` scheme and an iOS 26.0+ / 27.0+ Simulator.
3. Press `Cmd + R` to build and run.

### Live WeatherKit vs. Offline Mock Mode
- **Live WeatherKit Data**: Requires an active Apple Developer account and bundle provisioning with the `com.apple.developer.weatherkit` entitlement (`Upthere/Upthere.entitlements`).
- **Offline / Simulator Mode**: No code changes or developer signing needed—pass `-useMockRepository` (handled in `Upthere/App/AppContainer.swift`) to use `MockWeatherRepository`. Supported `DEBUG` launch flags:
  - `-useMockRepository` — load deterministic synthetic weather
  - `-disableSplash` — skip the splash screen transition
  - `-disablePermission` — suppress the initial location permission sheet
  - `-initialTab <home|forecast|insights|locations|settings>` — launch directly on a tab
  - `-skyScene <clearDay|clearNight|partlyCloudyDay|partlyCloudyNight|cloudy|fog|haze|rain|thunderstorm|snow>` — override the background sky scene

### Building & Testing via Terminal

```bash
# Build for generic iOS Simulator
xcodebuild build \
  -scheme Upthere \
  -destination 'generic/platform=iOS Simulator'

# Run all 152 unit tests on the booted simulator
xcodebuild test \
  -scheme Upthere \
  -destination "platform=iOS Simulator,id=booted" \
  -only-testing:UpthereTests

# Run all 10 UI tests on the booted simulator
xcodebuild test \
  -scheme Upthere \
  -destination "platform=iOS Simulator,id=booted" \
  -only-testing:UpthereUITests

# Run SwiftLint
swiftlint lint --no-cache
```

To target an available iPhone simulator automatically without booting one first:

```bash
DEVICE_ID=$(python3 .github/scripts/select_simulator.py)
xcodebuild test \
  -scheme Upthere \
  -destination "id=$DEVICE_ID" \
  -only-testing:UpthereTests
```

---

## Limitations

- **Background Refresh Cadence**: `BackgroundWeatherRefreshManager` schedules periodic `BGAppRefreshTask` runs (`30`-minute earliest begin interval), while actual wakeups are governed by iOS system heuristics (usage patterns, battery level, and Low Power Mode).
- **WeatherKit Entitlement**: Real-time meteorological fetching requires an Apple Developer account provisioned with `com.apple.developer.weatherkit`.
- **Forecast Horizon**: Displays up to 24 hourly intervals and a 10-day daily outlook based on Apple `WeatherService` limits.
- **Geocoding Availability**: City search and geocoding rely on Apple MapKit network services (`MKLocalSearch` and `MKReverseGeocodingRequest`).

---

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
