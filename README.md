# Reflex 2 Frame Warp on VODKA (GTA VI) with a controller and 4x frame generation

How to turn on the experimental NVIDIA Reflex 2 Frame Warp that VODKA v0.6.0 has built in, and what it
measured on one PC. This is a setup guide and test notes, not a mod: nothing here changes VODKA.

**Smearing, ghosting or bands at the top and bottom with frame generation?** No setting fixes that on stock
VODKA. See [FIX-SMEARING.md](FIX-SMEARING.md) for the patched build and how to move to it with your saves.

## One-click setup for VODKA or Whiskey (build 21 / build 16)

> **Whiskey:** the Whiskey repository has been taken down. `whiskey-fw.exe` (build 16, for Whiskey v0.1.2) is
> still here for anyone who already has Whiskey v0.1.2, but it gets no updates for now. I'll add an update once
> Whiskey is merged into Tequila 0.3.0.

For VODKA v0.7.3 (build 21) or Whiskey v0.1.2 (build 16), played through their launcher.
Build 21 is the same set of changes moved to VODKA v0.7.3. **It builds clean and starts as far as the menu on one PC, but it has
not been played through yet**; `--uninstall` puts your original back.
Close the game and the launcher, then:

**Download [vodka-fw-setup.exe](https://github.com/tomk134/vodka-reflex2-framewarp-public/releases/latest/download/vodka-fw-setup.exe) and run it.**

1. It asks **which one you play**: type `1` for VODKA or `2` for Whiskey, then Enter.
2. It finds that folder (or opens a window to pick it), puts the patched exe in place and adds
   `nvngx_latewarp.dll`. Your original is kept beside it as `vodka-stock.exe` / `whiskey-stock.exe`.
3. It asks whether to **turn Reflex 2 Frame Warp on**. Type `Y` then Enter for on; just Enter leaves it **off**.
4. If Frame Warp is on, it asks whether you use the **truekeys** keyboard and mouse mod. Type `Y` then Enter
   if you do; just Enter leaves that **off**. See [Frame Warp with truekeys](#frame-warp-with-truekeys-optional-build-11).

Everything it needs is packed inside, so it downloads nothing and asks for no sign-in. Run it again and type `U`
to undo. It is not code-signed, so Windows SmartScreen may say "Windows protected your PC": click **More info**,
then **Run anyway**. Its source is in [`setup/`](setup/), and the release lists its SHA-256.

Or do the same from PowerShell, without downloading an exe (it also asks which one you play):

```powershell
irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1 | iex
```

## Reflex 2 Frame Warp is OFF until you turn it on

Since build 10 the setup does **not** turn Frame Warp on. Until you do, you get the rest of the patched build
(frame generation up to 6x). To turn Frame Warp **on**, do any one of these:

| Where | How |
|---|---|
| **In the game** (easiest) | Press **F10**. On the **Picture** page go down to **Reflex 2 Frame Warp (Experimental)** and set it to **on** (Enter, or A on a controller). It is saved and works while you play. |
| **In the setup exe** | Run `vodka-fw-setup.exe` and answer **Y** when it asks "Turn it on now?". |
| **In PowerShell** | `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -FrameWarp on` |
| **By hand** | With the game closed, put `frame_warp = on` under `[picture]` in `settings.ini`. |

**How to tell it is on:** in the game press F10 and turn the camera. The overlay says "NVIDIA Reflex 2 (NGX)".

**To turn it off again:** the same F10 setting set to **off**, or `-FrameWarp off` in PowerShell.

**F10 stuck on "calibrating camera..."?** On builds 5 and 6 with a controller that meant the warp was not
running at all: it never trusted its stick calibration (one log showed 3,295 frames in a row left unwarped).
Build 10 has no stick calibration, so install it over the old build. The text still shows while the camera is
not being turned, in menus and in cutscenes, which is normal: turn the camera with F10 open to check.

If you had Frame Warp on from an older build of this setup, it stays on: the setup only changes that setting
when you ask it to. *Frame Warp draw ahead* and *Frame Warp reach* are on the same F10 page.

## My whole Whiskey setup in one line

For Whiskey v0.1.2 only. This sets a Whiskey install up the way I play it, not just the patched exe. Close the
game and the launcher, then in PowerShell:

```powershell
irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/whiskey-tomk134.ps1 | iex
```

It finds your Whiskey folder (or asks for it) and:

- puts the patched `whiskey.exe` and `nvngx_latewarp.dll` in place, as the normal setup does (the same
  build 16; Whiskey v0.1.2 itself now has the fix for coloured outlines at water);
- downloads **`nvngx_dlssd.dll` (Ray Reconstruction)** from NVIDIA's DLSS repository when it is missing,
  checked by its SHA-256 and NVIDIA's signature. Whiskey's own runtime download leaves that file out, and
  without it the game runs with no Ray Reconstruction;
- writes these to `settings.ini` (a copy of yours is kept as `settings.ini.before-fw`): **DLSS at native
  resolution, so no upscaling, with Ray Reconstruction on**, DLSS frame generation 6x, Reflex boost, Reflex 2
  Frame Warp on, motion blur off, aim vignette off;
- writes `play.cmd` and `launch.ps1` into the Whiskey folder. **Start the game with `play.cmd`**: 60 fps game
  rate, borderless at your screen's resolution, PlayStation button prompts, the built-in weather fix, DLSS
  preset M, and the Ultimate Edition and Vice City Pack add-ons marked as owned, the same as the launcher's
  two switches for them (delete the `LARP_OWNED` line in `launch.ps1` if you do not own them). Your saves, key bindings and shader cache stay where the launcher had them (it prints the folders).

Already ran it? Run the same line again: it updates the exe to build 21 and adds the missing DLL.

Everything it sets can be changed in the game with F10. Frame generation above 2x needs an RTX 50 card; on
another card pick a lower one in F10. It needs the DLSS and Streamline runtime files your launcher downloads
(PC Setup) and says so if one is missing. It is the same script as the setup above, run as
`install.ps1 -Target whiskey -Preset tomk134`; `-Uninstall` puts the original exe back.

Tested on a copy of a Whiskey folder on one PC (the files and settings it writes, and that the start script
finds the screen and starts the exe). Not tested on a second PC or from a launcher install.

## Frame Warp with truekeys (optional, build 11)

[truekeys](https://github.com/FiveNine/truekeys) is a separate keyboard and mouse mod for the game. With it
installed, VODKA's and Whiskey's own mouse look is switched off, so before build 11 Frame Warp saw no mouse at
all and did nothing for mouse players who use truekeys. Build 11 adds one setting for that. It is **off unless
you turn it on**, and with it off build 11 behaves as build 10 did.

**You only need this if you play with truekeys.** Without truekeys, leave it off.

To turn it **on** (Frame Warp itself must be on too), do any one of these:

| Where | How |
|---|---|
| **In the game** (easiest) | Press **F10**. On the **Picture** page set **Frame Warp with truekeys (Experimental)** to **on**. It is saved and works while you play. |
| **In the setup exe** | Answer **Y** when it asks "Do you use the truekeys keyboard and mouse mod?". |
| **In PowerShell** | `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -FrameWarp on -TrueKeys on` |
| **By hand** | With the game closed, put `frame_warp_truekeys = on` under `[picture]` in `settings.ini`. |

What it does: Frame Warp reads the same mouse movement that truekeys reads, and learns how far the camera
turns per mouse count from the camera itself, so truekeys' sensitivity settings need no copying. F10 shows
"calibrating camera..." for the first second or so of mouse turning, then "NVIDIA Reflex 2 (NGX)". This setup
does not install truekeys and changes nothing in it; get truekeys from its own page. Install order does not
matter.

Tested with truekeys v0.4.4 on Whiskey in one session on one PC: both logs clean, Frame Warp started after the
first mouse turns and led the camera in the turn direction. The VODKA build has the same code but was not
started with truekeys. Other truekeys versions are untested.

## What the setup changes

Saves, cache and settings stay where they are:

- `vodka.exe` / `whiskey.exe` becomes the patched build (12 for VODKA, 16 for Whiskey). Your original is kept beside it as
  `vodka-stock.exe` / `whiskey-stock.exe`.
- `nvngx_latewarp.dll` is put into your `dlss` folder if it is not there (SHA-256 and NVIDIA signature checked),
  so Frame Warp is ready when you turn it on. The PowerShell setup downloads the copy bundled in this repo;
  add `-Steam` to take it from Steam instead (see below).
- `settings.ini` is changed only if you ask: `frame_warp` (the question, or `-FrameWarp`), `frame_warp_ahead`
  (`-Ahead`), `frame_warp_reach` (`-Reach`). A copy is kept as `settings.ini.before-fw`.
- No environment variables are needed.

PowerShell options:

- **Pick one without being asked:** `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Target vodka` (or `-Target whiskey`)
- **Another folder:** `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Path 'D:\Games\vodka-win64'`
- **Undo:** `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Uninstall`
- **DLL from Steam:** `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tomk134/vodka-reflex2-framewarp-public/main/install.ps1))) -Steam`
  downloads [DepotDownloader](https://github.com/SteamRE/DepotDownloader) to a temporary folder and pulls only
  `nvngx_latewarp.dll` out of THE FINALS (it has to be in your Steam library; it is free). A white DepotDownloader
  window shows Steam's QR sign-in: scan it with the Steam app. The script never sees your sign-in, and it only does
  this when you add `-Steam`. Close that window and it uses the bundled copy instead.
- **After a VODKA or Whiskey update** in the launcher, the exe is the original again: run the setup once more.
  The builds are for VODKA v0.7.3 and Whiskey v0.1.2 only and the setup refuses other versions. Still on an
  older VODKA? Update in the launcher first, or take build 12 for v0.7.1 from
  [v0.7.1-fw16](https://github.com/tomk134/vodka-reflex2-framewarp-public/releases/tag/v0.7.1-fw16) or build 11 for v0.7.0 from
  [v0.7.0-fw11](https://github.com/tomk134/vodka-reflex2-framewarp-public/releases/tag/v0.7.0-fw11).

The setup exe takes the same as options: `--vodka`, `--whiskey`, `--frame-warp on|off`, `--truekeys on|off`, `--ahead`, `--reach`,
`--uninstall`.

Older builds: [v0.7.0-fw5](https://github.com/tomk134/vodka-reflex2-framewarp-public/releases/tag/v0.7.0-fw5)
(VODKA only, Frame Warp turned on by its setup) is still there.

### What build 10 changed in Frame Warp (all of it is in build 11)

Release [`v0.7.0-fw10`](https://github.com/tomk134/vodka-reflex2-framewarp-public/releases/tag/v0.7.0-fw10).
The changes below are in Frame Warp, so they only matter once you turn it on. They are for the reports of **micro jitter when panning slowly**, of the picture feeling **laggy on slow turns**, and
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
- **Whiskey:** the same changes built on Whiskey v0.1.2 (build 16). The Whiskey repository has been taken down;
  an update follows once Whiskey is merged into Tequila 0.3.0.

**About antivirus warnings:** the setup exe is not code-signed and carries two patched programs packed inside
that it writes over another program's exe. Machine-learning antivirus engines flag that shape, Microsoft
Defender among them (the build 5 setup was flagged by 9 of 69 engines on VirusTotal, all of them heuristic
names). If you would rather not run it, use the PowerShell line at the top, which is a readable script, or put
`vodka-fw.exe` / `whiskey-fw.exe` from the release over your exe yourself (keep a copy).

**What was tested:** both builds compile clean and the warp's unit tests pass; a simulation of the new
predictor (29 frames a second, uneven frame and warp timing) gives a lead that changes by 0.2 to 2.5% of the
camera's own step from frame to frame with a stick and 0.6% with a mouse at 5 and 15 degrees a second; both
setups were run against scratch copies (install, settings, uninstall); the Whiskey build starts and loads the
game on one PC (RTX 5070 Ti), where it had one short controller session. **Not tested:** any other PC or card,
Linux, long play, a mouse session on this build. If Frame Warp is worse than build 5 or 6 for you, turn it off
in F10 and say so in an issue with your `%APPDATA%\Vodka\logs\play.log` (or Whiskey's) and what you play with.

### Draw ahead (from build 6, part of build 10)

Draw ahead came with build 6 and is in build 10: *Frame Warp draw ahead* on the F10 Picture page (off, or 0.4
to 2.0; 0.7 unless set). It only does something with Frame Warp on. The old build 6 exe is still in the
[v0.7.0-fw6-experimental release](https://github.com/tomk134/vodka-fw/releases/tag/v0.7.0-fw6-experimental);
the Linux script still installs build 5.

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

For VODKA v0.7.3 started with `linux/run.sh` (Proton or Wine). From the folder with `vodka.exe` and `linux/run.sh`:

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
