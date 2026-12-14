# Minimal System Load (Omarchy bar widget)

![preview](preview.png)

Shows **NET**, **GPU** and **RAM** in the Omarchy bar. Each word is a gauge that fills from the bottom:

- **NET**: download speed, log scale from 10 KB/s to 1 Gbit/s (physical interfaces only; container, bridge and VPN links are skipped)
- **GPU**: NVIDIA VRAM in use
- **RAM**: memory in use (total minus available)

A word turns the theme's alert color at 90% or more.

## Usage

- Hover for exact numbers (speed, GiB used / total, percentages).
- Click to open `btop`.

Samples every 2 s and pauses while a fullscreen window covers the bar. Works on horizontal and vertical bars.

## Dependencies

- Omarchy 4.5 / 4.6+
- Optional: `nvidia-smi` (NVIDIA driver) for the GPU gauge. Without it, GPU is hidden.
- Optional: `btop` for the click action (ships with Omarchy).

## Install

    omarchy plugin add https://github.com/mdenavac/omarchy-sysload --enable

If the widget doesn't appear or update, run `omarchy-restart-shell`.

## Remove

    omarchy plugin remove io.github.mdenavac.sysload

## License

MIT
