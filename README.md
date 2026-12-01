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

To create the distribution packages (`.build/dist/OnAirNotifier.dmg` and `.build/dist/OnAirNotifier.zip`):

```bash
Scripts/package-app.sh
```

## Release

Releases are built by GitHub Actions ([.github/workflows/release.yml](.github/workflows/release.yml)). Push a version tag:

```bash
git tag v1.0.2.0
git push origin v1.0.2.0
```

The workflow sets the app version from the tag, builds the app, and creates the GitHub release with `OnAirNotifier.dmg` and `OnAirNotifier.zip` attached. Publishing a release on github.com works too; the packages are then added to that release. A manual run from the Actions tab only builds and keeps the packages as workflow artifacts.

The latest packages are always available at:

- <https://github.com/LSC-Labs/OnAirNotifierMac/releases/latest/download/OnAirNotifier.dmg>
- <https://github.com/LSC-Labs/OnAirNotifierMac/releases/latest/download/OnAirNotifier.zip>

The app is ad-hoc signed and not notarized. On macOS 15 and later, open it once, then allow it under **System Settings → Privacy & Security → Open Anyway**.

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
