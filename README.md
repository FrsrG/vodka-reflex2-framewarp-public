# Reflex 2 Frame Warp on VODKA (GTA VI) with a controller and 4x frame generation

How to turn on the experimental NVIDIA Reflex 2 Frame Warp that VODKA v0.6.0 has built in, and what it
measured on one PC. This is a setup guide and test notes, not a mod: nothing here changes VODKA.

**Smearing, ghosting or bands at the top and bottom with frame generation?** No setting fixes that on stock
VODKA. See [FIX-SMEARING.md](FIX-SMEARING.md) for the patched build and how to move to it with your saves.

## One-click setup (works with the VODKA launcher)

For VODKA v0.7.0, if you play through `vodka-launcher.exe`. Close the game and the launcher, then:

**Download [vodka-fw-setup.exe](https://github.com/tomk134/vodka-reflex2-framewarp-public/releases/latest/download/vodka-fw-setup.exe) and run it.**
Everything it needs is packed inside (the patched `vodka.exe` and `nvngx_latewarp.dll`), so it downloads nothing
and asks for no sign-in. It finds your VODKA folder, or opens a window to pick it. Run it again and type `U` to undo.
It is not code-signed, so Windows SmartScreen may say "Windows protected your PC": click **More info**, then
**Run anyway**. Its source is in [`setup/`](setup/), and the release lists its SHA-256.

Or do the same from PowerShell, without downloading an exe:

```powershell
irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1 | iex
```

It finds your VODKA folder (or asks for it) and sets everything up in place. Saves, cache and settings stay where they are:

- `vodka.exe` becomes the patched build that fixes the ghosting around the character and the bands at the top
  and bottom. Your original is kept beside it as `vodka-stock.exe`.
- `nvngx_latewarp.dll` is downloaded into your `dlss` folder if it is not there (SHA-256 and NVIDIA signature checked).
  By default that is the copy bundled in this repo; add `-Steam` to take it from Steam instead (see below).
- `frame_warp = on` is added under `[picture]` in `settings.ini` (a copy is kept as `settings.ini.before-fw`).
- No environment variables are needed: since build 5, warp with frame generation and both smearing fixes are
  built into the patched `vodka.exe`.

**F10 stuck on "calibrating camera..."?** With frame generation on, that means the warp is not running at
all: `LARP_FRAME_WARP_WITH_FG=1` never reached the game. Run the setup again; build 5 does not need the variable.
It still says calibrating for a moment after loading, in menus and cutscenes, and while driving, which is normal.

Then open the launcher and press Play as usual. In game, F10 should say "NVIDIA Reflex 2 (NGX)".

- **Another folder:** `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Path 'D:\Games\vodka-win64'`
- **Undo:** `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Uninstall`
- **DLL from Steam:** `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Steam`
  downloads [DepotDownloader](https://github.com/SteamRE/DepotDownloader) to a temporary folder and pulls only
  `nvngx_latewarp.dll` out of THE FINALS (it has to be in your Steam library; it is free). A white DepotDownloader
  window shows Steam's QR sign-in: scan it with the Steam app. The script never sees your sign-in, and it only does
  this when you add `-Steam`. Close that window and it uses the bundled copy instead.
- **After a VODKA update** in the launcher, `vodka.exe` is the original again: run the command once more. The fix
  is built for v0.7.0 only and the script refuses other versions.

Tested on stock VODKA v0.7.0 started from `vodka-launcher.exe`: the patched build loaded, Frame Warp ran with
4x DLSS frame generation, and the undo put the original back. The Steam route was tested up to the QR sign-in.

### Experimental: build 10, steady slow pans, VODKA or Whiskey, settings in F10

A pre-release, [`v0.7.0-fw10-experimental`](https://github.com/tomk134/vodka-reflex2-framewarp-public/releases/tag/v0.7.0-fw10-experimental).
It is for the reports of **micro jitter when panning slowly**, of the picture feeling **laggy on slow turns**, and
of F10 sitting on **"calibrating camera..."** while walking with a controller.

**What was wrong** (read from a 12,800-frame log of build 6 on one PC):

- With a controller the warp had nothing to go on for 84 to 90% of slow and medium pan frames, and 42% of fast
  ones. It learned a fixed "degrees per stick unit" and dropped it every time the game's camera did not follow
  that number, which it rarely does: the game eases and speeds up its stick camera. So the warp switched on and
  off, and F10 said "calibrating".
- With a mouse on a slow pan there are only one or two counts between a frame and its warp. One count more or
  less from frame to frame was 10% of the camera's own step at 5 degrees a second and 82% at 0.8 (simulated).
- Without draw ahead (build 5) the warp ran a few milliseconds sooner or later after each frame's input, and
  the shift it made went up and down with that.

**What build 10 does:**

- **Controller:** the turn is foretold from how fast the game's own camera is turning (smoothed over about a
  quarter of a second on a slow pan, about a frame on a fast turn), scaled by how the stick is held now against
  how it was held over the last frame. No calibration, so no "calibrating" with a stick. Letting go or pushing
  the other way stops it at once.
- **Mouse:** the speed is read over as many reports as make sixteen counts (up to 150 ms on a slow pan), and a
  few counts since the frame are taken as that speed over an even time. Flicks still use the counts themselves.
- **Stops and turn-arounds:** when you let go of the stick or push it the other way, the lead is taken back
  as far as the camera's own last steps hide it, and the rest settles about twice as fast as before. Not
  gone: when the game stops its camera dead within one frame, the picture is still seen to slide back for
  about seven frames (up to 1 degree after a fast turn).
- **Even timing** is used with draw ahead and without.
- **Very slow turns** (under 4 degrees a second, fading to nothing under 1) are not foretold: a lead that small
  cannot be seen, and its unevenness can.
- **Settings in the game:** F10, Picture now lists *Reflex 2 Frame Warp* (on/off), *Frame Warp draw ahead*
  (off, 0.4, 0.7, 1.0, 1.5, 2.0) and *Frame Warp reach* (the most the warp turns a frame: 1.0 to 4.0 degrees,
  1.9 unless set; higher follows fast turns further and smears more at the edges). They are `frame_warp`,
  `frame_warp_ahead` and `frame_warp_reach` in `settings.ini`.
- **Frame generation up to 6x** (5x and 6x need a card and driver that offer them).
- **Whiskey:** the same changes built on [Whiskey](https://github.com/nerofrizzy/Whiskey) v0.1.1.

**Install it** (close the game and the launcher first). The setup finds a VODKA or a Whiskey folder by itself
and asks which one if it finds neither:

```powershell
# VODKA: -Experimental installs build 10 in place of build 5
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Experimental
# Whiskey (it has only build 10)
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Target whiskey
```

Options: `-Target vodka` or `-Target whiskey`, `-Path 'D:\Games\...'`, `-Ahead 1.0`, `-Reach 2.5` (written to
`settings.ini`), `-Uninstall`. Or download `vodka-whiskey-fw-setup.exe` from the release: it packs both builds,
downloads nothing, and takes `--vodka`, `--whiskey`, `--ahead`, `--reach` and `--uninstall`. Run the script
without `-Experimental` to go back to build 5 on VODKA, or with `-Uninstall` for the original.

**About antivirus warnings:** the setup exe is not code-signed and carries two patched programs packed inside
that it writes over another program's exe. Machine-learning antivirus engines flag that shape, Microsoft
Defender among them (the build 5 setup was flagged by 9 of 69 engines on VirusTotal, all of them heuristic
names). If you would rather not run it, use the PowerShell lines above, which are a readable script, or put the
exe in place yourself.

**What was tested:** both builds compile clean and the warp's unit tests pass; a simulation of the new
predictor (29 frames a second, uneven frame and warp timing) gives a lead that changes by 0.2 to 2.5% of the
camera's own step from frame to frame with a stick and 0.6% with a mouse at 5 and 15 degrees a second; both
setups were run against scratch copies (install, settings, uninstall); the Whiskey build starts and loads the
game on one PC (RTX 5070 Ti). **Not tested:** how it feels in play, any other PC or card, Linux. That is what
this pre-release is for: if it is worse than build 5 or 6 for you, say so in an issue with your
`%APPDATA%\Vodka\logs\play.log` (or Whiskey's) and what you play with.

### Experimental: draw ahead (build 6)

Build 5 above is the one to use. Build 6 adds **draw ahead** on top of it and is a pre-release: it was tested on
one PC only. To try it, close the game and the launcher and run:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Experimental
```

To go back to build 5, run the normal PowerShell command again; `-Uninstall` puts the original
back as before. By hand: take `vodka-fw.exe` from the
[v0.7.0-fw6-experimental release](https://github.com/tomk134/vodka-fw/releases/tag/v0.7.0-fw6-experimental),
rename it to `vodka.exe` and put it over yours (keep a copy). `vodka-fw-setup.exe` and the Linux script still
install build 5.

**How it works.** Frame Warp shifts the finished picture, just before it is shown, to where your newest camera input says the
camera is by now. It may only shift a little (about 0.7 degrees on foot in third person at some 37 real frames
a second), because a shift uncovers parts of the scene that were never drawn. In a fast turn the camera moves
several degrees while a frame is made, so the warp makes up only a small part of the delay.

Draw ahead works one step earlier:

1. **Before the game draws a frame**, the build takes how fast you are turning (mouse counts over the last
   8 to 40 ms, or the stick's position) and how long it will be until this frame is warped (measured, about
   12 to 17 ms here), and turns the camera the frame is drawn with that far ahead, times 0.7.
2. **Only the camera everything draws from is turned** (the game's shared camera, for the moment it is stored).
   The camera the game itself keeps, which the next frame starts from, is left alone, so nothing drifts and the
   character, the hair and the aim are all drawn from the same turned camera.
3. **The turn is capped at what the warp can shift.** If the guess was wrong (you let go of the stick), the warp
   can take the whole of it back, so the picture does not run past your input.
4. **The warp then makes up only what is left** between the frame as drawn and your newest input. Drawn ahead
   and warp add up, so the picture can lead the game's own camera by up to twice the warp's limit, and the
   drawn-ahead half is a real render: it uncovers nothing and smears nothing.
5. **The lead is built up and wound down gently.** It grows over about 50 ms and is taken back no faster than
   the camera itself is still moving, so starting, stopping and reversing a turn do not show as a jump.

**What it measured.** Measured on one PC (Ryzen 7 9800X3D, RTX 5070 Ti, 2560x1440, DLSS Quality + Ray Reconstruction + 4x frame
generation, 36 to 41 real frames a second, third person), from the build's own per-frame log:

| | turning frames | one-frame jumps over 0.4 degrees | backward steps |
|---|---|---|---|
| Stick, on foot | 942 | 17 (1.8%) | 0 |
| Stick, in a car | 398 | 0 | 0 |
| Mouse | 166 | 8 (4.8%) | 0 |

The stick-on-foot row is from the build before the last one, which has the same stick code; the other rows are
from the released file. The biggest draw-ahead turn was 0.84 degrees. On recordings the hair and the character
stay attached through turns, and on the shooting range shots land on the reticle.

**Not tested:** any other PC or graphics card, first person, frame rates far from 37, Linux. The real
end-to-end delay was not measured (that needs a camera or NVIDIA LDAT), so "feels more direct" is all that
can be said for it. If the camera feels jerky or floaty, go back to build 5.

**Settings.** Settings, as environment variables: `LARP_FRAME_WARP_AHEAD` (0 to 2, 0.7 unless set, **0 turns draw ahead
off**), `LARP_FRAME_WARP_AHEAD_REACH` (the cap, in warp limits, 0 to 4, 1 unless set; above 1 the picture can
run past the input) and `LARP_FRAME_WARP_AHEAD_ORBIT` (how much of the orbit around the character the turned
camera follows on foot, 0 to 1, 1 unless set).
Set one as a Windows user variable and restart the launcher, for example `setx LARP_FRAME_WARP_AHEAD 0`.
The idea comes from chasm's [reflex2-framewarp-reshade](https://github.com/chasmlol/reflex2-framewarp-reshade).

### Linux (experimental)

For VODKA v0.7.0 started with `linux/run.sh` (Proton or Wine). From the folder with `vodka.exe` and `linux/run.sh`:

```bash
curl -fsSL https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install-linux.sh | bash
```

It swaps in the patched `vodka.exe` (original kept as `vodka-stock.exe`), puts `nvngx_latewarp.dll` in `dlss/`, turns on
`frame_warp` in `~/.local/share/vodka/data/7952987A/settings.ini`. Start the game with `linux/run.sh` as usual.
Undo: add `| bash -s -- --uninstall`.

**Not tested on a Linux PC.** The script's steps were checked, but nobody has confirmed that NVIDIA's Frame Warp
runs under Proton. Look for `frame warp (Reflex 2): NGX feature 15 created` in the terminal output; if it is missing,
Frame Warp is not running on your setup. Please open an issue either way.

You need one NVIDIA file, `nvngx_latewarp.dll`. The quickest way is straight from Steam in a few seconds,
without installing THE FINALS: see [Get the DLL from Steam](#get-the-dll-from-steam-without-installing-the-finals).

A copy is also bundled in `dlls/`. Run the unpack script to get it:

```
python tools/unpack.py .
```

That drops `nvngx_latewarp.dll` and `sl.latewarp.dll` into the current folder. Copy them into VODKA's `dlss` folder.

## Tested on

- VODKA v0.6.0 (build `88d765f72692-20261211220843`), Windows 11
- RTX 5070 Ti 16 GB, Ryzen 7 9800X3D, 32 GB RAM
- 2560x1440, DLSS Quality + Ray Reconstruction, DLSS Frame Generation 4x, Reflex Boost
- DualSense controller, third-person camera
- Base frame rate about 30-38 fps (before frame generation)

## Setup

1. **Get `nvngx_latewarp.dll`** — from Steam without installing the game ([below](#get-the-dll-from-steam-without-installing-the-finals)), from your own
   THE FINALS install, or by running `python tools/unpack.py .` for the bundled copy.
2. **Check the file** before using it:
   ```powershell
   Get-FileHash nvngx_latewarp.dll
   Get-AuthenticodeSignature nvngx_latewarp.dll
   ```
   Version 310.7.0.0 (THE FINALS, 10 December 2026) is SHA-256
   `4CD075C1602458F731480DB39C8C84965FB15C36E77C5ECC3304A6C199A893D2`, signed by NVIDIA Corporation.
3. **Copy it into VODKA's `dlss` folder**, next to `nvngx_dlss.dll`. `sl.latewarp.dll` is not needed.
4. **Turn it on** in `settings.ini`:
   ```ini
   frame_warp = on
   ```
5. **If you use frame generation**, also set this environment variable before launch. Without it VODKA skips
   the warp whenever frame generation is running:
   ```powershell
   $env:LARP_FRAME_WARP_WITH_FG = '1'
   ```

## Get the DLL from Steam without installing THE FINALS

`nvngx_latewarp.dll` (under 1 MB, signed by NVIDIA) ships with THE FINALS, Steam app 2073850.
[DepotDownloader](https://github.com/SteamRE/DepotDownloader) can pull just that one file from Steam's servers
instead of the roughly 48 GB game. THE FINALS has to be in your Steam library (it is free: add it from its store
page), but it does not need to be installed.

1. Install DepotDownloader once, then open a **new** PowerShell window so it is found:
   ```powershell
   winget install SteamRE.DepotDownloader
   ```
2. Make an empty folder and download only that file into it:
   ```powershell
   mkdir C:\reflex2-dll; cd C:\reflex2-dll
   'regex:(?i)(^|/)nvngx_latewarp\.dll$' | Set-Content latewarp-file.txt
   DepotDownloader -app 2073850 -qr -filelist latewarp-file.txt -dir finals-reflex2
   ```
   A QR code appears: scan it with the Steam mobile app and approve the sign-in, so no password is typed. If it
   will not scan (it needs dark on light), replace `-qr` with `-username <your Steam name>` and DepotDownloader
   asks for the password and Steam Guard code itself.
3. Find the file, then copy it into VODKA's `dlss` folder:
   ```powershell
   Get-ChildItem finals-reflex2 -Recurse -Filter nvngx_latewarp.dll | Select-Object -ExpandProperty FullName
   ```
4. Check it as in step 2 of Setup. A newer THE FINALS update may ship a newer version with another hash.

The filter and the command are the ones
[chasmlol/reflex2-framewarp-reshade](https://github.com/chasmlol/reflex2-framewarp-reshade) uses; its
`scripts/get-frame-warp-file.cmd` does the same in a console set up for the QR code.

## How to tell it is working

- **F9 overlay (full):** the `frame warp` line reads `calibrating` while loading, then `Reflex 2` with
  `input age` and `warp gpu` numbers once you turn the camera in the world.
- **Log:** `frame warp: NVIDIA Reflex 2 NGX backend initialized` and
  `frame warp (Reflex 2): NGX feature 15 created`, then a `telemetry` line every 5 seconds while it warps.
- **Per-frame trace:** `LARP_FRAME_WARP_TRACE=1` logs what the warp saw and applied for every frame.

A frame is only warped while your own input turns the camera. The camera swinging because the car turns is
not input, so driving without touching the right stick shows almost no warped frames.

## What it measured

60 seconds of fast right-stick turns on foot (about 170 degrees/s, 26.7 ms frames), from the per-frame trace:

| | Result |
|---|---|
| Turning frames that were warped | 93% |
| Warp applied per frame | median 1.0 deg, 90th percentile 1.5 deg |
| Share of each frame's turn made up | about 21% |
| Input age covered | about 11 ms |
| GPU cost | about 0.07 ms per warp |

So it does follow a controller, and at this frame rate it makes up roughly a fifth of each frame's turn.

## Camera response: Frame Warp on vs off

What Frame Warp changes is how soon a camera turn shows up on screen, so that is what is measured here.

**How it is measured.** With `LARP_FRAME_WARP_TRACE=1` VODKA logs, for every frame, how far the game's camera
turned and how far the warp moved the picture on top of that. Dividing the warp's angle by the camera's turn
speed gives how many milliseconds sooner the turn appears than it would without the warp. With Frame Warp off
that number is 0 by definition: every frame is shown exactly as it was drawn.

60 seconds of fast right-stick turns on foot, third person, 4x frame generation, warp limit raised to 4.4:

| | Frame Warp off | Frame Warp on |
|---|---|---|
| Camera turn speed in the test | about 171 deg/s | about 171 deg/s |
| Frame time (base) | 26.7 ms | 26.7 ms |
| Picture moved by the warp, per frame | 0 deg | 1.0 deg median, 1.5 deg 90th percentile |
| Camera turn shown sooner by | 0 ms | about 6 ms median, about 9 ms on the larger warps |
| Share of one frame's delay removed | 0% | about 21% |
| Newest stick input used | as old as the frame | about 11 ms newer than the frame's |
| Turning frames that were warped | - | 93% |
| GPU cost | - | about 0.07 ms per frame |

**What this does and does not show**

- It is the warp's own correction, computed from the game's log. It is not a button-to-screen measurement;
  that needs a sensor on the display, and the total delay it would show (render time, frame generation, the
  display) was not measured.
- Only camera turns made with the stick or mouse are sooner. Shooting, movement and the camera following a
  car keep their normal delay.
- These numbers are from the raised limit (4.4), which also caused heavy ghosting (see below). At the default
  limit the warp is capped at roughly 0.8 degrees per frame in third person at this frame rate, so on fast
  turns the gain is smaller: about 4 to 5 ms at 171 deg/s. A trace at the default limit has not been run yet.

## v0.7.0-fw4 fixes (VODKA v0.7.0)

Build 4 of `vodka-fw.exe` on VODKA v0.7.0 (`ad61e45`) has four fixes for Frame Warp + frame generation:

- **`LARP_FRAME_WARP_ORBIT`** — set to `0` so in third person the warp only turns the picture. Nothing is
  uncovered beside the character any more, which is where NVIDIA's runtime left old pixels behind a dotted
  fade. Set to `1` to restore VODKA's default behaviour.
- **Distortion field for DLSS frame generation** — corrects the warped frame so frame generation does not
  build its interpolated frames from shifted geometry.
- **Mirrored margin for screen edges** — fills the thin strip the warp uncovers at the edge of the screen
  with a mirrored copy instead of leaving it black or stale.
- **`LARP_FRAME_WARP_PITCH`** (new in build 4) — set to `0` so the warp makes no up/down turn predicted from
  the stick. A stick pushed sideways is never quite level, and VODKA's warp treated that small up/down part as
  a real camera tilt. The game's camera does not follow it, so the whole picture got pushed up or down and a
  band at the top or bottom of the screen had nothing to show (in a recording: the top 20 to 25 pixels in
  about 16% of frames while the scene was not tilting). This was the smearing and warping along the top and
  bottom edges. Left/right turning is warped as before and the mouse is not affected. Set to `1` to restore
  VODKA's default behaviour.

The installer's `play.cmd` sets both `LARP_FRAME_WARP_ORBIT=0` and `LARP_FRAME_WARP_PITCH=0`.

How to install it next to your current VODKA and keep your saves: [FIX-SMEARING.md](FIX-SMEARING.md).

## The warp limit and ghosting

`LARP_FRAME_WARP_MAX_DEG` (default 1.9) is scaled down by camera type and frame time. At about 36 fps in
third person the default works out to roughly 0.8 degrees per frame.

- **Raised to 4.4** (about 1.9 degrees per frame in third person): the camera felt more direct, but there was
  heavy ghosting around the character on fast turns with 4x frame generation.
- **Back at the default:** felt better overall, with much less ghosting.

The ghosting comes from the warp uncovering background behind the character that was never drawn, and frame
generation then building extra frames from that. The orbit fix (`LARP_FRAME_WARP_ORBIT=0`)
eliminates this by preventing the warp from uncovering those pixels in the first place. NVIDIA says Frame Warp
and Frame Generation are not compatible, so treat the combination as an experiment.

## For developers: interface header

[`include/latewarp_ngx.h`](include/latewarp_ngx.h) describes how Frame Warp is driven as an NGX feature: the
feature id (15), every parameter name with its type, the resource states, the camera matrices, and two inline
functions that set the parameters in the right order.

- **No NVIDIA code.** It was written from what two open-source integrations pass to the runtime (VODKA's
  `framewarp.rs` and chasmlol's reflex2-warp-lab), not from NVIDIA headers. NVIDIA has not published this
  interface, so a newer runtime may change it.
- **No NGX dependency.** You hand it four small functions that set values on your NGX parameter object, so it
  works with NVIDIA's NGX SDK or with your own binding, from C, C++ or FFI.
- **It compiles as C and C++** (MSVC, warnings as errors). It has not been run against the runtime from this
  header; the values are the ones VODKA v0.6.0 uses, which is what the measurements above ran on.

You still need `nvngx_latewarp.dll` yourself. It ships with THE FINALS. It is not in the NVIDIA driver or in
the public NGX/DLSS SDK; those only give you NGX itself. [Get it from Steam](#get-the-dll-from-steam-without-installing-the-finals) without installing the game.

## Notes

- Single-player only.
- VODKA's own description: best in first person at high fps without frame generation.
- Whether NVIDIA's licence allows using the THE FINALS runtime elsewhere is your own question to answer.
