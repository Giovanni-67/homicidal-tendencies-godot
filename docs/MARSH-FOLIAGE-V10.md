# Mile Nine foliage, V10 local art pass

## Intent and source boundary

V9 used the original rounded Kenney oak silhouettes for all 36 distant trees in both tiers, and flat-tinted opaque tree and broad plant meshes in Low. This pass replaces those visual-only instances with natural plant silhouettes while keeping the authored playable enclosure. It does not change routes, interactions, case evidence or collision, the graphics guard, the existing optional High pack or its requests.

Source art is the existing, sha-pinned V7 CC0 tevy bald cypress, Poly Haven Fern 02, and project-authored palm with Poly Haven palm bark. Exact upstream URL, credits, license, source GLB digest, resulting raw asset digest, bounds, triangle count and every extracted PNG digest are in `assets/wetland/foliage-v10/provenance.json` and the upstream `art-source/high_detail/wetland/provenance.json`. The grass/reeds are original seeded folded blade geometry and color. No new source download, ripped model, or paid asset is used.

The six base GLBs total 731,928 bytes before Godot import; the five extracted PNG files (459,717 bytes) are byte-identical copies of their already-embedded color maps, not additional artwork. The scene uses those normal Godot resource imports and retains their proper material alpha mask and vertex colors, without normal maps or layered transparent blend materials. Low reads only these base assets; the original separate High foliage pack is unchanged, and only the three existing foreground species are swapped after explicit High consent. The common far canopy and two ground-foliage batches remain in the scene throughout.

## Measured pilot and result

An isolated actual Godot 4.7.2 Compatibility viewport on the RTX 5080 rendered the V9 scene, two alternatives (geometry LOD vs. three-view alpha-masked canopy), then the final scene, at the same three earned V9 camera positions, yaw/pitch and FOV:

- Forward from (0, .1503, 12), yaw 0, pitch -.15.
- Reverse from (.1184, .0167, 4.7482), yaw -3.12, pitch -.15 after supervised access.
- East approach from (0, .14998, 8.6933), yaw -.84, pitch -.30.

The 816-triangle geometric distance LOD had sparse, jagged branches and used approximately 194k visible scene primitives in the Low pilot. The three-card artist-derived orthographic silhouette retained a fuller canopy with only six triangles per distant tree and became the preferred distance-only treatment. The final far planting uses 24 + 32 staggered, unevenly scaled and rotated cypress silhouettes outside the enclosure; grounded card texture crop removes the transparent base padding. Foreground cypress/palm/fern use actual simplified textured 3D forms (1455/1063/321 triangles per model). All 21/11/67 foreground species instances and 155/190 grass/reed instance locations are retained. Only exterior hedge visual orientation/height and outer reeds visual width vary; interior islands stay unchanged. Distant silhouettes are shared between Low and High, unshaded, alpha-masked, fogged, and cast no shadows.

| Actual native matched pose | V9 Low visible primitives | Final Low visible primitives | V9 → Final visible draws |
|---|---:|---:|---:|
| Forward | 109,808 | 120,343 | 111 → 110 |
| Reverse | 109,152 | 119,687 | 66 → 65 |
| East | 109,100 | 119,635 | 84 → 83 |

Final Low restore after using the actual three pinned High source GLBs returned forward to 120,343 visible primitives and 110 draws. High forward was 236,634 / 152 draws. These are native viewport rendering counters, not browser FPS or a weaker-device promise. The bounded CPU frame-post-draw intervals are not GPU timing. Final combined browser input/performance acceptance is still required.

All 131 authored collision shape transforms, shape data, layers, interaction IDs and labels match V9; a payload fingerprint ignoring Godot auto-generated node-name shifts is unchanged (`8a700febd4a2bba39ad28f223b972a5f9fd01bffb56cd3a4990d667c37211496`). Existing route, ground, marker and High atomic swap native tests remain. Offline manifest checks enforce the fixed sources, file and embedded/extracted texture hashes, grounded model bounds, and base asset budgets. Rebuild all six GLBs with installed Blender; all six rebuilt byte-identically in the isolated lane:

```
blender -b -t 6 --python tools/build_marsh_foliage.py -- .playtest/foliage-v10-rebuilt
python tools/verify_marsh_foliage.py
```

Private evidence: `.playtest/pilot` has the V9 and two pilot series; the final exact native render and camera/primitive measurements are in `.playtest/final-viewport`. This is not a public deployment or an assertion that the entire combined visual pass is production-ready.
