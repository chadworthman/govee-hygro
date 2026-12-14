# Hygro

A macOS desktop widget for Govee WiFi hygrometers. Live-ish temperature and humidity without opening the Govee app, with a 7-day humidity graph. Built for keeping acoustic guitars out of trouble.

![Medium, large and extra-large widgets](docs/widget-preview.png)

- Readings from Govee's cloud API every 15 minutes (humidity doesn't move fast).
- Per-sensor ranges: green is ideal, yellow is a warning, red is an alert.
- Flags sensors that go offline.
- Records its own history, since the API has none. Can backfill a week from the Govee app's CSV export.
- Small, medium, large and extra-large sizes.

## Requirements

- macOS 15+, Xcode, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)
- An Apple Development signing certificate (a free personal team works)
- A Govee API key: Govee Home app → Profile → ⚙ → Apply for API Key
- A thermometer Govee's API supports, such as the H5179

## Setup

```sh
cp Config.example.json Config.local.json   # add your API key and sensors
scripts/install.sh                          # builds, installs to /Applications
```

Then right-click the desktop → **Edit Widgets** → **Hygro**.

`Config.local.json` is gitignored and keyed by the device names you set in the Govee app:

```json
{
  "apiKey": "YOUR-GOVEE-API-KEY",
  "unit": "C",
  "sensors": {
    "Wifi Thermo - 214e": { "icon": "🎸", "image": "214e", "tilt": 45,
                            "humMin": 40, "humMax": 60, "humWarnMin": 45, "humWarnMax": 55 }
  }
}
```

| Key | Meaning |
|---|---|
| `unit` | `C` or `F`. Temperature limits use the same unit. |
| `icon` | Emoji shown when there's no image |
| `image` | PNG name (without `.png`) in `Widget/Images/` |
| `tilt` | Degrees to rotate the image (guitars look right at 45) |
| `humMin` / `humMax` | Red outside this range |
| `humWarnMin` / `humWarnMax` | Yellow outside this, green inside |
| `tempMin` / `tempMax` | Red outside this range |

Optional, both gitignored:

- **Images:** transparent PNGs in `Widget/Images/`.
- **History backfill:** export a sensor's history as CSV from the Govee app and save it as `Backfill/<device name>.csv`. It's imported once.

## Tests

```sh
cd GoveeKit && swift test
```

The parsing, API client, cache, history, CSV import and formatting live in `GoveeKit` and are tested against recorded (anonymised) API responses. The widget is a thin layer on top.
