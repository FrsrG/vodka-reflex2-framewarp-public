# Patches for VODKA v0.7.5+

These are open PRs against [skuza-oss/vodka](https://github.com/skuza-oss/vodka) that are not yet merged. Apply them with `git apply` on the VODKA source.

## Frame Warp fixes

| Patch | PR | What it does |
|---|---|---|
| `2629-controller-jitter-fix.patch` | [#2629](https://github.com/skuza-oss/vodka/pull/2629) | Take Frame Warp's stick mean over the pad's own time span — fixes controller jitter |
| `2630-camera-memory.patch` | [#2630](https://github.com/skuza-oss/vodka/pull/2630) | Remember Frame Warp's mouse calibration per camera |
| `2631-stick-start.patch` | [#2631](https://github.com/skuza-oss/vodka/pull/2631) | Foretell the start of a stick push in Frame Warp |
| `2633-framewarp-on-by-default.patch` | [#2633](https://github.com/skuza-oss/vodka/pull/2633) | Turn Reflex 2 Frame Warp on by default |
| `2746-dlssg-warped-inputs.patch` | [#2746](https://github.com/skuza-oss/vodka/pull/2746) | Give DLSS-G the warped camera's depth, vectors and constants — fixes uneven generated frames during turns |

## Other

| Patch | PR | What it does |
|---|---|---|
| `2632-weather-pace.patch` | [#2632](https://github.com/skuza-oss/vodka/pull/2632) | Add `LARP_WEATHER_PACE` to run the weather schedule faster in free roam |

## Apply order

Apply in numerical order. All are against the VODKA v0.7.5 source (`926b76c` on `main`).
