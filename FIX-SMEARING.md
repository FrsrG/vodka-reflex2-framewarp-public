# Fixing the smearing with Frame Warp + frame generation

**Playing through the VODKA launcher?** The [one-command setup](README.md#one-command-setup-works-with-the-vodka-launcher)
does all of this in place, in your existing folder. The steps below are the manual route with its own launcher.

For anyone who set up Frame Warp with this repo's README on stock VODKA and gets:

- a dotted outline or ghosting around the character when you turn the camera,
- a smeared or stretched band along the top or bottom of the screen,
- streaks along the screen's edges on fast turns.

**No setting fixes this on stock VODKA.** The fixes are code changes, so they need the patched build
`vodka-fw.exe` from [tomk134/vodka-fw](https://github.com/tomk134/vodka-fw). Setting `LARP_FRAME_WARP_ORBIT` or
`LARP_FRAME_WARP_PITCH` on stock VODKA does nothing; only the patched build reads them.

The setup below installs it into its own folder, `%USERPROFILE%\Vodka-FW`, next to your current VODKA. Your
current install is not touched, so you can always go back.

## What it fixes

| What you see | Cause | Fix in the patched build |
|---|---|---|
| Outline / ghosting around the character | In third person the warp moves the eye around the character, which uncovers a strip beside her that NVIDIA's runtime leaves as old pixels behind a dotted fade | The warp only turns the picture (`LARP_FRAME_WARP_ORBIT=0`) |
| Band at the top or bottom of the screen | A stick pushed sideways is never quite level; the warp treated that as a tilt the camera never made and pushed the whole picture up or down | No up/down turn predicted from the stick (`LARP_FRAME_WARP_PITCH=0`) |
| Streaks along the edges | The warp repeated the edge line of the picture | Mirrored margin around the warp's inputs |
| Frame generation smearing warped frames | Frame generation built its frames from the unwarped view | A distortion field for DLSS frame generation |

## Before you start

- Close the game.
- You need your game dump folder (the one with `game_scarlett_master.exe`) and your `nvngx_latewarp.dll`
  (the one in your VODKA `dlss` folder).
- Keep about 20 GB free: the new folder builds its own shader and pipeline caches.

## 1. Find your current data and cache folders

Open PowerShell in your current VODKA folder (the one with `vodka.exe`) and run:

```powershell
.\vodka.exe config
```

Write down the `data_dir` and `cache_dir` lines. With the VODKA launcher the defaults are
`%LOCALAPPDATA%\larp\data` and `%LOCALAPPDATA%\larp\cache`.

## 2. Copy your saves and settings (before installing)

The patched setup keeps its saves and settings in `%APPDATA%\Vodka\data`, not where the launcher keeps them.
Copy yours there first, so the installer finds your settings and only changes the ones it needs. Put your
`data_dir` from step 1 in the first line:

```powershell
$old = "$env:LOCALAPPDATA\larp\data"
$new = "$env:APPDATA\Vodka\data"
New-Item -ItemType Directory -Force "$env:APPDATA\Vodka" | Out-Null
if (Test-Path $new) { "already there: $new (nothing to copy)" } else { Copy-Item $old $new -Recurse; "copied to $new" }
```

This copies; your original saves stay where they are.

## 3. Run the installer

In PowerShell:

```powershell
irm https://raw.githubusercontent.com/tomk134/vodka-fw/main/install.ps1 | iex
```

It asks two things:

1. **Your game folder.** Paste or drag the folder with `game_scarlett_master.exe`.
2. **`Path of nvngx_latewarp.dll`**, if you don't have THE FINALS installed. Paste the path of the one in your
   VODKA `dlss` folder, for example `C:\...\vodka-win64\dlss\nvngx_latewarp.dll`. It is only copied if it is
   signed by NVIDIA.

It downloads VODKA v0.7.0 and the runtimes from their publishers and the patched build from the release, and
checks the SHA-256 of each. Then it sets in your settings: DLSS Quality, Ray Reconstruction on, Reflex boost,
Frame Warp on, motion blur and aim vignette off, and frame generation 4x on RTX 50, 2x on RTX 40, off on older
cards (for RTX 20/30 see step 5). Your old settings file is kept beside it as a backup.

## 4. Optional: skip the long first start

The first start compiles shaders and pipelines, which can take 20 minutes or more. If your current VODKA is
already **v0.7.0**, copy your caches into the new folder instead. Put your `cache_dir` from step 1 in the first
line:

```powershell
$oldCache = "$env:LOCALAPPDATA\larp\cache"
$newCache = "$env:USERPROFILE\Vodka-FW\cache"
robocopy "$oldCache\pipelines" "$newCache\pipelines" /E /NFL /NDL /NJH /NJS
robocopy "$oldCache\shaders" "$newCache\shaders" /E /NFL /NDL /NJH /NJS
```

On an older VODKA version this does not help: v0.7.0 translates its shaders again either way.

Also copy over, if you have them:

- `bindings.ini` (your keyboard and mouse controls) from your old VODKA folder into `Vodka-FW`.
- Your `mods` folder (for example `WeatherFix.dll`) into `Vodka-FW\mods`.

## 5. RTX 20 and 30 cards: frame generation

The installer turns frame generation off on RTX 20/30 because those cards need VODKA's MFG-Unlocker, which it
does not install. To add it (not tested on an RTX 20/30 card with the patched build yet):

1. In PowerShell:
   ```powershell
   cd "$env:USERPROFILE\Vodka-FW"
   powershell -NoProfile -ExecutionPolicy Bypass -Command "& '.\scripts\get-runtimes.ps1' -Components MFG"
   ```
2. Open `Vodka-FW\launch.ps1` in Notepad. Below the line `$env:LARP_FRAME_WARP_WITH_FG = '1'` add this line
   and save:
   ```powershell
   $env:LARP_MFG_UNLOCKER = Join-Path $here 'mfg\MFGUnlocker.dll'
   ```
   It has to go in this file: `launch.ps1` clears every `LARP_` variable set anywhere else, Windows'
   environment variables included.
3. Start the game (step 6), open F10 and set Frame generation to 2x.

## 6. Play

Start the game with **`Vodka-FW\play.cmd`**. Do not use the `vodka-launcher.exe` in that folder: it starts
the unpatched `vodka.exe` without these settings.

Switches, if you want them (for example `play.cmd -Orbit 1` in a terminal in that folder):

| Switch | What it does |
|---|---|
| `-Orbit 1` | VODKA's own third-person warp: the character stays put, but the outline comes back. Values between 0 and 1 blend the two |
| `-Pitch 1` | The warp also makes the up/down turn it predicts from the stick (the top/bottom band comes back) |
| `-NoWarp` | No Frame Warp while frame generation runs |
| `-Stock` | Runs the unpatched VODKA v0.7.0 with the same settings |

## Check that it worked

- In game press F10 and turn the camera a little: the Frame Warp line reads **NVIDIA Reflex 2 (NGX)**.
- In PowerShell, while the game runs or after it closes:
  ```powershell
  Select-String "$env:APPDATA\Vodka\logs\play.log*" -Pattern "fw-v0.7.0|LARP_FRAME_WARP_(ORBIT|PITCH)|NGX feature 15" | ForEach-Object Line
  ```
  You should see a build id with `fw-v0.7.0`, `LARP_FRAME_WARP_ORBIT ... part=0.0`,
  `LARP_FRAME_WARP_PITCH ... part=0.0`, and `NGX feature 15 created` once you are in the world.

With the orbit fix the character no longer has an outline, but she leans slightly with a fast turn (at most
the warp's angle, about 30 pixels at 2560 wide around 35 fps). That is the trade-off.

## Updating and going back

- **Update:** run the same `irm` command again. It keeps a backup of your settings and changes only the values
  it sets.
- **Go back:** start your old VODKA the way you did before; it was not changed. Progress made in `Vodka-FW` is
  saved in `%APPDATA%\Vodka\data\7952987A\saves`, so copy that `saves` folder back to your old data folder if
  you want to keep it.
- **Remove:** delete `%USERPROFILE%\Vodka-FW` (and `%APPDATA%\Vodka` if you don't want its saves and logs).

Experimental: NVIDIA does not support Frame Warp and frame generation together, and this is not an official
VODKA release.
