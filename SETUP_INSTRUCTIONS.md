# PostureGuard – Setup Instructions

## 1. Create the Xcode Project

1. Open **Xcode** → **File → New → Project**
2. Choose **macOS → App**
3. Fill in:
   - **Product Name:** `PostureGuard`
   - **Organization Identifier:** anything (e.g. `com.yourname`)
   - **Interface:** SwiftUI
   - **Language:** Swift
   - **Storage:** None
4. Uncheck "Include Tests"
5. Save it anywhere — you'll replace the auto-generated files next

---

## 2. Add the Swift Files

Delete `ContentView.swift` and the auto-generated app file from Xcode, then drag in all four files from this folder:

- `PostureGuardApp.swift`
- `PostureManager.swift`
- `ContentView.swift`
- `MenuBarView.swift`

When prompted, make sure **"Add to target: PostureGuard"** is checked.

---

## 3. Configure Info.plist

In Xcode, select your project in the navigator → select the **PostureGuard** target → **Info** tab.
Add these keys (hover over an existing row and click `+`):

| Key | Type | Value |
|-----|------|-------|
| `NSMotionUsageDescription` | String | PostureGuard uses AirPods motion to monitor your head position. |
| `NSUserNotificationAlertStyle` | String | `alert` |

If you need to edit `Info.plist` directly as XML, add inside the `<dict>`:

```xml
<key>NSMotionUsageDescription</key>
<string>PostureGuard uses AirPods motion to monitor your head position.</string>
<key>NSUserNotificationAlertStyle</key>
<string>alert</string>
```

---

## 4. Set the Deployment Target

- In your target's **General** tab → **Minimum Deployments** → set to **macOS 13.0**

---

## 5. Set Signing

- **Signing & Capabilities** tab → **Team**: choose your personal Apple ID (free account works)
- Xcode will set "Sign to Run Locally" automatically for free teams
- If you see a "Failed to register bundle identifier" error, change the **Bundle Identifier** to something unique like `com.yourname.postureguard.localdev`

---

## 6. Add CoreMotion Framework

- In **General** tab → scroll to **Frameworks, Libraries, and Embedded Content**
- Click `+` → search for `CoreMotion.framework` → Add

---

## 7. Run

- Connect your AirPods before launching
- Press **⌘R** to build and run
- A window opens and a `👤` icon appears in the menu bar
- Sit up straight → click **Calibrate** → done

---

## Notes

- **No AirPods?** The app gracefully shows "Connect your AirPods to start" and disables calibration.
- **Score math:** 100% = head at calibrated baseline. Each ~20° forward lean brings you toward 0%.
- **Notifications:** Fire after 10 continuous seconds below 50%, throttled to once per minute.
- **Recalibrate** anytime from the main window or the menu bar dropdown.
- If you want a menu-bar-only app (no Dock icon), add `Application is agent (UIElement) = YES` to Info.plist.
