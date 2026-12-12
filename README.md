# Reflex 2 Frame Warp on VODKA (GTA VI) with a controller and 4x frame generation

How to turn on the experimental NVIDIA Reflex 2 Frame Warp that VODKA v0.6.0 has built in, and what it
measured on one PC. This is a setup guide and test notes, not a mod: nothing here changes VODKA.

**No NVIDIA files are included or linked.** You need your own `nvngx_latewarp.dll` from THE FINALS.

## Tested on

- VODKA v0.6.0 (build `88d765f72692-20261211220843`), Windows 11
- RTX 5070 Ti 16 GB, Ryzen 7 9800X3D, 32 GB RAM
- 2560x1440, DLSS Quality + Ray Reconstruction, DLSS Frame Generation 4x, Reflex Boost
- DualSense controller, third-person camera
- Base frame rate about 30-38 fps (before frame generation)

## Setup

1. **Get `nvngx_latewarp.dll` from THE FINALS** (Steam app 2073850). It is in
   `THE FINALS\Engine\Plugins\Runtime\Nvidia\StreamlineCore\Binaries\ThirdParty\Win64\`.
   [chasmlol/reflex2-framewarp-reshade](https://github.com/chasmlol/reflex2-framewarp-reshade) shows how to
   download only that file with DepotDownloader.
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

## Benchmarks: Frame Warp on vs off

**Read this first: it is not a controlled A/B.** The numbers come from normal play sessions on the same PC and
settings (1440p, DLSS Quality + Ray Reconstruction, 4x frame generation), taken from VODKA's own log. The "off"
session is on an older VODKA version and is much longer; the "on" sessions are the first minutes after a launch,
when the game is still streaming and building pipelines. Treat differences of a few fps as noise.

"Base fps" is the game's own frame rate before frame generation (shown fps is about 4x that).

| | Frame Warp off | Frame Warp on (default limit) | Frame Warp on (limit 4.4) |
|---|---|---|---|
| VODKA version | v0.5.2 | v0.6.0 | v0.6.0 |
| Time in the world | 90.7 min | 1.8 min | 2.8 min |
| Base fps, median | 37.6 | 33.4 | 29.0 |
| Base fps, 5% low | 31.0 | 31.1 | 24.9 |
| Scene load, median draws/frame | 6,257 | 8,347 | 7,767 |
| Frame time, median | 26.4 ms | 29.4 ms | 34.5 ms |
| Frame time, 95th percentile | 29.2 ms | 35.1 ms | 41.1 ms |
| Frame time, 99th percentile | 31.0 ms | 38.5 ms | 46.0 ms |
| GPU cost of the warp itself | - | 0.07 ms | 0.07 ms |

The "on" sessions were in heavier scenes, so here is base fps at the same scene load:

| Draws per frame | Off (v0.5.2) | On, default limit (v0.6.0) | On, limit 4.4 (v0.6.0) |
|---|---|---|---|
| 6,000-8,000 | 36.7 (386 samples) | 34.9 (8 samples) | 29.4 (14 samples) |
| 8,000-10,000 | 34.0 (160 samples) | 32.9 (11 samples) | 27.0 (6 samples) |

Each sample is a 5-second average from the log.

**What this does and does not show**

- The warp itself costs about 0.07 ms of GPU time per frame, about 0.3% of a 27 ms frame. That is measured
  directly and is the only number here that belongs to Frame Warp alone.
- At the same scene load, the default-limit session was 1 to 2 fps below the long "off" session. With 8 and 11
  samples, a different VODKA version and a fresh launch, that is inside the noise.
- The limit-4.4 session was the slowest, but it was also the first minutes after updating VODKA, with
  pipelines still being rebuilt. The log cannot separate that from the warp.
- Input latency was not measured end to end; that needs a sensor on the screen. What the log does give is in
  "What it measured" above: the warp made up about 11 ms of stick input on turning frames.

## The warp limit and ghosting

`LARP_FRAME_WARP_MAX_DEG` (default 1.9) is scaled down by camera type and frame time. At about 36 fps in
third person the default works out to roughly 0.8 degrees per frame.

- **Raised to 4.4** (about 1.9 degrees per frame in third person): the camera felt more direct, but there was
  heavy ghosting around the character on fast turns with 4x frame generation.
- **Back at the default:** felt better overall, with much less ghosting.

The ghosting comes from the warp uncovering background behind the character that was never drawn, and frame
generation then building extra frames from that. NVIDIA says Frame Warp and Frame Generation are not
compatible, so treat the combination as an experiment.

## Notes

- Single-player only.
- VODKA's own description: best in first person at high fps without frame generation.
- Whether NVIDIA's licence allows using the THE FINALS runtime elsewhere is your own question to answer.
