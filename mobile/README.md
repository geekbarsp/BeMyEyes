# Eyes4Me mobile app

## Hands-free use

Eyes4Me opens directly to the rear camera and listens while that screen is active.
Say the wake word **Yuji**, immediately followed by a command or question:

- `Yuji, what's on the table?`
- `Yuji, read this.`
- `Yuji, describe what you see.`
- `Yuji, detect objects.`
- `Yuji, repeat.`

Yuji pauses recognition while processing or speaking, then resumes listening. Camera
images are uploaded only for scene-description and visual-question commands; OCR and
basic object recognition run locally. Android's one-time camera and microphone
permission prompts still require confirmation.

## Prerequisites

- Flutter stable with Android tooling (`flutter doctor` should pass)
- Android device running API 23 or later
- A running VisionAid backend reachable from the device

## Run

```powershell
flutter pub get
flutter run
```

The development default, `http://127.0.0.1:8000`, reaches the computer from a USB
device after running `adb reverse tcp:8000 tcp:8000`. Alternatively, enter
`http://YOUR_COMPUTER_LAN_IP:8000` in the app settings; both devices must then share a
network and the firewall must permit port 8000. For an emulator, use
`http://10.0.2.2:8000`. Production builds must use HTTPS and should disable Android
cleartext traffic in the manifest/network security configuration.

Camera and microphone permissions are requested by Android when their features are
first used. Location is optional and requested only during a confirmed emergency flow
when the user enabled location sharing. Images are temporary by default. API keys are
never present in this app.

## Build

```powershell
flutter test
flutter analyze
flutter build apk --release
```

Configure a private Android release signing key before distribution; the included
release build uses debug signing only to keep local classroom builds straightforward.
