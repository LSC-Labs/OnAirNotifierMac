# OnAir Notifier for macOS

Native macOS menu bar client for Apple Silicon. The app watches local microphone and camera activity and controls an OnAir-Light device through the same REST endpoints used by the Windows client:

- `GET /audio/on`
- `GET /audio/off`
- `GET /video/on`
- `GET /video/off`
- `GET /media/off` when the app quits

## Build

```bash
cd OnAirNotifierMac
chmod +x Scripts/build-app.sh
Scripts/build-app.sh
```

The app bundle is written to:

```text
OnAirNotifierMac/.build/OnAir Notifier.app
```

## Run

Open the generated app bundle. It appears only in the macOS menu bar.

The default OnAir-Light URL is:

```text
http://onairlight
```

Use the menu item **Einstellungen ...** to change the target URL.

The menu item **Nachrichten aktivieren** toggles macOS notifications for camera and microphone state changes. **Beim Systemstart mitstarten** and **Text in der Menüleiste anzeigen** are also available directly in the menu.
The app icon is generated during the build and bundled as `AppIcon.icns`.

## Detection notes

Microphone activity is detected by checking input-capable CoreAudio devices for `kAudioDevicePropertyDeviceIsRunningSomewhere`, with a process-level CoreAudio input fallback for system features such as macOS Dictation. Camera activity is detected through CoreMediaIO's device-running state, with an `ioreg` fallback that also checks Apple Silicon camera properties such as `FrontCameraActive` and `FrontCameraStreaming`.
