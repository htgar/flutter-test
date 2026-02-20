# iOS Setup

## Requirements

- Xcode (App Store)
- CocoaPods: `brew install cocoapods`
- Flutter: `brew install --cask flutter`

## Minimum Deployment Target

iOS **15.5+** required by `google_mlkit_text_recognition`.

`Podfile` is configured with `platform :ios, '15.5'` and the `post_install` hook enforces this across all pods.

## Install Dependencies

```bash
cd ios
pod install
```

## Run on Device

1. Enable Developer Mode on iPhone: Settings → Privacy & Security → Developer Mode
2. Connect via USB and tap "Trust"
3. From project root:

```bash
flutter devices   # confirm iPhone appears
flutter run
```
