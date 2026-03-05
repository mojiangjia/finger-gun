# Finger Gun – iOS App Setup

## Requirements
- Xcode 15+
- iOS 17+ device (Vision hand pose works on A12 Bionic or newer)
- Real device required (Simulator has no hand pose detection)

## Create the Xcode Project

1. Open Xcode → **Create New Project**
2. Choose **iOS → App**
3. Configure:
   - Product Name: `FingerGun`
   - Interface: **SwiftUI**
   - Language: **Swift**
   - Uncheck "Include Tests"
4. Save it inside this `finger-gun/` folder

## Add Source Files

Replace the auto-generated files Xcode creates with the ones in `FingerGun/`:

| Source file | Action |
|---|---|
| `FingerGunApp.swift` | Replace auto-generated `FingerGunApp.swift` |
| `ContentView.swift` | Replace auto-generated `ContentView.swift` |
| `CameraHandViewController.swift` | Add to project |
| `HandGestureClassifier.swift` | Add to project |
| `GunOverlayView.swift` | Add to project |

## Configure Info.plist

Merge the keys from `FingerGun/Info.plist` into your Xcode project's Info tab (or direct plist edit):

- `NSCameraUsageDescription` – camera permission string (required)
- `UISupportedInterfaceOrientations` – Portrait only

In modern Xcode projects the Info.plist is embedded; add the camera usage key via:
**Target → Info → Custom iOS Target Properties → + → Privacy - Camera Usage Description**

## How It Works

| Layer | Technology |
|---|---|
| Camera capture | `AVFoundation` – front camera, portrait, 720p |
| Hand pose detection | `Vision` – `VNDetectHumanHandPoseRequest` |
| Gesture classification | Custom: checks index extended, thumb extended, middle/ring/pinky curled |
| Gun rendering | Core Graphics in a transparent `UIView` overlay |
| Muzzle flash | Radial `CGGradient` + spark lines, triggered by middle-finger micro-motion |

## Finger Gun Gesture

Extend your **index finger** forward and raise your **thumb** up, keeping your **middle, ring, and pinky** fingers curled – like a classic finger gun.

When detected:
- A pistol silhouette appears aligned with your finger direction
- "LOCKED AND LOADED" appears at the top
- Flick your middle finger (simulate pulling a trigger) to trigger a **muzzle flash** and "BANG!"
