# Govee Hygrometer Desktop Widget Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A macOS desktop widget showing the three Govee hygrometers' temperature, humidity and reading age, refreshed from Govee's cloud API about every 15 minutes, with out-of-limit rows in red.

**Architecture:** All logic lives in a local Swift package `GoveeKit` (API client, parsing, limits, formatting), unit-tested with `swift test` against recorded JSON fixtures. An XcodeGen-generated project wraps it in a near-empty host app plus a WidgetKit extension whose timeline provider calls `GoveeKit` and schedules the next refresh 15 minutes out.

**Tech Stack:** Swift 6.4, SwiftUI, WidgetKit, XcodeGen (`/opt/homebrew/bin/xcodegen`), Xcode 27.2, signing identity "Apple Development: chadworthman@gmail.com".

**Spec:** `docs/design.md`

## Global Constraints

- No third-party Swift dependencies; Foundation/SwiftUI/WidgetKit only.
- API key never committed: `Config.local.json` is gitignored; a committed `Config.example.json` documents the shape.
- Govee API base `https://openapi.api.govee.com`, header `Govee-API-Key: <key>`.
- Refresh policy: `.after(now + 15 min)`.
- Copy is terse: rows read `Name  21.4°  43%  4m`. No labels or explanations.
- Commits as `chadworthman <chadworthman@gmail.com>`.

## Review Focus

1. **Temperature unit from the API** — Govee's `sensorTemperature` may arrive in °F regardless of app setting; a 70.5 shown as °C would be wrong. Pinned by the fixture test in Task 2 using real recorded values.
2. **One sensor offline / missing from the state response** — the other two must still render; the missing one shows its last cached value with its age, greyed. Task 3 test.
3. **Network failure or HTTP 429/401** — widget shows the cached readings with ages, plus a tiny `!` marker; never blank. Task 3 test.
4. **Device name in config doesn't match any sensor** (typo, rename in Govee app) — limits silently don't apply; rows still render with no red. Task 4 test.
5. **Non-thermometer devices on the account** (lights, plugs) — filtered out by device type, not shown. Task 2 test.

---

### Task 1: Record real API responses (blocked on Chad's API key)

**Files:**
- Create: `.gitignore` (`Config.local.json`, `build/`, `*.xcodeproj`, `.build/`)
- Create: `Config.example.json`
- Create: `GoveeKit/Tests/GoveeKitTests/Fixtures/devices.json`, `state-<sku>.json` (one per distinct model)

- [ ] **Step 1:** Chad writes `Config.local.json`: `{"apiKey":"…","unit":"C","limits":{"<Govee device name>":{"tempMin":15,"tempMax":27,"humMin":30,"humMax":60}}}`. `Config.example.json` is the same with a placeholder key.
- [ ] **Step 2:** `curl -s -H "Govee-API-Key: $KEY" https://openapi.api.govee.com/router/api/v1/user/devices` → save to `devices.json`. Expected: three entries with `type` `devices.types.thermometer` (or similar) and capabilities including `sensorTemperature` and `sensorHumidity`. If absent, STOP and report: the model isn't API-supported and the approach changes.
- [ ] **Step 3:** For one sensor: `POST /router/api/v1/device/state` with body `{"requestId":"1","payload":{"sku":"<sku>","device":"<device>"}}` → save `state-<sku>.json`. Compare its temperature value with the Govee app at the same moment and record the unit in a comment in the test file of Task 2.
- [ ] **Step 4:** Commit fixtures (scrub the device MAC-style IDs to fake but well-formed values first).

### Task 2: GoveeKit models and parsing

**Files:**
- Create: `GoveeKit/Package.swift` (library `GoveeKit`, macOS 15+)
- Create: `GoveeKit/Sources/GoveeKit/Models.swift`, `Parsing.swift`
- Test: `GoveeKit/Tests/GoveeKitTests/ParsingTests.swift`

**Interfaces:**
- Produces:
  - `struct Sensor: Codable, Hashable { let sku: String; let device: String; let name: String }`
  - `struct Reading: Codable, Equatable { let sensor: Sensor; let tempC: Double; let humidity: Double; let fetchedAt: Date }`
  - `func parseSensors(_ data: Data) throws -> [Sensor]` (thermometers only)
  - `func parseReading(_ data: Data, sensor: Sensor, at: Date) throws -> Reading` (always normalised to °C)

- [ ] **Step 1: Failing tests:** `test_parseSensors_returnsOnlyThermometers` (fixture → count == 3, names match the fixture); `test_parseReading_normalisesToCelsius` (fixture → `tempC` within 0.1 of the value recorded in Task 1 Step 3, `humidity` equal to the fixture's); `test_parseReading_missingCapability_throws`.
- [ ] **Step 2:** `cd GoveeKit && swift test` → FAIL (symbols undefined).
- [ ] **Step 3:** Implement with `JSONDecoder`/`JSONSerialization`; locate values by capability `instance` name, not array index.
- [ ] **Step 4:** `swift test` → PASS.
- [ ] **Step 5:** Commit `feat: GoveeKit parsing`.

### Task 3: API client with cache fallback

**Files:**
- Create: `GoveeKit/Sources/GoveeKit/Client.swift`, `Cache.swift`
- Test: `GoveeKit/Tests/GoveeKitTests/ClientTests.swift`

**Interfaces:**
- Consumes: Task 2 types and parsers.
- Produces:
  - `protocol Transport: Sendable { func send(_ req: URLRequest) async throws -> (Data, HTTPURLResponse) }` (+ `URLSessionTransport`)
  - `struct Snapshot: Codable, Equatable { let readings: [Reading]; let error: Bool }`
  - `final class GoveeClient { init(apiKey: String, transport: Transport, cache: ReadingCache, now: @escaping () -> Date) ; func snapshot() async -> Snapshot }`
  - `ReadingCache`: last good `Reading` per `Sensor.device`, persisted as JSON in `UserDefaults` (suite injectable for tests).

- [ ] **Step 1: Failing tests** (stub `Transport` serving fixtures): `test_snapshot_allOK` (3 readings, `error == false`); `test_snapshot_oneSensorFails_usesCachedForThatOne` (2 fresh + 1 with older `fetchedAt`, `error == true`); `test_snapshot_networkDown_returnsAllCached` (cached readings, `error == true`); `test_snapshot_401_noCache_returnsEmptyWithError`.
- [ ] **Step 2:** `swift test` → FAIL.
- [ ] **Step 3:** Implement. Cache the device list too, so state calls still go out if `/user/devices` fails. State calls run concurrently (`withTaskGroup`).
- [ ] **Step 4:** `swift test` → PASS.
- [ ] **Step 5:** Commit `feat: Govee client with cache fallback`.

### Task 4: Config, limits and row formatting

**Files:**
- Create: `GoveeKit/Sources/GoveeKit/Config.swift`, `Row.swift`
- Test: `GoveeKit/Tests/GoveeKitTests/RowTests.swift`

**Interfaces:**
- Produces:
  - `struct Config: Decodable { let apiKey: String; let unit: TempUnit; let limits: [String: Limits] }`, `enum TempUnit: String { case C, F }`, `struct Limits: Decodable { let tempMin, tempMax, humMin, humMax: Double? }`
  - `struct Row: Equatable { let name: String; let temp: String; let humidity: String; let age: String; let alert: Bool; let stale: Bool }`
  - `func rows(from: Snapshot, config: Config, now: Date) -> [Row]` sorted by name.

- [ ] **Step 1: Failing tests:** `test_row_formatsCelsius` (21.43°C → `"21.4°"`, 43.2% → `"43%"`); `test_row_formatsFahrenheit` (21.43°C, unit F → `"70.6°"`); `test_row_age` (4 min → `"4m"`, 75 min → `"1h"`, <1 min → `"now"`); `test_row_alertWhenAboveHumMax` (humMax 60, humidity 61 → `alert == true`); `test_row_noLimitsForName_noAlert`; `test_row_staleAfter30min` (fetchedAt 31 min ago → `stale == true`).
- [ ] **Step 2:** `swift test` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `swift test` → PASS.
- [ ] **Step 5:** Commit `feat: rows, limits, formatting`.

### Task 5: App + widget, build and install

**Files:**
- Create: `project.yml` (XcodeGen: targets `GoveeHygro` app and `GoveeHygroWidget` app-extension, both macOS 15, sandbox + outgoing network client entitlement on the widget, local package dependency `GoveeKit`, `Config.local.json` as a widget resource; signing team from the Apple Development identity, automatic signing)
- Create: `App/GoveeHygroApp.swift` (one small window: "Add the widget from the desktop: right-click → Edit Widgets.")
- Create: `Widget/HygroWidget.swift` (`TimelineProvider` + bundle), `Widget/HygroView.swift`

- [ ] **Step 1:** `TimelineProvider.getTimeline` loads `Config` from the bundle, calls `GoveeClient.snapshot()`, builds one entry with `rows(...)`, policy `.after(now + 15*60)`. `placeholder` uses three fake rows.
- [ ] **Step 2:** View for `.systemMedium` (and `.systemSmall`: name + humidity only): monospaced digits, one row per sensor, name in accent orange, alert rows red, stale rows dimmed, `!` in the corner when `snapshot.error`. Semi-dark container background, not black; follows system light/dark.
- [ ] **Step 3:** `xcodegen generate && xcodebuild -scheme GoveeHygro -configuration Release -derivedDataPath build build` → `** BUILD SUCCEEDED **`.
- [ ] **Step 4:** Copy `build/Build/Products/Release/GoveeHygro.app` to `/Applications`, launch once, add the medium widget to the desktop. Expected: three rows matching the Govee app within ±0.2° and ±1%. Screenshot (`screencapture -x`) for Chad.
- [ ] **Step 5:** Commit `feat: desktop widget`.
