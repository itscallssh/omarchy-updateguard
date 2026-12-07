# Update Guard

Update Omarchy with confidence.

Before an update, Update Guard shows what it changes and which **open Omarchy issues match your machine and the exact versions you'd get**. After the update, it runs **the same health checks as before** and tells you if anything stopped working, with a redacted bug report and a way back to the snapshot Omarchy took.

![Update Guard](preview.png)

## What it does

**Before you update**

- The shield in the bar turns into an update sign when Omarchy has an update, just like the built-in icon (Update Guard takes its place).
- Click it to see the Omarchy version move, the number of packages, whether a restart follows, and the important packages that change (kernel, Hyprland, Mesa, NVIDIA, Quickshell, PipeWire...).
- **Known issues for this update**: open issues on [omacom/omarchy](https://github.com/omacom/omarchy/issues) are matched against this machine. An issue is shown only when it names a package you're about to update, and it's dropped when it's about hardware or packages you don't have (an NVIDIA bug on an Intel laptop, a DKMS module you never installed, a kernel version you're leaving behind). Each one says why it matched: *you'd get hyprland 0.57.2 · matches your ThinkPad · verified*.
- Ring the bell on an issue and you get a notification when it's closed, so you can wait for the fix and then update.
- **Update now** takes a fresh health baseline and runs Omarchy's own `omarchy update` in a terminal. Update Guard never runs sudo and never changes packages itself.

**After you update**

- After every update (it reads `/var/log/pacman.log`, so updates from a terminal count too), it runs the health checks again and compares them with the last good baseline.
- A check that passed before and fails now is run a second time after 45 seconds; only a failure that stays is reported. A failure that already existed before the update is never blamed on it.
- If the update needs a restart (a new kernel), it checks again after you restart.
- When something broke: a red shield, a notification, the open issues that describe the same thing, **Report on GitHub** (a prefilled, redacted issue: machine model, versions before and after, the checks table; never your hostname, username, network names or serials), **Copy report**, and **Roll back**, which opens Omarchy's own `omarchy snapshot restore` and tells you which snapshot to pick.
- **Recent updates** keeps a short history: what each update moved, and whether everything kept working.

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

The built-in update icon comes back. Update Guard's own files are in `~/.local/state/omarchy/update-guard` and `~/.cache/omarchy/update-guard`; delete them if you like.

## Settings

In the bar settings:

- **Always show the shield** (on). Off shows it only when there's something to say.
- **Check known issues before an update** (on). Reads public GitHub issues; no sign-in, nothing about your machine is sent.
- **Notify me** (on). When something broke after an update, and when a watched issue is closed.
- **Check every (hours)** (6).

## Privacy and safety

- Read-only: `checkupdates` runs against a private database in `$XDG_RUNTIME_DIR` (never the real one, never the pacman lock); health checks only read.
- The only network requests are to `api.github.com` for public Omarchy issues, with ETag caching, so a check that finds nothing new costs nothing.
- Everything from GitHub is shown as plain text and trimmed before display.
- No dependencies beyond what Omarchy ships (Python 3, pacman-contrib).

## Keys

In the panel: `u` update, `r` check again, `Esc` close. Right-click the shield to check again.
`omarchy-shell shell toggle io.github.itscallssh.updateguard` opens the panel from a key binding.

## Tests

```bash
node test/run.js
```

## License

MIT
