# System load (Omarchy bar widget)

Shows NET, GPU and RAM in the Omarchy bar. Each word is a gauge that fills from the bottom: download speed (log scale, 10 KB/s to 1 Gbit/s), NVIDIA VRAM use, and RAM use. It turns the theme's alert color at 90% or more. Hover for exact numbers, click to open btop.

Samples every 2 s and pauses under fullscreen windows. The GPU word hides without `nvidia-smi`.

## Install

    omarchy plugin add https://github.com/mdenavac/omarchy-sysload --enable

If the widget doesn't appear or update, run `omarchy-restart-shell`.
