# Reflex 2 Frame Warp for VODKA v0.8.1 on Windows

Use **install-081.ps1** for a fresh portable installation. [VODKA 0.8.1](https://github.com/skuza-oss/vodka/releases/tag/v0.8.1) includes the [Frame Warp implementation](https://github.com/skuza-oss/vodka/blob/v0.8.1/crates/larp-gpu/src/framewarp.rs). The old patched executable and optional 0.7.5 source patches are unnecessary for this setup.

From a local checkout in PowerShell, choose a new directory outside the game folder.

```powershell
.\install-081.ps1 -Destination 'D:\Games\VODKA-081'
```

The installer checks the Windows ZIP and executable hashes, uses the release's own runtime installer and checks the NVIDIA signature and hash of Latewarp 310.7. It enables DLSS, Reflex Boost and Frame Warp for title 7952987A. The destination must be new. Existing profiles, mods and saves are never imported automatically.

- Optional `-Archive 'D:\Downloads\vodka-win64.zip'` uses a local 0.8.1 archive.
- Optional `-RuntimeSource 'D:\Games\old-vodka'` seeds matching runtime files from a directory containing vodka.exe. Missing files are downloaded.
- Launch vodka-launcher.exe inside the new folder and choose your game. Use an RTX GPU and DLSS upscaling. DLSS frame generation is optional. FSR and XeSS frame generation block Frame Warp.
- Under **F10 → Graphics → Smoothness and response**, check **Reflex Frame Warp**. Cycle **F9** to the full overlay and pan the camera. After calibration, **Reflex Frame Warp** shows the correction angle, input age and warp GPU time. If you enabled DLSS frame generation, check the multiplier beside the resolution and compare displayed FPS with real FPS.

## Legacy setup

The following upstream notes and `install.ps1` cover older releases. Do not run the legacy patch installer against 0.8.1.

Setup and runtime files for NVIDIA Reflex 2 Frame Warp on VODKA (GTA VI). This repo bundles `nvngx_latewarp.dll` so you don't have to source it yourself, and documents the patched builds from [tomk134/vodka-fw](https://github.com/tomk134/vodka-fw).

> **lwk ill share it with you through discord or fluxer so u guys dont have to install the finals just to get the files lol — tom.gks (tomgks#1371)**

## Which version are you on?

| VODKA version | Frame Warp status | What you need from this repo |
|---|---|---|
| **v0.7.5** | Built in + 1-click DLL install via Get Runtimes | Nothing — use **System → Get Runtimes** in the launcher. This repo is a backup if you want the DLL without the launcher. |
| **v0.7.4** | Built in (off by default, adapted from this patch) | Just `nvngx_latewarp.dll` — unpack it below and drop it in the `dlss` folder. |
| **v0.7.3** | Needs the patched `vodka-fw.exe` (build 21) | The DLL + `vodka-fw.exe` from [vodka-fw releases](https://github.com/tomk134/vodka-fw/releases/tag/v0.7.3-fw21). |

## Get the DLL

The runtime DLL is bundled encoded in `dlls/`. Decode it:

```
python tools/unpack.py .
```

That gives you `nvngx_latewarp.dll` and `sl.latewarp.dll`. Copy `nvngx_latewarp.dll` into VODKA's `dlss` folder next to `nvngx_dlss.dll`.

You can verify it:

```powershell
Get-FileHash nvngx_latewarp.dll
Get-AuthenticodeSignature nvngx_latewarp.dll
```

Version 310.7.0.0 — SHA-256 `4CD075C1602458F731480DB39C8C84965FB15C36E77C5ECC3304A6C199A893D2`, signed by NVIDIA Corporation.

## Setup by version

### VODKA v0.7.5

Frame Warp is built in. The DLL is available through **System → Get Runtimes** in the launcher (1-click install). Or unpack it from this repo and copy to `dlss/`. Then in-game press **F10**, go to **Picture**, set **Reflex 2 Frame Warp (Experimental)** to **on**. Or in `settings.ini`:

```ini
[picture]
frame_warp = on
```

Frame Warp reach (1.0°–4.0°, default 1.9°) is adjustable in F10 or via `LARP_FRAME_WARP_MAX_DEG`. Works with DLSS Frame Generation 2×/3×/4×.

### VODKA v0.7.4

Same as v0.7.5 but no Get Runtimes for the DLL — unpack it from this repo. Frame Warp is built into v0.7.4 with adaptive controller and mouse prediction, draw ahead, and all the fixes from the vodka-fw patch (orbit, pitch, edge padding, distortion field). Turn it on the same way (F10 → Picture → Reflex 2 Frame Warp).

New in v0.7.4: opt-in **Rain Fix** (`LARP_RAIN_FIX=1` + `LARP_WEATHER_FIX=1`) brings wet ground and splashes.

### VODKA v0.7.3 (patched build)

v0.7.3 does not have Frame Warp built in. You need the patched exe:

1. Unpack the DLL from this repo → copy to `dlss/`.
2. Get `vodka-fw.exe` from [v0.7.3-fw21](https://github.com/tomk134/vodka-fw/releases/tag/v0.7.3-fw21) and put it over your `vodka.exe` (keep a backup).
3. In-game F10 → Picture → **Reflex 2 Frame Warp (Experimental)** → on.

Or install with: `irm https://raw.githubusercontent.com/tomk134/vodka-fw/main/install.ps1 | iex`

## How to tell it is working

- **F9 overlay:** the `frame warp` line reads `calibrating` while loading, then `NVIDIA Reflex 2 (NGX)` with `input age` and `warp gpu` numbers once you turn the camera.
- **Log:** `frame warp: NVIDIA Reflex 2 NGX backend initialized` and `frame warp (Reflex 2): NGX feature 15 created`, then a `telemetry` line every 5 seconds while it warps.
- **Per-frame trace:** `LARP_FRAME_WARP_TRACE=1` logs what the warp saw and applied for every frame.

Only your own stick/mouse input triggers the warp. The camera following a car is not input.

## What the patch fixes (build history)

All of these are in v0.7.4+ natively, and in the vodka-fw patched builds for v0.7.0–v0.7.3:

- **Orbit fix** (`LARP_FRAME_WARP_ORBIT=0`): warp only turns the picture in third person, no uncovered pixels beside the character. Eliminates ghosting from NVIDIA's runtime leaving old pixels behind a dotted fade.
- **Pitch fix** (`LARP_FRAME_WARP_PITCH=0`): same for vertical.
- **Distortion field for DLSS FG**: corrects the warped frame so frame generation doesn't build interpolated frames from shifted geometry.
- **Mirrored edge margin** (96 px): fills the strip the warp uncovers at the screen edge with a mirror instead of black/stale pixels.
- **Adaptive controller prediction**: replaces fixed-gain calibrators with velocity tracking. No more "calibrating camera..." dropouts.
- **Smooth mouse pans**: slow pans no longer step by ±1 count per frame.
- **Draw ahead + even timing**: works with and without draw ahead, fades out for turns under 4°/s.
- **truekeys support** (optional): reads the mouse where truekeys reads it so Frame Warp works with truekeys mouse look.
- **Frame generation up to 6×**.
- **F10 live settings**: Frame Warp on/off, draw ahead, reach — all adjustable in-game without restarting.

## Measurements

Tested on: RTX 5070 Ti 16 GB, Ryzen 7 9800X3D, 32 GB, 2560×1440, DLSS Quality + Ray Reconstruction, DLSS FG 4×, Reflex Boost, DualSense controller, third person.

60 seconds of fast right-stick turns on foot (~170 deg/s, 26.7 ms frames):

| | Result |
|---|---|
| Turning frames warped | 93% |
| Warp per frame | median 1.0°, 90th percentile 1.5° |
| Share of each frame's turn | ~21% |
| Input age covered | ~11 ms |
| GPU cost | ~0.07 ms per warp |
| Camera turn shown sooner by | ~6 ms median, ~9 ms on larger warps |

## The warp limit and ghosting

`LARP_FRAME_WARP_MAX_DEG` (default 1.9, adjustable in F10 as "Frame Warp reach" on v0.7.4+) is scaled by camera type and frame time. At ~36 fps in third person the default gives ~0.8° per frame.

The orbit fix (`ORBIT=0`, default on v0.7.4+ and in patched builds) prevents the warp from uncovering undrawn background beside the character, which was the main source of ghosting with frame generation.

## For developers: interface header

[`include/latewarp_ngx.h`](include/latewarp_ngx.h) describes how Frame Warp is driven as an NGX feature: feature id 15, every parameter name with its type, resource states, camera matrices, and two inline functions that set parameters in the right order.

- Written from open-source integrations (VODKA's `framewarp.rs` and chasmlol's reflex2-warp-lab), not NVIDIA headers.
- No NGX dependency — works with NVIDIA's NGX SDK or your own binding, from C, C++ or FFI.
- Compiles as C and C++ (MSVC, warnings as errors).

## Notes

- Single-player only.
- VODKA's own recommendation: first person at high fps without frame generation gives the best baseline.
- v0.7.4 and v0.7.5 credit this patch: "Adapted from tomk134/vodka-fw (Build 21, GPL-3.0-or-later)."
