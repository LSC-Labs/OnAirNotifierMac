# OnAir Notifier for macOS

OnAir Notifier is a small macOS menu bar app that lights up your **OnAir-Light** whenever your camera or microphone is in use, so the people around you know you are in a call or recording.

It runs quietly in the menu bar, checks camera and microphone once per second, and switches the OnAir-Light over your local network. It works with any app (Teams, Zoom, Webex, FaceTime, OBS, browser meetings, …), because it watches the devices themselves, not individual apps.

This is the macOS counterpart of the Windows client [OnAirNotifier](https://github.com/LSC-Labs/OnAirNotifier) and uses the same OnAir-Light REST interface.

## Features

- Detects when the **camera** and/or **microphone** is in use, and shows it in the menu bar
- Switches the **OnAir-Light** automatically (microphone and camera separately)
- Turns the light off when you quit the app
- Optional macOS **notifications** when the camera or microphone turns on or off
- **Start at login**, so it is always running
- **Update check**: tells you when a new version is available on GitHub
- Available in **English, German, Spanish, French and Italian**

## Requirements

- A Mac with **Apple Silicon** (M1 or later)
- **macOS 13 Ventura** or later
- An **OnAir-Light** in the same network as your Mac (default address: `http://onairlight`)

## Installation

1. Download **[OnAirNotifier.dmg](https://github.com/LSC-Labs/OnAirNotifierMac/releases/latest/download/OnAirNotifier.dmg)** from the [latest release](https://github.com/LSC-Labs/OnAirNotifierMac/releases/latest).
   A [ZIP version](https://github.com/LSC-Labs/OnAirNotifierMac/releases/latest/download/OnAirNotifier.zip) is also available.
2. Open the DMG and drag **OnAir Notifier** onto the **Applications** folder.
   With the ZIP: double-click it to unpack, then move **OnAir Notifier.app** into **Applications**.
3. Eject the DMG.

Install the app in **Applications**; **Start at login** works reliably only from there.

## Starting the app for the first time

OnAir Notifier is not (yet) signed with an Apple Developer ID and not notarized by Apple. macOS therefore blocks it on the first start and you have to allow it **once**. After that, it starts normally.

### macOS 15 Sequoia and later

1. Open **Applications** and double-click **OnAir Notifier**.
   macOS shows *“OnAir Notifier” Not Opened* (or *cannot be opened because Apple cannot check it for malicious software*). Click **Done** (do **not** click *Move to Trash*).
2. Open **System Settings → Privacy & Security**.
3. Scroll down to the **Security** section. You will see *“OnAir Notifier” was blocked to protect your Mac.* Click **Open Anyway**.
4. Confirm with your password or Touch ID.
5. In the next dialog, click **Open Anyway** again.

> The **Open Anyway** button is only shown for about one hour after the blocked start. If you don't see it, double-click the app again and repeat from step 2.

### macOS 13 Ventura and macOS 14 Sonoma

1. Open **Applications**.
2. **Right-click** (or Control-click) **OnAir Notifier** and choose **Open**.
3. In the dialog, click **Open**.

(If that does not work, use the *System Settings → Privacy & Security → Open Anyway* way described above.)

### Alternative: Terminal

If you prefer the Terminal, you can remove the download quarantine flag instead:

```bash
xattr -dr com.apple.quarantine "/Applications/OnAir Notifier.app"
```

Then start the app normally.

### After the start

There is **no window and no Dock icon**. OnAir Notifier only appears as an icon in the **menu bar** at the top right of the screen. Click it to open the menu.

> On MacBooks with a notch and many menu bar icons, the icon can be hidden behind the notch. Quit some other menu bar apps or hold ⌘ and drag icons to make room.

## Setup

1. Click the menu bar icon and choose **Settings ...** (⌘,).
2. Enter the address of your OnAir-Light in **OnAir-Light URL**, e.g. `http://onairlight` or `http://192.168.1.50`.
   `http://` is added automatically if you leave it out.
3. Choose the options you want (see below) and click **Save**.

The app immediately sends the current state to the OnAir-Light. If the light cannot be reached, the status line in the menu shows a **REST error**.

## Usage

### Menu bar icon

| Icon | Meaning |
| --- | --- |
| ○ empty circle | Camera and microphone are off |
| 🎤 microphone (blinking) | Microphone is in use |
| 📹 video camera (blinking) | Camera is in use |
| camera with person (blinking) | Camera and microphone are in use |

While the camera or microphone is in use, the icon blinks. If enabled, the text **OnAir** is shown next to the icon.

### Menu

| Entry | Description |
| --- | --- |
| *Status line* | Current state, e.g. *Camera: off, Microphone: active*, plus a REST error if the light is not reachable |
| *Version x.y.z is available ...* | Only shown when a new version exists; opens the download page |
| **Update OnAir-Light now** (⌘R) | Checks camera and microphone and sends the current state to the OnAir-Light right away |
| **Open OnAir-Light in browser** (⌘O) | Opens the web interface of your OnAir-Light |
| **Settings ...** (⌘,) | Opens the settings window |
| **Quit** (⌘Q) | Turns the OnAir-Light off and quits the app |

### Settings

| Setting | Description |
| --- | --- |
| **OnAir-Light URL** | Address of your OnAir-Light (default `http://onairlight`) |
| **Enable notifications** | Shows a macOS notification when the camera or microphone turns on or off. The first time, macOS asks you to allow notifications. |
| **Start at login** | Starts OnAir Notifier automatically when you log in. It is listed under *System Settings → General → Login Items*. |
| **Show text in the menu bar** | Shows **OnAir** next to the menu bar icon |
| **Language** | *System default* uses your macOS language (English if it is not supported), or pick English, Deutsch, Español, Français or Italiano. The change applies when you click **Save**. |
| **Check for new versions on startup** | Checks GitHub for a new version on startup and once a day |
| **Check now** | Checks for a new version right away; if one exists, click the result to open the download page |

### Updates

When a new version is found, the menu shows **Version x.y.z is available ...**; if notifications are enabled, you also get a notification. Click either one to open the download page, download the new DMG, and replace the app in **Applications** (quit OnAir Notifier first). Your settings are kept.

## Troubleshooting

| Problem | Solution |
| --- | --- |
| *“OnAir Notifier” Not Opened* / *cannot be opened* | Allow the app once, see [Starting the app for the first time](#starting-the-app-for-the-first-time). |
| No icon in the menu bar | The app is probably hidden behind the notch, see above. Check in *Activity Monitor* that *OnAir Notifier* is running. |
| Status shows **REST error** | Open the OnAir-Light URL in your browser (menu: **Open OnAir-Light in browser**). If the page does not load, check the address, the network and whether the light is switched on. Try the IP address instead of the name. |
| The light does not react | Check the URL in **Settings**, then choose **Update OnAir-Light now**. The app re-sends the state every 10 minutes even without changes. |
| No notifications | Enable **Enable notifications** in the settings and allow OnAir Notifier in *System Settings → Notifications*. |
| **Start at login** does not stick | Make sure the app is in **Applications**, and allow it in *System Settings → General → Login Items*. |
| The microphone shows as active although no call is running | Another app (e.g. dictation, Siri, a voice assistant or a browser tab) is using the microphone. The orange dot in the macOS menu bar shows the same. |

## Uninstall

1. Choose **Quit** in the OnAir Notifier menu.
2. If enabled, disable **Start at login** first, or remove the app in *System Settings → General → Login Items*.
3. Move **OnAir Notifier** from **Applications** to the Trash.
4. Optional, to remove the settings as well:

   ```bash
   defaults delete de.lsc-labs.OnAirNotifierMacOs
   ```

## OnAir-Light interface

The app controls the OnAir-Light with simple HTTP `GET` requests to the configured URL:

| Request | When |
| --- | --- |
| `GET /audio/on` / `GET /audio/off` | Microphone turns on / off |
| `GET /video/on` / `GET /video/off` | Camera turns on / off |
| `GET /media/off` | The app quits |

The state is also re-sent every 10 minutes, so the light stays correct after it was restarted.

## For developers

### Build

Requires Xcode (or the Xcode command line tools with Swift 5.9+).

```bash
cd OnAirNotifierMac
chmod +x Scripts/build-app.sh
Scripts/build-app.sh
```

The app bundle is written to `.build/OnAir Notifier.app`. The app icon is generated during the build and bundled as `AppIcon.icns`.

To create the distribution packages (`.build/dist/OnAirNotifier.dmg` and `.build/dist/OnAirNotifier.zip`):

```bash
Scripts/package-app.sh
```

### Release

Releases are built by GitHub Actions ([.github/workflows/release.yml](.github/workflows/release.yml)). Push a version tag:

```bash
git tag v1.0.2.0
git push origin v1.0.2.0
```

The workflow sets the app version from the tag, builds the app, and creates the GitHub release with `OnAirNotifier.dmg` and `OnAirNotifier.zip` attached. Publishing a release on github.com works too; the packages are then added to that release. A manual run from the Actions tab only builds and keeps the packages as workflow artifacts.

The latest packages are always available at:

- <https://github.com/LSC-Labs/OnAirNotifierMac/releases/latest/download/OnAirNotifier.dmg>
- <https://github.com/LSC-Labs/OnAirNotifierMac/releases/latest/download/OnAirNotifier.zip>

The app is ad-hoc signed and not notarized; see [Starting the app for the first time](#starting-the-app-for-the-first-time).

### Translations

All UI texts are in [Sources/OnAirNotifierMac/Localization.swift](Sources/OnAirNotifierMac/Localization.swift). English is used for any text that is missing in a language.

### Detection notes

Microphone activity is detected by checking input-capable CoreAudio devices for `kAudioDevicePropertyDeviceIsRunningSomewhere`, with a process-level CoreAudio input fallback for system features such as macOS Dictation. Short spikes (e.g. system sounds) are filtered out by requiring two consecutive readings before a microphone change is accepted.

Camera activity is detected through CoreMediaIO's device-running state, with an `ioreg` fallback that also checks Apple Silicon camera properties such as `FrontCameraActive` and `FrontCameraStreaming`.
