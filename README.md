# BestDisplay

BestDisplay is a macOS menu bar app for managing displays. It runs on Apple Silicon, makes no network requests, and has no third-party dependencies.

The interface is in Russian. This README quotes each control as the app shows it and gives an English translation the first time.

## Screenshots

| Control Center home | Scale and sharpness | Color, DDC and HDR |
| --- | --- | --- |
| ![BestDisplay home](docs/screenshots/home.png) | ![Scale view](docs/screenshots/scale.png) | ![Color and HDR view](docs/screenshots/color-hdr.png) |

| Arrangement and layout map | Sound, inputs and HDMI-CEC |
| --- | --- |
| ![Arrangement view](docs/screenshots/arrangement.png) | ![Audio and inputs view](docs/screenshots/audio-cec.png) |

## Getting started

Open BestDisplay and click the display icon on the right side of the menu bar. The translucent Control Center panel lists each connected display as a pill at the top.

The home view gives one-click access to daily controls:

- **Яркость** (Brightness) adjusts monitor brightness over DDC/CI or macOS system brightness, toggles **HDR** and **Группа** (brightness group), and includes software **Затемнение** (Dimming) up to 80%.
- Four tiles open detailed views: **Масштаб** (Scale), **Цвет и HDR** (Color and HDR), **Расположение** (Arrangement), and **Профили** (Profiles).
- **Звук** (Sound) adjusts the active macOS audio output immediately on release, or controls software volume when active. Click **Входы и ТВ** (Inputs and TV) for DDC video inputs, monitor power, software volume, and HDMI-CEC.
- Top bar icons open **Картинка в картинке** (Picture in picture), **История** (History), and the **⋯** menu (diagnostics report, reconnect, launch at login, macOS Display Settings, quit). Press `Esc` to go back or close the panel.

### Scale and sharpness

Open **Масштаб** to inspect the active mode, panel size, macOS rendering resolution, and dynamic range. For an HP 27f, the comparison card offers three modes at 75 Hz:

- **1920×1080 · 1×** draws the interface at the panel's physical resolution.
- **1920×1080 · HiDPI** keeps the interface size and draws it at 3840×2160 before scaling it down to the panel.
- **1600×900 · HiDPI** makes interface elements about 20% larger and draws them at 3200×1800.

Click **Проверить** (Test), compare small text, and click **Оставить** (Keep) if the mode suits you. If you do not confirm within 20 seconds, BestDisplay restores the previous settings. **Запомнить** (Remember) restores the confirmed mode when BestDisplay starts, when the display connects, and when screens wake, as long as macOS still offers the mode. BestDisplay also saves public modes in macOS, so macOS applies them on connection while the display keeps the same system identifier.

If a monitor does not report its panel size, BestDisplay infers the size from the refresh rates of its 1× modes and labels it "оценка по частоте" (inferred by refresh rate). Click the **Панель** (Panel) value to pick the size yourself. Manual panel overrides follow UUID and serial changes. **Все режимы** (All modes) lists every resolution and refresh rate with case-insensitive search and a HiDPI filter.

### Color, DDC, HDR and XDR

Open **Цвет и HDR** for color management and extended monitor controls:

- **HDR и XDR** shows EDR headroom, opens a Metal brightness test, toggles **Использовать HDR** (Use HDR), switches XDR reference profiles, and lets you clear a saved HDR state with **Забыть HDR** (Forget HDR). **Настроить HDR…** (Tune HDR…) shows near-black patches and an HDR brightness slider for monitors with DDC brightness. While HDR is on, monitor contrast and RGB gains are locked.
- **Настройки монитора (DDC)** adjusts contrast, monitor speaker volume, and per-channel RGB gain over DDC/CI on a dedicated background queue. **Передать яркость другим дисплеям** (Send brightness to other displays) copies brightness to compatible monitors.
- **Цвет и ICC** applies an RGB ICC profile or returns to the factory profile. **Настроить цвет вручную** (Adjust color manually) edits desktop gamma, contrast, and RGB gain, and **Сохранить ICC…** (Save ICC…) writes the active profile with the new calibration table.

### Arrangement, mirroring and virtual displays

Open **Расположение** to configure geometry and display topology:

- Drag any secondary display tile on the **Схема** (Layout map) toward the left, right, top, or bottom edge of the main display to test a new position with a 20-second rollback timer, or pick a side from **Положение относительно основного** (Position relative to main).
- BestDisplay remembers the main display and arrangement for each set of physical displays and restores them at launch, on connection, and after wake unless an automatic profile takes priority. Click **Забыть расположение** (Forget arrangement) to clear the saved layout.
- Choose **Сделать основным** (Make main), test external display **Поворот** (Rotation), configure **Видеоповтор** (Mirroring), and turn on **Восстанавливать поворот и видеоповтор** (Restore rotation and mirroring).
- Disconnect a compatible external display in software when the built-in display is main, and bring it back with **Подключить** (Connect).
- Create or remove a temporary **Виртуальный дисплей** (Virtual display) at 60 Hz with custom dimensions and HiDPI.

### Connection profiles and history

Open **Профили** and click **Сохранить профиль…** (Save profile…) to store the main display, arrangement, modes, refresh rates, and ICC profiles for the current set of physical displays.

Automatic profiles apply when BestDisplay starts and when displays connect, disconnect, or wake. Turn on **Восстанавливать настройки во время работы** (Restore settings while running) to revert external changes. A mode or color change confirmed inside BestDisplay updates the protected profile.

Open **История** from the top bar to view the last 100 events on this Mac, with repeated unchanged checks collapsed into a single row.

### Sound, video inputs, HDMI-CEC and picture-in-picture

Open **Входы и ТВ** from the Sound card for audio and external hardware commands:

- **Программная громкость** (Software volume) works on macOS 14.2 and later on stereo output devices without input channels. Audio stays in memory and turns off on output switch, sleep, or quit.
- **Видеовход и питание** (Video input and power) reads DDC/CI input and power capabilities and asks for confirmation before switching. Switching inputs requires a second active display.
- **HDMI-CEC** controls TV power and HDMI input through a USB-CEC adapter and `cec-client` from [libCEC](https://github.com/Pulse-Eight/libcec) (`brew install libcec`).
- **Картинка в картинке** (Picture in picture) streams a chosen window or display at up to 60 fps with an optional cursor toggle, luminance sharpening, and 3D LUT `.cube` import (0 to 1 range, sizes up to 64³).

## Terminal and Shortcuts

Run the app binary from Terminal or the **Run Shell Script** action in macOS Shortcuts:

```sh
/Applications/BestDisplay.app/Contents/MacOS/BestDisplay --version
/Applications/BestDisplay.app/Contents/MacOS/BestDisplay --report
/Applications/BestDisplay.app/Contents/MacOS/BestDisplay --profiles
/Applications/BestDisplay.app/Contents/MacOS/BestDisplay --preview-profile "Ноутбук + HP 27f"
/Applications/BestDisplay.app/Contents/MacOS/BestDisplay --brightness
/Applications/BestDisplay.app/Contents/MacOS/BestDisplay --brightness 80 --display "HP 27f"
```

For the **Open URLs** action, use `bestdisplay://profile?name=Desk%20%2B%20HP` with the URL-encoded profile name. The URL opens the panel and starts a 20-second profile test.

## Building and the DMG

You need Xcode with Swift 6 on an Apple Silicon Mac. The build targets macOS 14 and later. Version 0.6.0 was verified on an Apple M4 running macOS 27.2.1 with an HP 27f and the built-in Retina display.

```sh
./Scripts/build.sh
open build/BestDisplay.app
BESTDISPLAY_SIGN_IDENTITY="BestDisplay Local" ./Scripts/package-dmg.sh
./Scripts/test.sh
```

`Scripts/test.sh` runs unit tests without display hardware. They cover `.cube` parsing, DDC capabilities, CEC, profile URLs, unified `StoredDisplaySettings` persistence and identity migration, restore state, layout learning, and panel size detection. To regenerate the icon, run `swift Scripts/make-icon.swift`. [CHANGELOG.md](CHANGELOG.md) records the release history. License: [MIT](LICENSE).

The disk image lands in `build/` and contains BestDisplay.app and an Applications shortcut. Install the app into `/Applications` so macOS sees one path and one signature. Local images signed without an Apple Developer ID are not notarized.

HDR and XDR profile switching, rotation, hidden modes, hardware brightness, DDC/CI, and virtual displays use private macOS interfaces loaded at runtime. Support depends on the macOS version and display hardware. References: [Apple Quartz Display Services](https://developer.apple.com/documentation/CoreGraphics/quartz-display-services), [displayplacer](https://github.com/jakehilborn/displayplacer), [m1ddc](https://github.com/waydabber/m1ddc), [virtual display in Chromium](https://chromium.googlesource.com/chromium/src/+/HEAD/ui/display/mac/test/virtual_display_util_mac.mm).
