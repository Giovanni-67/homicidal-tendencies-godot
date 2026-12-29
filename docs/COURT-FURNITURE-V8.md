# Courtroom furniture — V8

The V7 physical browser screenshots show prominent counsel chairs as solid flat planks and the judicial bench as a large rectangular slab. V8 focuses on these two existing set pieces only: real bevels, separate fitted rear timber and front upholstery inserts, a recessed bench panel frame, and a softer seat silhouette. The original seating dimensions, actor positions/rigs, cameras, narrative decisions and scene behavior remain unchanged.

Low uses original scripted geometry and the already-approved oak/linen palette in `surface_palette.gd`; no imported asset, external reference, texture, code, download, or license is added. Four chairs share bevel geometry; the inserts and desk panels are batched. High lazily adds two small batched inset trim groups (336 triangles, no added shadows) only when the owning courtroom High activation succeeds. Turning back to Low frees those nodes. No pack asset or extra resource decoding is required for the original trim; the host remains the owner of the surrounding per-scene High opt-in. The distinct High character assets are handled separately.

Reused original project textures (authored offline in `tools/prepare_polish_assets.py`, 256 × 256; no new third-party licensing):

- `assets/materials/polish/oak.png`: 38,511 bytes, SHA-256 `0680AB0D5B68C5FF6E9073413805569672E5184AB0A972AF2573FA7729CE1B5D`.
- `assets/materials/polish/linen.png`: 38,335 bytes, SHA-256 `D8EC2EC61D5CAA02CC4F0B90BAAC32371F48D0E8FCA228062F9872BE46121B8F`.

Native geometry tests verify: actual beveled surface normals, unchanged chair/bench envelopes and camera sightlines, physical center apertures and fitted inserts via triangle intersections, no additional collisions or route mechanics, no High geometry at initial Low, idempotent High activation, and full restoration on Low. The measured Low furniture geometry is 2,640 triangles and 3 additional direct mesh nodes (total stage direct nodes 170; prior stage 167); High adds 336 triangles and one group containing two mesh batches. These are geometric counts, not measured draw/FPS claims. Before implementation the focused native scenery suite reported 16 expected failures; the implemented geometry passes those checks.

Visual acceptance must use a future actual V8 Low/High screenshot comparison from the exact combined candidate. The V7 browser evidence is a baseline, not proof that the new art has been rendered. No browser, game deployment, asset import, or character changes are part of this isolated furniture lane.
