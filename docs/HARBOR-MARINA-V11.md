# Harbor marina V11

Local scenery-only candidate, based on `bfa32cddb58896380ef983eaf5601fbc64f57482`. The same existing harbor geometry and fictional ending remain in both graphics modes. No changes to route, interaction, progression, saves, water animation, or camera motion; no new collisions or lights.

## Art and resource cost

- Replace visual seam slabs on the gray quay with one lightweight, weathered wood plank shader on the original dock mesh. The staggered seams and board variations are calculated in meter-based coordinates; distant seams fade with pixel footprint to reduce aliasing. The single 256×256 tileable grayscale grain is original deterministic art from `tools/build_harbor_dock_texture.py` (44,570 bytes PNG; SHA256 `11af02fa87bc3332e248f2933caba35b02469fadf3daebfeeb42e02692c5892c`). Verify with `python tools/build_harbor_dock_texture.py --verify`. No third-party photos, models, or music added.
- Original static dock hardware, grounded piles/edge, distant marina fingers, four boat silhouettes, waterfront shelters, and staggered skyline. Seven single-surface material batches in `scripts/harbor_marina_dressing.gd`, shared scenery in Low and High. These do not add lights, effects, animated nodes, or interaction logic. Reuse the same existing arrival and aboard poses.
- Existing High-only `harbor_waterfront_facades` source and optional pack loader unchanged (source GLB SHA256 `7AFEAEBE000FCE79D353D78335DDAD4EA5F06C7D7891E15AB001DAEF54B8C182`). No optional pack rebuild required by this lane. No new asset fetch in Low.
- Native scenery assertions: final visible geometry budget 5,616 triangles/60 surfaces Low; 9,902/42 High, still within prior 6,500/61 and 10,000/61 caps. Grounded visual dressing and static one-surface batches verified.

## Matched visual pilot

Existing Godot 4.7.2 Compatibility renderer with RTX 5080, 1440×900 SubViewport, exact original cameras; render the actual V10 baseline and V11 candidate with Low and unchanged actual High GLB. Eleven captures and counters in local ignored `.playtest/harbor-pilot/` (`matched-native.json`, `.log`, `.err`). Actual before/after geometry and camera fingerprint match `13c18cdd1696339ea7823080901b5661fb77b9b3bb0390b825afaf438abaed52` over original dock/water/boat mesh transforms, both cameras, 25 intermediate board poses, boarding duration, water shader, and collision count.

| Fixed view | V10 draws / primitives | V11 draws / primitives |
|---|---:|---:|
| Low arrival | 50 / 4,060 | 52 / 5,520 |
| Low glide midpoint | 42 / 3,964 | 47 / 5,460 |
| Low aboard reflection | 36 / 3,816 | 42 / 5,264 |
| High arrival | 38 / 8,418 | 40 / 9,878 |
| High aboard reflection | 25 / 8,186 | 31 / 9,634 |

Low restored after High exactly 52/5,520 at the same arrival view. These are native visible draw/primitive counters, not actual browser frame pacing or minimum-hardware promises. In matched actual captures, the empty slab becomes timber deck with mooring hardware, waterfront piers and boats replace an empty far edge, and staggered dark building silhouettes produce more coherent blue-hour marina depth. Still deliberately stylized low-poly rather than photorealistic; distant hull silhouettes are simple, and the original cinematic boat remains recognizable in the same positions. The fully integrated build should still be played in a real browser for arrival, board glide, reflection, reload, and Low/High behavior before review release.
