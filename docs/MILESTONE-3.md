# Milestone 3 — Mile Nine

Verified locally on November 16�17, 2026 (America/Los_Angeles). Hosted verification is recorded below. This is a compact playable marsh follow-up, not an open-world expansion or a finished graphical remake.

## What changed

- The west laboratory bench carries a two-page field-origin supplement. Together with the existing custody request and independent analysis, it unlocks a deliberate travel choice beside Metro's exit.
- Mile Nine has shallow water, mud, modelled CC0 palms/shrubs/grass, a service boardwalk, numbered evidence, a closed survey bank and natural ambient sound. Physical signboards identify the access, closure and evidence station. Geometry and textures remain deliberately lightweight.
- The existing document reader now handles five additional records: the lead, cooler tag, survey log, preliminary screening packet and optional track observation. Dates, departments and page counts differ. Observations can be collected independently; the tag and survey log must be explicitly compared before concluding.
- The field notebook separates attributed facts from interpretations. An unsupported dumping claim requires the extra screening observation before correction. Batista accepts the supported follow-up after the player physically returns to Metro. Original case outcomes and trust are retained.
- Quinn patrols the closed bank using the existing vision, occlusion, suspicion, navigation, search and pursuit systems. A timed blind-side approach works unobserved. Being caught leads to supervised access rather than a reset or a lost clue. Players can also request access directly. Quinn returns to his route after authorization.
- A separate validated version-1 field record preserves observations, findings, claims, escort/catch consequences and last location. Existing case/social save formats are unchanged. A field reload resumes at the safe boardwalk; exact patrol positions and player coordinates are not saved.
- Ambient volume/mute is saved with the existing controls. Loops start once, pause on state changes and unload with their scene. Streaming playback avoids the browser sample-buffer failures found during testing.

## Performance evidence

Hardware: Windows, Ryzen 7 9800X3D, RTX 5080, about 31.2 GiB usable physical memory. Chrome used the NVIDIA D3D11 renderer. Measurements are headless laboratory results, not a guarantee for every friend's computer.

The initial controlled run used the same 1440×900 viewport and starting lab camera, serial fresh browser contexts, five seconds of warm-up and ten one-second samples. Diagnostic launch arguments removed only the tested component; no mission state was injected.

| Initial diagnostic, Chrome 157.0.8103.51 | Median engine FPS |
| --- | ---: |
| Original scene | 24 |
| Shadows disabled | 34 |
| Lights disabled | 31 |
| Idle animation paused | 128 |
| Cast hidden | 136 |
| 720×450 viewport | 79 |

Physics was about 0.3 ms. These measurements support substantial animation/update cost and resolution sensitivity; removing shadows alone did not solve the problem.

The implementation keeps the models, lighting, shadows and walking animation. Slow idle poses update at staggered 10 Hz; moving characters advance every rendered frame. Stationary opaque boxes are batched while their colliders and interaction nodes remain intact. Moving doors, glass and imported props are excluded. Batching reduces submissions but makes culling coarser: the initial view increased from roughly 300,000 to 346,000 submitted primitives while draw calls fell from 3,306 to 2,173.

| Optimized measurement | Median engine FPS | Browser frame interval, median / p95 |
| --- | ---: | --- |
| Matched Chrome .51 candidate, 1440×900 | 183 | 4.2 / 8.4 ms |
| Final Chrome 157.0.8103.79, 1440×900 | 182 | 4.2 / 8.4 ms |
| Final .79, fresh context with 4× CPU slowdown | 81 | 12.5 / 12.6 ms |
| Marsh arrival candidate, .51, 1440×900 | 240 | 4.2 / 4.3 ms |

Chrome updated between the matched comparison and release confirmation; both versions are retained in the raw results. CPU slowdown is a proxy on the same powerful GPU, not a physical low-end device test. It was applied before loading a fresh context, not changed during gameplay. No physical lower-end PC, Safari, mobile/touch or long-duration performance certification was available.

## Verification performed

`Build-Web.ps1` passed all ten native suites and four asset/source verifiers. Coverage includes original rules, migrations/persistence, cast bounds/animation, environment routes, prop placement, cameras/collisions, perception/social state, the new field state, continuous boardwalk movement in both directions and retained collisions after batching. The headless renderer cannot supply meaningful GPU transform readback; real WebGL screenshots complement those tests.

Physical browser input checks passed:

1. Fresh original investigation through the unsupported accusation, independent comparisons, trust correction, supported report and reload.
2. Evidence-unlocked travel, field reload, first/third-person view, physical screening/tag/log interactions, insufficient-evidence rejection, bank capture, supervised inspection, corrected field claim, return to Batista and reload. Final original stage: 5, trust: 1, correction retained; field complete with one catch.
3. A clean investigation followed by an unobserved bank approach and escape, field finding and report. This route was resumed through its genuine browser profile while faults were repaired; no saved values were manufactured. Final original trust: 2, field complete, no observation or catch.
4. Existing Metro collision/camera route, Doakes questioning/work/trust recovery and the archive exercise, including cover, detection decrease, search, capture/retry, unseen retrieve/return and carrying an objective across reload.
5. Volume mute/unmute and 25% persistence after reload.
6. Repeated actual travel and return with saved records intact.

The final successful route and regression runs reported no browser page errors or error-level console messages. Early failed runs were retained outside the source tree and are not counted as passes. In particular, the browser audio failure was repaired rather than dismissed as a collision or CPU issue.

The three-cycle memory check kept scene counts at 426 in the marsh and 1,614 at Metro, and GPU allocations constant for each location. Array-buffer backing storage stayed near 39 MB. Garbage-collected JavaScript heap rose by about 2.4 MB across the sample; this is recorded rather than presented as zero growth. These short checks show correct scene/GPU unloading, but do not prove that all browser/Wasm memory is leak-free during hours of play. Godot's release static-memory monitor reports zero and is treated as unavailable, not zero RAM usage.

## Storage and sourcing

Eight selected CC0 asset files total **1,493,395 bytes**. The [source record](EVERGLADES.md) and [hash manifest](../assets/wetland/manifest.json) distinguish creators, licenses and transformations. No downloaded executable, engine, large toolchain or full asset pack was installed. The archive's license wording is preserved with normalized whitespace. Atmospheric bird/wind/water clips originate in Adelaide and are not represented as authentic Florida field recordings.

Candidate snapshot: approximately **336 MB** working project, **54.5 MB** cache, **78.5 MB** browser export, and **48.4 MB** compressed browser archive. Cache/export are subsets of the project total and must not be added again. Documentation and Git objects can change the working total slightly after this snapshot. About **833 GB decimal / 776 GiB** SSD space remained. Project growth was only a few MB; a concurrent increase in system free space is not claimed as recovery by this milestone.

[Machine-readable measurements and outcomes](milestone3-results.json) retain exact byte counts, profiling details and release hashes. Screenshots are excluded from Godot import/export:

![Mile Nine boardwalk, hosted release](media/mile-nine-boardwalk.png)

![Physical cooler evidence, hosted release](media/mile-nine-evidence.png)

## Remaining limits

The wetland uses a small, mostly level bed and simplified stylized vegetation. It is recognizable as a fictional South Florida marsh edge, not a detailed Everglades reconstruction, and it does not yet match the requested PS3-era realism. There are no swimming, vehicles, wildlife simulation or wider story missions. Recordings are licensed atmosphere rather than verified local fauna. Longer memory/thermal testing and real lower-end hardware remain desirable. No further character, apartment or campaign expansion is included.

## Hosted release

Release v0.8.0-mile-nine deployed successfully through workflow run 44040247653. The plain public index.pck URL matched SHA-256 `5191a13a937e63a884b47099c88b81b61b83a1fdff9a537c53164831b99ca770`. A separate fresh browser route on the public site completed the original case, unlocked travel, reloaded in the field, examined the evidence, made the comparison/finding, escaped unobserved, returned to Batista, filed the follow-up and reloaded. Original stage 5 and trust 2 were preserved; field completed without observation or capture. Browser page and error-level console logs were empty. The images above are from that hosted route.

A wording-only follow-up keeps the field report limited to what the cooler evidence proves, even if a player visits before finishing the original custody investigation. It does not change progression or saves.

The v0.8.1 follow-up also repairs starting a fresh case from an outdoor location. The player returns to the Metro desk, field progress is cleared and an immediate reload retains the fresh state. This was verified through the actual pause/menu/restart controls and by opening the first case document; no test stage setter or teleport was used.

Release **v0.8.1-mile-nine** deployed through workflow run **44044170313**, from source commit `c9e336d8681917ad263d2db0f8f98fc877d01ff9`. The public PCK matched SHA-256 `a0f379a5a35600d66e0ad1ebf48e9271f8bea9b697feb5302d1dc7b7da7fb78f`. A second fresh full route on that release passed with original stage 5/trust 2 and the field complete without observation or capture, followed by a final reload. A separate live restart-from-field check returned to the first Metro document and reloaded at stage 0 with no original or field evidence. Both runs had empty browser page/error-level console logs.

Temporary-file cleanup exception: automatic approval review blocked deletion of the task-created browser profile directories/source ZIP and supplied no specific reason beyond policy. The command did not run; these files were retained. Their measured sizes are in the machine-readable results. The profiles are closed, and the existing user saves, unrelated projects and untracked project audit were preserved.
