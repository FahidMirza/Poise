# Poise

A macOS menu bar app that uses your AirPods' built-in motion sensors to monitor your head posture and breathing in real time.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue) ![Swift](https://img.shields.io/badge/Swift-5.9-orange) ![No dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)

---

## Features

### Posture Monitor
- Live posture score (0–100%) shown in the menu bar
- Color-coded: green ≥ 70%, yellow ≥ 40%, red < 40%
- 2-second averaged calibration so a momentary glance can't corrupt your baseline
- Notification after 10 consecutive seconds of bad posture (throttled to once per minute)
- Persists calibration across launches

### Breathing Biofeedback
- Detects your breathing rate from subtle head motion
- Stillness gate — only measures when you're not moving, so walking or talking doesn't corrupt the reading
- Guided breathing pacer (6 breaths/min) with an animated orb
- Live waveform display

### Heart Rate (Experimental)
- Estimates pulse from micro head movements caused by each heartbeat (ballistocardiography)
- Requires near-total stillness; compare against a real pulse oximeter
- Shown alongside breathing rate in an oximeter-style dual readout

---

## Requirements

- macOS 14.0 or later
- AirPods Pro (1st or 2nd gen), AirPods Max, or any AirPods with head-tracking support
- Xcode 15+

---

## Setup

### 1. Install xcodegen

```bash
brew install xcodegen
```

### 2. Generate the Xcode project

```bash
cd "position detector"
xcodegen generate
```

### 3. Open and build

```bash
open Poise.xcodeproj
```

Select the **Poise** scheme, set signing to **Sign to Run Locally**, and press **Run**.

---

## How to calibrate

1. Put your AirPods in and wait for "AirPods Connected" to appear.
2. Sit up straight — head level, eyes on the middle of the screen, not looking down.
3. Press **Calibrate** and hold that position for 2 seconds while it says "Hold still…".
4. The score will jump to 100%. Leaning forward will now lower it.

Recalibrate any time from the menu bar dropdown.

---

## How it works

| Feature | Signal used | Technique |
|---|---|---|
| Posture | `CMDeviceMotion.attitude.pitch` | Deviation from calibrated baseline pitch |
| Breathing | `CMDeviceMotion.attitude.pitch` | Detrend → smooth → peak detection |
| Heart rate | `CMDeviceMotion.userAcceleration` | Resample → bandpass → autocorrelation |

All sensors come from `CMHeadphoneMotionManager` (CoreMotion). A single shared `MotionEngine` owns the sensor and fans the stream out to all three analyzers, so only one `CMHeadphoneMotionManager` instance ever runs.

---

## Project structure

```
Sources/
  MotionEngine.swift       — shared sensor owner, CMHeadphoneMotionManagerDelegate
  PostureManager.swift     — pitch-based posture scoring + notifications
  BreathingManager.swift   — breathing rate + guided pacer
  HeartRateManager.swift   — experimental pulse estimate
  ContentView.swift        — tab container (Posture + Breathing tabs)
  BreathingView.swift      — breathing orb, waveform, VitalStat readout
  PoiseApp.swift    — App entry point, MenuBarExtra
  MenuBarView.swift        — menu bar dropdown
```

---

## Privacy

The app requests `NSMotionUsageDescription` (head motion) and notification permission. No data leaves the device.

---

## License

MIT
