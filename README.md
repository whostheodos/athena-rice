# athena-rice

My Hyprland setup, cleaned up so you can start from it. Greek numerals for workspaces, an owl in the corner, and three palettes that change everything at once.

![Two terminals side by side in the Athena Night palette, with the bar on top](docs/night.png)

- Bar, launcher, control centre and volume popup in Quickshell
- Wi-Fi, bluetooth, sound, brightness and a pomodoro timer in the control centre
- One JSON file for each palette. It colours Hyprland, kitty, GTK, Qt, btop, notifications, the lock screen and the wallpaper
- The wallpapers are drawn by a Python script, so they match the palette. You can [use your own picture](#wallpaper) too
- Hyprland config in Lua, one short file per topic

| Bronze Aegis | Marble Dawn |
| --- | --- |
| ![The same desktop in warm brown](docs/bronze.png) | ![The same desktop in a light palette](docs/dawn.png) |

| Launcher | Control centre |
| --- | --- |
| ![The launcher with a list of apps](docs/launcher.png) | ![The control centre open on the right](docs/control.png) |

I wrote a longer guide on my site: [My Hyprland rice, and how to set it up](https://theodosdev.com/blog/my-hyprland-rice-and-how-to-set-it-up/).

## Install

For Fedora 44. I use it on a laptop with an AMD GPU and haven't tried anything else.

```bash
git clone https://github.com/whostheodos/athena-rice ~/athena-rice
cd ~/athena-rice
./bootstrap.sh    # packages and fonts, asks for sudo
./install.sh      # links the configs
```

Log out and pick Hyprland at the login screen.

`bootstrap.sh` turns on two COPR repos, `sdegler/hyprland` and `errornointernet/quickshell`. Read it before you run it. On another distro, install the same packages yourself and run only `install.sh`. You need Hyprland 0.55 or newer for the Lua config, and Quickshell 0.3.

`install.sh` makes links to this folder, so don't delete it after. If you already had a config, it is moved to `~/.local/state/athena/backup/`. GTK and Qt colours change in your other desktop too.

## Keys

| Keys | |
| --- | --- |
| `SUPER + Return` | terminal |
| `SUPER + D` | launcher |
| `SUPER + Space` | control centre |
| `SUPER + /` | every keybind |
| `SUPER + Q` | close window |
| `SUPER + F` | fullscreen |
| `SUPER + V` | float |
| `SUPER + H J K L` | move focus |
| `SUPER + CTRL + H J K L` | move the window |
| `SUPER + 1` to `0` | workspaces |
| `SUPER + SHIFT + 1` to `0` | send the window there |
| `SUPER + S` | scratchpad |
| `SUPER + SHIFT + S` | screenshot a region |
| `SUPER + SHIFT + R` | record the screen, again to stop |
| `SUPER + SHIFT + V` | clipboard history |
| `SUPER + SHIFT + T` | next palette |
| `SUPER + SHIFT + W` | choose a wallpaper |
| `SUPER + Escape` | lock |
| `SUPER + SHIFT + E` | power menu |

Caps Lock is Escape. You can change that in `hypr/modules/input.lua`.

## Change things

| What | Where |
| --- | --- |
| Screen scale | `hypr/modules/monitors.lua` |
| Keyboard layout, touchpad | `hypr/modules/input.lua` |
| Keybinds, default apps | `hypr/modules/binds.lua` |
| Gaps, borders, blur | `hypr/modules/look.lua` |
| Colours | `palette/*.json` |
| Wallpaper | `wallpaper ~/Pictures/cat.jpg`, see [below](#wallpaper) |
| Bar | `quickshell/components/Bar.qml` |

Hyprland and the bar reload when you save. After changing a palette, run `theme` with its name:

```bash
theme bronze-aegis    # or athena-night, marble-dawn, cycle
```

To make your own palette, copy one of the JSON files, change `id`, `name`, `short` and the colours, and add the id to `THEMES` in `scripts/theme.sh`.

## Wallpaper

Use your own picture (png, jpg or webp):

```bash
wallpaper ~/Pictures/cat.jpg
```

It stays when you change the palette, and the lock screen uses it too. Pictures in `~/Pictures/Wallpapers` also show up in the `SUPER + SHIFT + W` menu.

```bash
wallpaper next     # draw a new one from the palette
wallpaper reset    # back to the palette's own wallpaper
```

If you installed before December 26, run `git pull` and `./install.sh` to get the `wallpaper` command.

## Bar rendering

The bar uses software rendering because it works everywhere. For the GPU, run `ATHENA_GPU=1 scripts/bar.sh`.

## Uninstall

Delete the links in `~/.config/hypr`, `~/.config/kitty`, `~/.config/wofi`, `~/.config/quickshell/athena`, `~/.local/bin/theme` and `~/.local/bin/wallpaper`, then move your files back from the backup folder.

## License

MIT. See `LICENSE`.
