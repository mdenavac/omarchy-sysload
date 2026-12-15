# Minimal System Load

![Minimal System Load on the Omarchy bar](preview.png)

Five words in your Omarchy bar, **NET CPU GPU RAM SSD**, and each word is the gauge: it fills from the bottom as the load rises and turns your theme's alert color at 90%. Numbers only when you hover. Click for `btop`.

- **NET**: download speed, log scale from 10 KB/s to 1 Gbit/s (physical interfaces only; container, bridge and VPN links are skipped)
- **CPU**: CPU load across all cores
- **GPU**: VRAM in use, NVIDIA via `nvidia-smi` or AMD via the `amdgpu` driver (hidden when neither is found)
- **RAM**: memory in use (total minus available)
- **SSD**: disk space used on `/` or a mount point of your choice

## Configure

The first time it runs, the widget writes `~/.config/omarchy/sysload.conf`:

```
# Minimal System Load: markers shown in the bar, left to right.
# Delete or comment out a line to hide it, reorder lines to reorder.
# SSD takes an optional mount point (default /). Delete this file to restore defaults.
NET
CPU
GPU
RAM
SSD /
```

Edit and save; the bar follows within a couple of seconds. Plugin updates never touch this file.

## Usage

- Glance: the words tell you how full things are.
- Hover: exact numbers (speed, percentages, GiB used / total).
- Click: open `btop`.

Samples every 2 s (disk every minute) and pauses while a fullscreen window covers the bar. Works on horizontal and vertical bars.

## Dependencies

- Omarchy 4.5 / 4.6+
- Optional for GPU: `nvidia-smi` (NVIDIA driver), or an AMD GPU on the `amdgpu` driver (nothing to install)
- Optional: `btop` for the click (ships with Omarchy)

## Install

    omarchy plugin add https://github.com/mdenavac/omarchy-sysload --enable

If the widget doesn't appear or update, run `omarchy-restart-shell`.

## Remove

    omarchy plugin remove io.github.mdenavac.sysload

Then delete `~/.config/omarchy/sysload.conf` if you want it gone too.

## Why does this exist? An interview with the author

*We sat down with mdenavac to ask the hard questions. He answered all of them, eventually, after wandering off twice.*

**The origin story.** His home internet is, in his own words, "very bad". A download at his place isn't an event, it's a season. Faced with a slow connection, a reasonable person fixes the connection. He built a widget to watch it more precisely. NET exists so he can confirm, every two seconds, that yes, he really is using all of his bandwidth, and that all of his bandwidth is still not very much.

**The GPU.** He runs local AI models on an 8 GB card, which is a bit like hosting a dinner party in a studio flat. GPU is there so he sees the out-of-memory error coming, the way you see a wave coming while standing on the beach holding an ice cream.

**Why not just open btop?** "I don't want to open a terminal and launch something." A man who lives in Hyprland draws the line at typing four letters. We respect it. btop is still one click away, for the days he feels strong.

**The look.** It started with icons, numbers and little bars. He deleted all of it for five dim words that fill up like a glass of water. His review of his own idea: "a fantastic minimal design concept and I love it." He is not wrong, and he is not humble. He credits the Swiss school, a long history of typography, and "the Bauhaus Swiss school from the 30s". Historians would point out that the Bauhaus was German and the Swiss style came in the 50s, but historians don't have 8 GB of VRAM to babysit. Less is more, he says. Five words, he ships.

**Numbers on hover.** "As a geek you sometimes want more details, but not all the time." Translation: he wants to know everything, just not right now.

**When it turns red.** Does he panic? "I don't panic, it's just information." He then explains that he already knows, because the computer gets very slow. So the red word confirms what his frozen mouse told him a second earlier. He calls it eye candy for the geek inside him. We call it a mood ring for his PC.

**Who is it for?** People who want a relative idea of their machine at any time, without a big panel of numbers, without losing focus deciphering it: "simple, beautiful, efficient answers all the time." And the thing his friends would tease him about? "I have lots of difficulties focusing on something and too much information makes me wonder." He wrote "wonder". We're fairly sure he meant "wander". He wandered.

So there it is: a widget built by a distractible man for distractible people, so they can glance at the bar, get the answer, and get back to wondering why the download is still at 40%.

## License

MIT
