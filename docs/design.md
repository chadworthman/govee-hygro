# Govee hygrometer desktop widget — design

Approved 2026-12-14.

## Intent
See the three Govee hygrometers' current readings at a glance on the desk (MacBook desktop) without opening the Govee app. History stays in the app. Port to the uConsole later.

## Goals
- Native macOS desktop widget (WidgetKit) showing all three sensors: name, temperature, humidity, reading age.
- Data from Govee's cloud API (sensors upload over WiFi), refreshed ~every 15 min. Humidity changes slowly; that freshness is acceptable.
- A sensor row turns red when outside its limits.

## Non-goals
- History/graphs (the app has it).
- Our own push notifications: use the Govee app's built-in per-sensor threshold alerts.
- Live (seconds-level) readings, Bluetooth, background daemons.
- Pi/uConsole port (later; will be a small web page on the same API).

## Approaches considered
1. Bluetooth listener script + local web page — live, but needs a process running; not needed at 15-min freshness.
2. Bluetooth script + Übersicht widget — live, extra app to install.
3. **Chosen:** native WidgetKit widget fed by Govee cloud API — nothing running in the background, works away from home, native look. Mac-only (port = rewrite as a web page, which is small).

## Design
- Xcode project (XcodeGen): near-empty host app + widget extension. Settings live in a gitignored `Config.local.json` bundled into the widget at build time (API key, °C/°F, per-sensor temp/humidity min/max keyed by Govee device name). Display names come from the names already set in the Govee app. *(Builder's call: replaces a settings UI + App Group; editing limits = edit file + rebuild. Revisit if that gets annoying.)*
- Widget timeline provider calls Govee API (`/router/api/v1/user/devices`, then `/router/api/v1/device/state` per sensor), next refresh +15 min. Last good reading cached so a failed call shows stale data with its age, not blank.
- Sizes: medium (three rows) primary; small optional.
- Rate limit: ~300 calls/day vs Govee's 10,000/day.

## Inputs needed from Chad
- Govee API key (Govee Home → Profile → ⚙ → Apply for API Key).
- Sensor model number (to confirm API support).

## Left to the builder
Visual styling (semi-dark, crisp, terse), exact layout, error states.
