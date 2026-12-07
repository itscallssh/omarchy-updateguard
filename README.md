# Update Guard

Update Omarchy with confidence, and get back fast when an update breaks something.

Before an update, Update Guard gives you **one verdict: safe, wait, or risky**, with the reason in one line. After the update it runs **the same health checks as before**, and when something stopped working it names **the package most likely behind it** and takes you back: that one package from your pacman cache, or the snapshot Omarchy took. If the desktop doesn't start at all, it works from a text console too.

![Update Guard](preview.png)

## Before you update

The shield in the bar turns into an update sign when Omarchy has an update (it takes the place of the built-in update icon). Click it:

- **The verdict.** *Safe to update*, *Better wait a few days* or *Risky for this machine*, decided by:
  - open issues on [omacom/omarchy](https://github.com/omacom/omarchy/issues) that match this machine and the exact versions you'd get (an issue about NVIDIA is dropped on an Intel laptop, one about a kernel you're leaving behind is dropped, a verified one that names your hardware counts most);
  - how the community is taking the release: new issues since it came out, next to what the previous release had in the same time;
  - whether the kernel or the graphics driver changes while there's no snapshot to roll back to.
- **Known issues** as cards, each with a severity strip, why it matched (*you'd get hyprland 0.57.2 · matches your NVIDIA*), a bell to hear when it's closed, and **the workaround people posted**: code blocks and "workaround / downgrade / temporary fix" lines from the issue and its comments, maintainers and the most upvoted first, shown as plain text with a Copy button. Update Guard never runs them.
- **Tell me when it's safe.** One button watches every matched issue and the next release, and notifies you when they're all closed or a newer Omarchy is out.
- **Before you update**: free space (Omarchy's update needs 10 GB), a snapshot tool so a rollback is possible, power (on AC or battery above 30%), network, and whether pacman is busy. Warnings only; nothing is blocked.
- **What changes**, grouped into System, Graphics, Audio, Network, Desktop and Other, folded with counts; the important packages are named and stand out.
- **Update now** takes a fresh health baseline and runs Omarchy's own `omarchy update` in a terminal.

## After you update

- After every update (it reads `/var/log/pacman.log`, so updates from a terminal count too) it runs the health checks again and compares them with the last good baseline. A failure is checked a second time 45 seconds later; only one that stays is reported, and a failure that existed before the update is never blamed on it. After a new kernel it checks again once you restart.
- When something broke: a red shield and a notification that opens the panel on the problem, says the likely culprit, and how to recover from a console if the desktop is gone.
- **Most likely: linux-omarchy 7.2.15 → 7.3.6.** Changed packages are ranked by how much they drive the thing that broke (Wi-Fi: kernel, firmware, iwd, NetworkManager; sound: PipeWire, WirePlumber, ALSA, SOF firmware; graphics: Mesa, NVIDIA, Vulkan, Hyprland; the bar: Quickshell, Omarchy...), whether a crashed process belongs to them, and whether open issues name them.
- **Go back to linux-omarchy 7.2.15** installs the previous version from `/var/cache/pacman/pkg`, together with its split packages (`linux-omarchy-headers`) and the packages built against it (`nvidia-open` with `nvidia-utils` and `lib32-nvidia-utils`). It opens a terminal that shows exactly what it will install, asks, and runs `sudo pacman -U` there: you type your own password. Then it checks again and tells you whether that fixed it (after a kernel, once you restart). If a file isn't in the cache it says so and points you to the snapshot. To keep the old version until a fix ships it shows the `IgnorePkg` line to add yourself; it never edits `pacman.conf`.
- **Restore snapshot** opens Omarchy's own `omarchy snapshot restore` and tells you which snapshot to pick.
- **Report on GitHub** (a prefilled, redacted issue) and **Copy report**. Reports carry the machine model, versions before and after and the checks table; never your hostname, username, network names, IP or MAC addresses, or serials.

## Something's wrong?

Always there, not only when a check fails: the life-buoy in the panel (or `s`). Pick what's broken (Wi-Fi, Bluetooth, sound, microphone, display, graphics, bar and shell, keyboard and touchpad, sleep, boot, other). Update Guard runs the checks for that area live, lists the related packages that changed in your last three updates, names the likely culprit with the way back, finds open issues that describe it (with their workarounds), and offers Omarchy's own quick fix where there is one (restart Wi-Fi, Bluetooth, audio or the shell).

## If the desktop won't start

Press **Ctrl+Alt+F3**, log in, and run:

```bash
update-guard doctor
```

It needs no desktop and no shell: it prints the last update, what fails now, what stopped working, the likely culprit, and the exact commands to go back to it or to restore the snapshot, then offers a short menu (go back to the culprit, restore a snapshot, show the report, save the report to a file). `update-guard doctor --report` prints the report and exits.

The `update-guard` command is added by **Add the update-guard command** in the panel's History tab (a link in `~/.local/bin`). Without it, run the helper directly:

```bash
~/.config/omarchy/plugins/io.github.itscallssh.updateguard/guard doctor
```

## The health checks

It uses Omarchy's own `omarchy rollcall` when your Omarchy has it (Wi-Fi, Bluetooth, speakers, microphone, built-in screen, brightness, touchpad, graphics on the GPU, battery, system services), and adds its own:

| Check | What fails it |
|---|---|
| Your services | a failed `systemctl --user` unit |
| Hyprland config | any line in `hyprctl configerrors` |
| No crashes | a core dump in the last two hours from Hyprland, the shell, PipeWire, WirePlumber, NetworkManager, bluetoothd, portals, hypridle, hyprlock... |

On an Omarchy without rollcall it falls back to its own checks for system services, audio output, Bluetooth and Wi-Fi.

## Install

```bash
omarchy plugin add https://github.com/itscallssh/omarchy-updateguard.git --enable
```

It takes the place of the built-in update icon in your bar.

## Remove

```bash
omarchy plugin remove io.github.itscallssh.updateguard
```

The built-in update icon comes back. Update Guard's own files are in `~/.local/state/omarchy/update-guard` and `~/.cache/omarchy/update-guard`, plus `~/.local/bin/update-guard` if you added it; delete them if you like.

## Settings

In the bar settings:

- **Always show the shield** (on). Off shows it only when there's something to say.
- **Check known issues before an update** (on). Reads public GitHub issues; no sign-in, nothing about your machine is sent. Off still gives a verdict from what's on your machine.
- **Notify me** (on). When something broke after an update, when a watched issue is closed, and when it's safe to update.
- **Check every (hours)** (6).

## Keys

In the panel: `1` `2` `3` switch between Update, Health and History; `u` update; `r` check again; `s` something's wrong; `↑` `↓` scroll; `Esc` back, then close. Right-click the shield to check again.
`omarchy-shell shell toggle io.github.itscallssh.updateguard` opens the panel from a key binding.

## Privacy and safety

- Read-only: `checkupdates` runs against a private database in `$XDG_RUNTIME_DIR` (never the real one, never the pacman lock); health checks only read; the package cache and the local package database are only read.
- Update Guard never runs `sudo` on its own and never changes packages or `pacman.conf`. Going back to a package happens in a terminal you see, after you say yes, with your own password.
- The only network requests are to `api.github.com` for public Omarchy issues and releases, unauthenticated, with ETag caching (a check that finds nothing new costs nothing). When GitHub asks it to slow down it stops asking until the limit resets and uses what it already has.
- Everything from GitHub is shown as plain text and trimmed before display. Workarounds are never executed.
- No dependencies beyond what Omarchy ships (Python 3, pacman-contrib).

## Tests

```bash
node test/run.js
```

## License

MIT
