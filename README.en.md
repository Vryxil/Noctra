[Español](README.md) · **English**

# NOCTRA

A desktop shell for Arch Linux and Hyprland. One single piece: bar, notifications, wallpaper gallery, dashboard, clipboard, player, settings, performance, power, lock screen, file picker and login screen, all in the colors of whatever wallpaper you have on.

![Dashboard](docs/en/dashboard.jpg)

| Player | Gallery |
|---|---|
| ![Player](docs/en/player.jpg) | ![Gallery](docs/en/gallery.jpg) |
| **Settings** | **File picker** |
| ![Settings](docs/en/settings.jpg) | ![File picker](docs/en/files.jpg) |

NOCTRA speaks English and Spanish. It follows the language of your system; to choose it yourself, go to Settings → Language. The login screen, the installer and the `noctra` command follow along.

## Install

You need Arch Linux with Hyprland 0.55 or later (Lua configuration).

```bash
curl -fsSL https://raw.githubusercontent.com/Vryxil/Noctra/main/get.sh | bash
```

It shows what it is about to do and asks before installing packages or touching anything outside your home folder. To see it all without changing anything:

```bash
curl -fsSL https://raw.githubusercontent.com/Vryxil/Noctra/main/get.sh | bash -s -- --dry-run
```

Options go after `-s --`. To leave parts out: `--no-kitty`, `--no-dolphin`, `--no-sddm`, `--no-dialogs`, `--no-optional`. The AUR is only used with `--aur`. If you would rather clone the repository, `./install.sh` takes the same options.

## Update

```bash
noctra update
```

If the terminal says it cannot find `noctra`, open another one with `Super + Q`: the command lives in `~/.local/bin`, and only terminals opened after installing can see it. Updating is the same as installing again: it adds new files, replaces the ones that changed and removes the ones no longer used. Your settings, `binds.lua` and `user.lua` stay as they are.

`noctra doctor` checks the installation.

## Shortcuts

| | | | |
|---|---|---|---|
| `Super + Space` | Find and open applications | `Super + ,` | Settings |
| `Super + A` | Dashboard | `Super + P` | Performance |
| `Super + N` | Notifications | `Super + K` | Power profile |
| `Super + W` | Wallpapers | `Super + Esc` | Suspend, restart or shut down |
| `Super + V` | Clipboard | `Super + L` | Lock |
| `Super + R` | Player | `Super + F` | Fullscreen |
| `Super + Q` | Terminal | `Super + E` | Files |
| `Super + Alt + arrows` | Volume and brightness | `Super + Alt + M` | Microphone |

| Screenshots | |
|---|---|
| `Print` | Choose between an area, a window or the screen |
| `Shift + Print` | The whole screen, right away |
| `Alt + Print` | The active window, right away and with transparent corners |
| `Super + Shift + C` | Same as `Print`, for keyboards without it |

They go to the clipboard and to `Screenshots`, inside your pictures folder (`Capturas` if NOCTRA started out in Spanish). Both can be changed in Settings → Screenshots.

The full list, including your own, is in Settings → Shortcuts. To change them, write the ones you want in `~/.config/hypr/noctra/binds.lua`: they take priority over the defaults. Your own Hyprland settings go in `user.lua`, next to it.

Hyprland uses `Super + V` and `Super + P` by default for floating and pseudo windows: they move to `Super + Shift + V` and `Super + Shift + P`.

In the player, the arrows change track and `Shift + arrows` change application.

## Wallpapers

`Super + W` opens the gallery. When you pick one, the colors of the whole system come from it. The trash button, or `Delete` twice, deletes the file for good, whether it is yours or a download from Wallhaven. Folders, automatic changes and the two optional sources are in Settings → Wallpapers.

**Wallhaven** adds an online shelf, “Online”: open it and type, in Spanish too, or browse the latest, the toplist, what is hot or a random pick without typing anything. Downloads go to the folder you choose.

**Wallpaper Engine** brings to life the wallpapers you have on Steam. When you turn it on, it downloads and sets itself up (about 220 MB, 530 MB on disk) and its shelf appears in the gallery.

- You need Wallpaper Engine in your Steam library. Wallpapers are chosen and downloaded there; NOCTRA only reads them.
- Videos, scenes and web pages work. Those that are a Windows program do not.
- They stop when a window is fullscreen and while the session is locked; also when unplugged, if you want.
- It looks for a new version every 2 days. You can set it to manual, have updates install themselves, or just be told. If a new version does not work, the previous one stays.
- When you turn it off, you choose whether to delete everything it downloaded. It lives in `~/.local/share/noctra/live`, and a waywallen you already had is left alone.

## Uninstall

```bash
noctra uninstall --dry-run
```

```bash
noctra uninstall
```

It removes everything: files, settings, services it enabled, themes, caches and the packages it installed, with all their dependencies, including any that came later with system updates. What was there before goes back in place. The preview lists it all, and warns you if those packages include something you may use every day, such as the terminal or the login screen.

Wallpaper Engine, if you turned it on, goes with the rest. Your screenshots, the wallpapers you downloaded and the ones from Steam are yours and are not touched. Apart from that, only the packages you already had and those another program needs are kept. `--keep-packages` keeps the ones NOCTRA installed; `--keep-data` keeps your preferences and a copy of anything you edited. If you deleted the installation by hand, `./uninstall.sh` from the repository does the same.

## Good to know

- **Open and save dialogs.** NOCTRA acts as the file picker through `xdg-desktop-portal`. Firefox, GTK 4 and Qt applications use it as is. Those that draw their own GTK dialog receive the palette. An application that is already open picks it up when restarted.
- **Telegram.** With “System accent color” on in its chat settings, it takes NOCTRA's accent when it starts: after changing the wallpaper, quit it completely and open it again. The Arch package gets it when opened from NOCTRA's launcher.
- **Screen sharing.** When OBS, a browser or a video call wants to see something, NOCTRA asks what: a screen, a window, a workspace or an area you draw. “Do not ask again” lets that application remember the choice.
- **Administrator password.** NOCTRA asks for it when an application needs permission, in place of whichever polkit agent you had. Turn it off in Settings → Power and lock. `sudo` in a terminal still asks in the terminal.
- **Weather.** The dashboard shows the sky of your city; press the card and the next hours give way to the next days. The city, the units and the switch are in Settings → Weather. Without a city, or switched off, nothing is asked.
- **Notes.** On the dashboard, press the card or `Tab` and write; `Enter` keeps the note, and so does leaving halfway. They stay on your machine, in `~/.local/state/noctra/notes.txt`, one per line. Uninstalling deletes them, unless you use `--keep-data`.
- **Dark mode.** Browsers and applications follow the mode in Settings → Color. Those set to a fixed light or dark in their own preferences ignore the system.
- **Pointer.** It comes from the wallpaper, like everything else, and changes with it. In Settings → Color you choose its size or turn it off, and then the one you had comes back. An application that is already open may not notice until you restart it.
- **Fullscreen and lock.** Notifications wait silently, and afterwards a single one tells you what arrived; critical ones do show over fullscreen. While the session is locked, the only thing you can do is unlock it: `Enter` or a click brings up the password, and no shortcut responds, not even volume, brightness or media.
- **DNS.** The one in Settings → Network applies while NOCTRA is running, without a password and without touching the saved network profile.
- **Dolphin** takes the new colors in the next window you open. Kitty and Hyprland, right away.
- **Clipboard.** The history lives in memory. Anything password managers mark as secret, or that looks like a key, is discarded.
- **External monitors.** Brightness and color over DDC/CI need `ddcutil` and permission on `/dev/i2c-*`. Only the controls the monitor declares are shown.
- **Modest hardware.** Settings → Motion → Effects → Reduced: opaque surfaces, no 3D and much shorter animations.

## Structure

```
engine/        noctrad: palette, thumbnails, clipboard, sensors, brightness, file and screen portals (C++/Qt)
  templates/   what is generated for Kitty, Dolphin, GTK, Hyprland and SDDM
shell/         the interface (Quickshell/QML)
  design/      tokens: color, type, motion, icons
  components/  shared pieces
  core/        state, preferences, language, connection to the engine
  services/    audio, network, power, notifications… a single instance of each
  modules/     one module per folder
  surfaces/    bar, pop-up notifications, screenshots, files, sharing, permissions
  lock/        lock screen with PAM
  i18n/        the English book: Spanish is written in the code
integrations/  Hyprland, Kitty, SDDM, systemd, portal
installer/     installation with a record of changes
uninstaller/   restoration from that record
assets/        original wallpapers and sounds
```

The visual rules are in [DESIGN.en.md](DESIGN.en.md).

To work on the code without installing, `tools/dev.sh` builds the engine and starts the shell from this folder, reloading on save. After changing a shader, run `tools/build-shaders.sh`; after changing a text, `tools/check-lang.py` tells you what is left to translate.

## Credits

Designed and developed by [Vryxil](https://github.com/Vryxil).

Animated wallpapers are the work of [waywallen](https://github.com/waywallen/waywallen), with its image, video and glTF plugins (MIT license), and of [Open Wallpaper Engine](https://github.com/waywallen/open-wallpaper-engine), the plugin that understands Wallpaper Engine scenes and pages (GPL 2). Both are by [hypengw](https://github.com/hypengw). NOCTRA does not include them: it downloads them from their pages if you turn the feature on.

Weather data by [Open-Meteo](https://open-meteo.com/) (CC BY 4.0).

## License

Copyright 2026 Vryxil. NOCTRA is free software under the [GPL 3 license](LICENSE): you can use it, change it and share it under those same terms. The icons, sounds and wallpapers are original and carry the same license.
