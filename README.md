# LidAwake

LidAwake is a small native macOS menu bar app for toggling lid-close sleep behavior through `pmset`.

The app provides a graphical interface for these common commands:

```bash
sudo pmset -a disablesleep 1
sudo pmset -a disablesleep 0
pmset -g
sudo pmset -c sleep 0
sudo pmset -c sleep 10
```

## Features

- Native AppKit menu bar app.
- Custom macOS app icon.
- Shows current `pmset -g` and `pmset -g custom` status.
- Toggle system-wide sleep disable with administrator authorization.
- Toggle AC-power-only sleep behavior.
- Restore defaults: `disablesleep 0` and AC sleep `10`.
- Does not store passwords. macOS handles administrator authorization.

## Requirements

- macOS 12 or later.
- Apple Silicon Mac for the included build script target.
- Xcode Command Line Tools or Xcode.

## Build

```bash
./scripts/build.sh
```

The app will be generated at:

```text
build/LidAwake.app
```

The app icon source files are in:

```text
Resources/AppIcon.icns
Resources/AppIcon.png
```

## Package DMG

```bash
./scripts/package-dmg.sh
```

The DMG will be generated at:

```text
dist/LidAwake-1.0.0.dmg
```

## Install

Open the DMG and drag `LidAwake.app` to `Applications`.

Because this app is locally ad-hoc signed and not notarized, macOS may show a Gatekeeper warning on first launch. Use Finder right-click > Open if needed.

## Notes

`disablesleep 1` is a strong system setting. It disables system sleep and is most suitable for Mac mini, external display, remote access, or always-on workflows.

Use the app's restore button to set:

```bash
sudo pmset -a disablesleep 0
sudo pmset -c sleep 10
```

## License

MIT
