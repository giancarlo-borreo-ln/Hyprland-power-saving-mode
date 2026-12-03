# Hyprland Power Saving Mode

A one-press battery mode for Hyprland + [illogical-impulse](https://github.com/end-4/dots-hyprland)
(Quickshell), tuned for an Acer Predator PT314-51s (i7-11370H, Iris Xe + RTX 3060 Mobile).

## What the toggle does

- **CPU**: `powersave` governor, EPP `power`, turbo off, 35 % max P-state, RAPL 8 W sustained / 15 W burst.
- **GPU**: when the mode is on, Hyprland starts on the **Intel iGPU only**; the NVIDIA dGPU has
  no open DRM handles and runtime-suspends (D3). While the current session still renders on
  NVIDIA, its graphics clock is capped to 210–450 MHz.
- **Display**: internal panel at 60 Hz, brightness 30 %, compositor animations/blur/shadows off.
- **Radios**: Bluetooth off, Wi-Fi power saving on.
- **Keyboard**: Acer RGB backlight off (needs the optional `facer` module).
- Every changed value is saved and restored when the mode is turned off.

## Install

```bash
git clone git@github.com:giancarlo-borreo-ln/Hyprland-power-saving-mode.git
cd Hyprland-power-saving-mode
./install.sh
```

Open the quick panel and press **Power saving**.

### Keyboard backlight (optional)

The PT314-51s does not expose a normal LED device. Install the
[facer module](https://github.com/JafarAkhondali/acer-predator-turbo-and-rgb-keyboard-linux-module)
once:

```bash
sudo ./optional/install-acer-rgb.sh
```

The mode writes brightness 0 to `/dev/acer-gkbbl-0`. The module has no read-back, so the
process does **not** invent an effect when the mode is turned off: the backlight stays off.
To restore a brightness, write a number (0–100) to
`~/.local/state/powersave-mode/keyboard-brightness`. Note: the payload also carries a
mode/colour, so re-enabling the backlight through this module will display its default wave
effect; use the Fn brightness key or PredatorSense to pick your effect.

## Important: the GPU needs one relogin

The running compositor cannot switch its renderer. Enabling the mode sets
`~/.local/state/powersave-mode/enabled`; on the next login Hyprland reads it and starts
Intel-only, which lets the dGPU power down. Until then the dGPU is only clock-capped.

Consequences while the mode is on:

- External HDMI is wired to the dGPU on this laptop and will not work.
- Turning the mode off restores the CPU/display/radios immediately; the dGPU returns after
  the next login.
- `ollama` is stopped while the mode is on so it cannot wake the dGPU.

## Files

- `root/powersave-mode` → `/usr/local/bin/powersave-mode` (root half, driven via pkexec)
- `polkit/49-powersave-mode.rules` → passwordless pkexec for wheel users, helper only
- `user/powersave-mode-user.sh` → `~/.config/hypr/custom/scripts/`
- `quickshell/ii/...` → quick toggle + Settings → Power page
- `hypr/env.lua.snippet` → Intel-only `AQ_DRM_DEVICES` when the marker exists

`install.sh` patches `custom/env.lua`, `custom/execs.lua`, `settings.qml`,
`AndroidToggleDelegateChooser.qml` and `config.json` idempotently.

## Uninstall

```bash
./uninstall.sh
```

Then revert the `AQ_DRM_DEVICES` block in `~/.config/hypr/custom/env.lua` manually and
remove the `Power` page / `powerSaving` entry if you want a completely clean config.
