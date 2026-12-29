# Mile Nine terrain material pilot (V10)

## Art direction

Mile Nine is fictional and should read as the humid freshwater slough/forested
marsh edge of South Florida, rather than a green city park. The targeted visual
references are the National Park Service's [Kirby Storter boardwalk](https://www.nps.gov/bicy/planyourvisit/kirby-storter-roadside-park.htm)
(dark shadowed water, organic debris, reflected sky), [freshwater slough](https://www.nps.gov/ever/learn/nature/freshwaterslough.htm)
(shallow broad water channels among sawgrass), [Anhinga Trail](https://www.nps.gov/thingstodo/walk-the-anhinga-trail.htm)
(weathered boards, humid sky, uninterrupted marsh), and [marl prairie](https://www.nps.gov/ever/learn/nature/marlprairie.htm)
(periphyton and wet soils). These sources guide original material artwork; none
of their photographs, pixels or external textures is imported. The darker
tannin pockets are a chosen local look, not an assertion that all Everglades
water is dark.

## What changes

- Brown/olive wet peat and warmer exposed marl/silt on the unchanged single
  continuous ground. Packed fields break up the previous repetitive striping,
  give shoreline deposits and fine organic/granular material variation.
- Two original opaque, flat shallow water sheets remain unchanged in position,
  size and geometry. A sampled exact depth field makes the water dark in deeper
  pockets and lighter at actual banks, rather than using the old generic
  analytic bank distance that missed dry evidence pads. Restrained crossing
  ripples, muted sky colour and sparse organic mats are shading cues, not
  separate meshes, simulated reflections or extra moving layers.
- Small static cloud cover on the existing procedural sky and restrained
  humid sky/fog colour. One original directional light remains.

No path or bed elevation, collision triangle, climb/walk geometry, prop/label,
interaction, navigation, evidence, save, grass or tree placement is changed by
this material lane. The existing Low/High resource separation is unchanged;
these small maps are base materials used in either graphics mode, not extra
scene packs.

## Data provenance

All three maps are generated offline by `tools/build_marsh_terrain.py` from a
fixed seed and mathematical terrain definition copied from base source
`1e074c725d284c64995d0f5b26828bf6da4aa534`. Exact triangle interpolation at
texel centres yields a 224x288 depth field (eight texels/metre across the 28x36m
bed), 256x256 packed material field, and 512x256 static cloud field. Data are
original CC0, without third-party pixels. Manifest contains dimensions, byte
counts and SHA-256. Total PNG source size 119,661 bytes; independently rebuilt
all three to byte-identical SHA. Native depth gate samples over 1,300 texels
against the actual terrain, with a 1.5mm absolute tolerance, and existing
terrain contact and route/guard tests remain in force.


## Isolated measured visual validation

The actual Godot Compatibility renderer (RTX 5080; 1440x900 view, Low profile,
72-degree camera) rendered the original field and terrain-only candidate at
three identical existing route poses. The old foliage was deliberately retained
in this lane to isolate material changes. Native viewport telemetry:

| Pose | V9 draw / visible primitives | V10 terrain draw / visible primitives |
|---|---:|---:|
| Arrival, facing signs | 111 / 109,808 | 111 / 109,808 |
| Reverse boardwalk | 66 / 109,152 | 66 / 109,152 |
| East bank from plank edge | 84 / 109,100 | 83 / 109,100 |

One initial material pass was rejected visually because the sheltered water
was so matte that it resembled a second dry plane. The revised actual images
made subtle water movement/sky sheen readable, while the same raised dark
mottled peat still differs from the submerged region. Clear directional signs,
paths and the shoreline remain visible. No high-detail photorealistic or
mirror reflection claim; the final foliage integration is a separate change.
Static soft cloud luminance remains intentionally restrained.

The first full offline+native gate passed all 32 suites without a deployment.
After final visual tuning and mipmap import changes, the exact field native
test and offline asset verifier passed again, with all three PNG rebuilt
byte-identically. Native frame-post-draw intervals are CPU timing and are not
evidence of web FPS; the exact integrated browser route should measure game
frame pacing, transfer and optional pack isolation. No network pack or new
geometry is introduced by this material-only lane.
